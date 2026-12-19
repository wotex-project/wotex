defmodule Wotex.Routines.ConditionTrace do
  @moduledoc """
  Checks a finite path of the `condition-prefix@1` model.

  Pass the current model, analysis request, a
  `wotex.routines.condition.trace@1` record and one concrete frame per
  edge. Select `proposal_once`, `condition_required` or
  `stopped_continuation`. Keep the request's full binding and the
  canonical digest of the complete Witness. Start with one permitted
  original, no runs, a null edge and a step limit equal to the path length.

  Each edge supplies `from`, `event` and `to`. Start in
  `["fresh", 0, "none"]`. The middle value counts all proposals issued.
  Use `manual-met`, `manual-unmet` or `manual-unknown` for the first
  observation. A live run can also use `resume` with the same suffixes
  or a bare `cancel`. Once cancelled use bare `manual`, `resume` or
  `cancel`. Concrete events always use the bare kind.

  Only the observed Fact and the snapshot id can change. One id must
  identify a single snapshot throughout the path. Keep the original and
  request Time fixed. A false or unknown comparison blocks new work
  without removing an earlier proposal. The caller owns observation
  history, source continuity and any decision to act.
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
