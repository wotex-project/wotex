defmodule Wotex.Routines.ParallelTrace do
  @moduledoc """
  Checks an example with two writes at the same time against the real kernel.

  An analysis works on a simple model. This plays a path of that model with a real program and
  `Wotex.Routines.Arbitration`. The scope of the analysis is `parallel-pending@1`; both writes are for the same Boolean
  Property.

  Supply the model, the request, a trace in the format `wotex.routines.parallel.trace@1`, and one event, snapshot and time for
  each step. The run, snapshot and time stay the same.

  An edge has `from`, `event` and `to`. The first state is `["fresh", 0, 0, "none"]`. The two numbers say how many permissions
  are held for the first and second write. If you change what is permitted, the event is a `resume`. Only a write that was
  selected can get a permission. The same receipt twice does not count again.

  The result has:

  | Member | Contents |
  | --- | --- |
  | `trace_digest` | The digest of the trace, with your choices |
  | `witness` | The path as the kernel played it |
  | `cuts` | For each step, the digests of the decision, collection and arbitration |

  `witness_digest` in the trace is the digest of the complete `Wotex.Routines.Witness`: without runs or trigger at the start,
  with one permitted run and exactly as many steps as you supply.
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
