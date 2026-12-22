defmodule Wotex.Routines.ReceiptTrace do
  @moduledoc """
  Checks an example of receipts from an analysis against the real kernel.

  An analysis works on a simple model. When it finds a path that breaks a rule, `replay/6`
  plays the same path with a real program, so you know that it is not a mistake in the model.

  Supply the model, the request that you gave to `Wotex.Routines.Analysis.run/5`, the trace and
  one event, snapshot and time for each step.

  | Scope of the analysis | Format of the trace |
  | --- | --- |
  | `receipt-prefix@1` | `wotex.routines.receipt.trace@1` |
  | `satisfaction-prefix@1` | `wotex.routines.satisfaction.trace@1` |

  A trace has the `binding` of the request, one `property`, the `witness_digest` and the
  `edges`. An edge has `from`, `event` and `to`. A state is a list: phase, number of proposals,
  number of held permissions, whether it was sent, the evidence and whether it stopped.

  All steps have the same run, snapshot and time. An event that occurs twice has the same
  receipt. With the second scope, a usable fact with the wanted value must be there from the
  start, also if the path does not use it.

  `witness_digest` is the digest of the complete `Wotex.Routines.Witness`: without runs or
  trigger at the start, with one permitted run and exactly as many steps as you supply. The
  result repeats it as `trace_digest`. Save the request and the trace with the result.

  A match is about this path only. It does not run the analysis tool or prove that receipts
  are real.
  """

  alias Wotex.Routines.{
    Error,
    Limits,
    ObservationView,
    Profile,
    ReceiptModel,
    Snapshot,
    TraceReplay,
    Validation
  }

  @terminal ~w(completed refused failed unknown cancelled expired partial)

  @doc "Replays a current labelled path and returns its checked concrete Witness result."
  @spec replay(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def replay(model, request, trace, frames, profile, limits) do
    kind = kind(trace)

    with {:ok, input} <-
           TraceReplay.prepare(kind, model, request, trace, frames, profile, limits),
         {:ok, relation} <- relation(kind, input),
         {:ok, states} <-
           TraceReplay.frozen(
             input,
             ReceiptModel.initial(),
             relation,
             &label/1,
             :receipt_trace_mismatch
           ),
         {:ok, replay} <- TraceReplay.run(input, states),
         :ok <- compare(input.program, input.edges, replay["transitions"]) do
      {:ok, replay}
    end
  end

  defp kind(%{"format" => "wotex.routines.satisfaction.trace@1"}), do: :satisfaction
  defp kind(_), do: :receipt

  defp relation(:receipt, _), do: {:ok, &ReceiptModel.edge?/3}

  # The graph assumes a current match even on an ordinary receipt path.
  # Check the frozen snapshot once, before accepting any of its edges.
  defp relation(:satisfaction, input) do
    node = input.program["ir"]["steps"]

    with {:ok, profile} <- Profile.new(input.profile),
         {:ok, snapshot} <-
           Snapshot.for_program(input.env.snapshot, input.program, profile, input.limits) do
      values = ObservationView.values(input.program, snapshot, input.env.time, input.limits)

      if Map.get(values, node["binding"]) === {:known, node["input"]},
        do: {:ok, &ReceiptModel.satisfaction_edge?/3},
        else: Error.refusal(:unsupported_model_scope, "/snapshot/facts")
    end
  end

  defp label(%{"kind" => kind}) when kind in ~w(manual cancel handoff satisfied), do: kind
  defp label(%{"kind" => "admission", "outcome" => kind}) when kind in ~w(held refused), do: kind

  defp label(%{"kind" => "result", "stage" => "reported_match", "outcome" => "accepted"}),
    do: "match"

  defp label(%{"kind" => "result", "stage" => "protocol_response", "outcome" => "accepted"}),
    do: "ack"

  defp label(%{"kind" => "result", "stage" => "protocol_response", "outcome" => outcome})
       when outcome in ~w(failed unknown), do: outcome

  defp label(_), do: nil

  defp compare(program, edges, transitions) do
    literal = program["ir"]["steps"]["input"]

    Validation.each(Enum.zip(edges, transitions), fn {edge, transition} ->
      expected = if edge["from"] == ReceiptModel.initial(), do: [literal], else: []
      actual = Enum.map(transition["proposals"], & &1["input"])

      count = Enum.at(edge["from"], 1) + length(actual)

      if actual === expected and view(transition["run"], count) === edge["to"],
        do: :ok,
        else: Error.refusal(:receipt_trace_mismatch)
    end)
  end

  defp view(%{"steps" => [step]} = run, count) do
    phase = if step["status"] == "handed_off", do: "handed", else: step["status"]
    receipts = step["receipts"]

    evidence =
      cond do
        match?(%{"outcome" => "matched"}, receipts["satisfied"]) -> "satisfied"
        match?(%{"outcome" => "accepted"}, receipts["reported_match"]) -> "match"
        match?(%{"outcome" => "accepted"}, receipts["protocol_response"]) -> "ack"
        true -> "none"
      end

    [
      phase,
      count,
      length(run["spent"]),
      receipts["handoff"] != nil,
      evidence,
      run["status"] in @terminal
    ]
  end

  defp view(_, _), do: nil
end
