defmodule Wotex.Routines.ParallelTrace do
  @moduledoc """
  Checks a labelled history of two pending writes to one Boolean Property.

  Supply the current `parallel-pending@1` model, request, a
  `wotex.routines.parallel.trace@1` record, one event/snapshot/time frame
  per edge, Profile and Limits. Use the complete request binding, a declared
  property and the digest of the complete Witness. Start with empty runs,
  null edge, one permitted original and exactly as many steps as frames.

  Keep the original, snapshot and Time fixed. Each edge has `from`, `event`
  and `to`. Start in `["fresh", 0, 0, "none"]`. The two integers retain
  held charges on paths `[0]` and `[1]`. Policy changes use a concrete
  resume. A held receipt must name a previously selected contributor.
  Repeats use the identical receipt and cannot renew spend.

  Success returns `{:ok, result}`. The labelled trace digest covers policy
  choices, while `witness` is the direct concrete replay. Each member of
  `cuts` binds a complete decision, collection and arbitration by digest.
  The consumer owns membership, authority and the history of real receipts.
  No selection authorizes a reservation or handoff.
  """

  alias Wotex.Routines.{Error, Limits, ParallelCut, ParallelModel, Profile, TraceReplay, Validation}

  @initial ["fresh", 0, 0, "none"]

  @doc "Checks every edge and complete two-branch decision before returning any result."
  @spec replay(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def replay(model, request, trace, frames, profile, limits) do
    with {:ok, input} <-
           TraceReplay.prepare(:parallel, model, request, trace, frames, profile, limits),
         {:ok, states} <- path(input),
         {:ok, witness} <- TraceReplay.run(input, states),
         {:ok, digest} <- Validation.hash(input.trace, input.limits),
         {:ok, cuts} <- cuts(input, witness["transitions"]) do
      result = %{
        "format" => "wotex.routines.parallel.replay@1",
        "trace_digest" => digest,
        "witness" => witness,
        "cuts" => cuts
      }

      with :ok <- TraceReplay.output(result, input.budget, input.limits), do: {:ok, result}
    end
  end

  defp path(input) do
    relation = ParallelModel.relation(input.program["ir"])
    env = input.env

    TraceReplay.walk(input, @initial, %{}, :parallel_trace_mismatch, fn edge, frame, events ->
      event = frame["event"]
      label = edge["event"]

      if MapSet.member?(relation, {label, edge["from"], edge["to"]}) and
           env.snapshot === frame["snapshot"] and env.time === frame["time"] and
           matches?(label, event) and Map.get(events, label, event) === event,
         do: {:ok, Map.put(events, label, event)},
         else: false
    end)
  end

  defp matches?("hold-left", event), do: held?(event, [0])
  defp matches?("hold-right", event), do: held?(event, [1])
  defp matches?(kind, event) when kind in ~w(manual cancel), do: event["kind"] == kind
  defp matches?(_, event), do: event["kind"] == "resume"

  defp held?(event, path),
    do: event["kind"] == "admission" and event["outcome"] == "held" and event["path"] === path

  defp cuts(input, transitions) when length(transitions) != length(input.edges),
    do: Error.refusal(:parallel_trace_mismatch)

  defp cuts(input, transitions) do
    result =
      [input.edges, input.frames, transitions]
      |> Enum.zip()
      |> Enum.reduce_while({:ok, nil, []}, fn {edge, frame, tx}, {:ok, prior, cuts} ->
        case ParallelCut.check(input, edge, frame, tx, prior) do
          {:ok, cut} -> {:cont, {:ok, tx["run"], [cut | cuts]}}
          error -> {:halt, error}
        end
      end)

    case result do
      {:ok, _, cuts} -> {:ok, Enum.reverse(cuts)}
      error -> error
    end
  end
end
