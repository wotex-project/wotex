defmodule Wotex.Routines.ProposalTrace do
  @moduledoc """
  Checks one path of the inert `proposal-prefix@1` model.

  Supply the model and full analysis request, a
  `wotex.routines.proposal.trace@1` record and one concrete frame for
  each edge. Use `property` to select `proposal_once` or
  `fixed_absolute_proposal`. Bind the same eleven subjects in `binding`
  and the canonical digest of the complete Witness in `witness_digest`.
  Begin with no runs, a null edge and one permitted original. Set the
  Witness step limit to the exact number of frames.

  Each member of `edges` has `from`, `event` and `to`. Start in
  `["fresh", 0]`. The first `manual` enters `["proposed", 1]` and
  `cancel` enters `["cancelled", 1]` only after a proposal. Another
  manual submission or repeated cancellation preserves the count.
  All frames share one snapshot, original and request time.

  A match returns the concrete `Wotex.Routines.Witness` replay.
  This pure check neither starts a search nor authenticates history.
  An inert proposal grants no authority and establishes no physical effect.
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
