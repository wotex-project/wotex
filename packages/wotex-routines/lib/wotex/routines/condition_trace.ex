defmodule Wotex.Routines.ConditionTrace do
  @moduledoc """
  Checks an example with a condition from an analysis against the real kernel.

  An analysis works on a simple model. This plays a path of that model with a real program, so you know that it is not a
  mistake in the model. The scope of the analysis is `condition-prefix@1`.

  Supply the model, the request that you gave to `Wotex.Routines.Analysis.run/5`, a trace in the format
  `wotex.routines.condition.trace@1`, and one event, snapshot and time for each step.

  The `property` of the trace is `proposal_once`, `condition_required` or `stopped_continuation`.

  ## Steps

  An edge has `from`, `event` and `to`. The first state is `["fresh", 0, "none"]`; the number counts all proposals.

  | Event | When |
  | --- | --- |
  | `manual-met`, `manual-unmet`, `manual-unknown` | The first one, with the answer of the condition |
  | `resume-met`, `resume-unmet`, `resume-unknown` | Later, while the run is active |
  | `cancel` | While the run is active |
  | `manual`, `resume`, `cancel` | After it was cancelled |

  The event that you supply for the kernel always has the short name.

  Only the observed fact and the ID of the snapshot may change, and one ID always means the same snapshot. If the condition
  is false or unknown, there is no new proposal, but an earlier one stays.

  `witness_digest` is the digest of the complete `Wotex.Routines.Witness`: without runs or trigger at the start, with one
  permitted run and exactly as many steps as you supply.
  """

  alias Wotex.Routines.{
    ConditionModel,
    Error,
    Limits,
    Profile,
    TraceReplay,
    TransitionObservation,
    Validation,
    WitnessProperties
  }

  @initial ["fresh", 0, "none"]

  @doc "Checks every observation, proposal and retained step against a supplied path."
  @spec replay(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def replay(model, request, trace, frames, profile, limits) do
    with {:ok, input} <-
           TraceReplay.prepare(:condition, model, request, trace, frames, profile, limits),
         {:ok, states} <- path(input),
         {:ok, replay} <- TraceReplay.run(input, states),
         :ok <- compare(input, replay["transitions"]) do
      {:ok, replay}
    end
  end

  defp path(input) do
    [[_, binding, _]] = input.program["ir"]["condition"]
    env = Map.merge(input.env, %{binding: binding, relation: ConditionModel.relation()})
    TraceReplay.walk(input, @initial, %{}, :condition_trace_mismatch, &step(&1, &2, &3, env))
  end

  defp step(edge, frame, snapshots, env) do
    with true <- MapSet.member?(env.relation, {edge["event"], edge["from"], edge["to"]}),
         true <- frame["time"] === env.time,
         true <- frame["event"]["kind"] === hd(String.split(edge["event"], "-")) do
      snapshot(frame["snapshot"], snapshots, env)
    end
  end

  defp snapshot(%{"id" => id, "facts" => facts} = snapshot, seen, env) when is_map(facts) do
    # Compare against the original snapshot after substituting just the
    # selected observation. A later id cannot rewrite an earlier sample.
    with {:ok, fact} <- Map.fetch(facts, env.binding),
         %{"facts" => prior} when is_map(prior) <- env.snapshot,
         expected = Map.put(prior, env.binding, fact),
         true <- snapshot === Map.merge(env.snapshot, %{"id" => id, "facts" => expected}),
         true <- Map.get(seen, id, fact) === fact do
      {:ok, Map.put(seen, id, fact)}
    else
      _ -> Error.refusal(:condition_trace_mismatch)
    end
  end

  defp snapshot(_, _, _), do: Error.refusal(:invalid_condition_trace)

  # Kernel replay has validated the full snapshots before the independent
  # evaluator reads any observations.
  defp compare(input, transitions) do
    Validation.each(Enum.zip([input.edges, input.frames, transitions]), fn {edge, frame, tx} ->
      [_, before, _] = edge["from"]
      [phase, count, label] = edge["to"]

      if before + length(tx["proposals"]) == count and
           observation?(label, frame, input) and
           WitnessProperties.fixed_proposal?(tx, input.program) and
           consistent?(tx, phase, count, input.env.time["elapsed_ms"]),
         do: :ok,
         else: Error.refusal(:condition_trace_mismatch)
    end)
  end

  defp observation?("none", _, _), do: true

  defp observation?(label, frame, input) do
    values =
      TransitionObservation.values(input.program, frame["snapshot"], frame["time"], input.limits)

    truth = TransitionObservation.predicate(input.program["ir"]["condition"], values)
    Map.fetch!(%{true => "met", false => "unmet", "unknown" => "unknown"}, truth) === label
  end

  defp consistent?(
         %{
           "outcome" => status,
           "run" => %{
             "status" => status,
             "reason" => reason,
             "spent" => [],
             "steps" => [
               %{"path" => [], "status" => step, "started_ms" => start, "receipts" => receipts}
             ]
           }
         },
         phase,
         count,
         time
       ) do
    {status, reason, step} == expected(phase, count) and
      start === if(count == 1, do: time) and
      Enum.all?(receipts, fn {_, receipt} -> is_nil(receipt) end)
  end

  defp consistent?(_, _, _, _), do: false

  defp expected("blocked", 0), do: {"blocked", "condition_blocked", "unsent"}
  defp expected("blocked", 1), do: {"blocked", "condition_blocked", "proposed"}
  defp expected("proposed", 1), do: {"running", nil, "proposed"}
  defp expected("cancelled", _), do: {"cancelled", "cancelled", "cancelled"}
end
