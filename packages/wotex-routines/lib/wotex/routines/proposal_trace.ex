defmodule Wotex.Routines.ProposalTrace do
  @moduledoc """
  Checks an example with one write from an analysis against the real kernel.

  An analysis works on a simple model. This plays a path of that model with a real program. The scope of the analysis is
  `proposal-prefix@1`.

  Supply the model, the request that you gave to `Wotex.Routines.Analysis.run/5`, a trace in the format
  `wotex.routines.proposal.trace@1`, and one event, snapshot and time for each step. The snapshot, run and time stay the same.

  The `property` of the trace is `proposal_once` or `fixed_absolute_proposal`.

  | From | Event | To |
  | --- | --- | --- |
  | `["fresh", 0]` | `manual` | `["proposed", 1]` |
  | `["proposed", 1]` | `cancel` | `["cancelled", 1]` |

  The same event again changes nothing. A path starts in the first state.

  `witness_digest` is the digest of the complete `Wotex.Routines.Witness`: without runs or trigger at the start, with one
  permitted run and exactly as many steps as you supply. The result is that witness.
  """

  alias Wotex.Routines.{Error, Limits, Profile, TraceReplay, Validation, WitnessProperties}

  @fresh ["fresh", 0]
  @proposed ["proposed", 1]
  @cancelled ["cancelled", 1]
  @edges %{
    {@fresh, "manual"} => @proposed,
    {@proposed, "manual"} => @proposed,
    {@proposed, "cancel"} => @cancelled,
    {@cancelled, "manual"} => @cancelled,
    {@cancelled, "cancel"} => @cancelled
  }

  @doc "Checks the frozen path, exact proposal descriptor and every concrete transition."
  @spec replay(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def replay(model, request, trace, frames, profile, limits) do
    with {:ok, input} <-
           TraceReplay.prepare(:proposal, model, request, trace, frames, profile, limits),
         {:ok, states} <-
           TraceReplay.frozen(input, @fresh, &edge?/3, & &1["kind"], :proposal_trace_mismatch),
         {:ok, replay} <- TraceReplay.run(input, states),
         :ok <- compare(input, replay["transitions"]) do
      {:ok, replay}
    end
  end

  defp edge?(from, event, to), do: Map.fetch(@edges, {from, event}) === {:ok, to}

  defp compare(input, transitions) do
    Validation.each(Enum.zip(input.edges, transitions), fn {edge, transition} ->
      [phase, count] = edge["to"]
      [_, before] = edge["from"]

      if before + length(transition["proposals"]) == count and
           WitnessProperties.fixed_proposal?(transition, input.program) and
           consistent?(transition, phase),
         do: :ok,
         else: Error.refusal(:proposal_trace_mismatch)
    end)
  end

  defp consistent?(
         %{
           "outcome" => status,
           "run" => %{
             "status" => status,
             "spent" => [],
             "steps" => [%{"path" => [], "status" => phase, "receipts" => receipts}]
           }
         },
         phase
       ) do
    status == if(phase == "proposed", do: "running", else: "cancelled") and
      Enum.all?(receipts, fn {_, receipt} -> is_nil(receipt) end)
  end

  defp consistent?(_, _), do: false
end
