defmodule Wotex.Routines.ReceiptTrace do
  @moduledoc """
  Checks a finite receipt-model path against concrete routine transitions.

  Supply the regenerated `Wotex.Routines.Model`, the full request used by
  `Wotex.Routines.Analysis.run/5`, a closed receipt trace and one concrete
  event/snapshot/time frame per edge. Select either `receipt-prefix@1` or
  `satisfaction-prefix@1` in the analysis scope.

  A `wotex.routines.receipt.trace@1` names the request's `binding`, a single
  `property`, the `witness_digest` and an ordered `edges` list. Each edge has
  `from`, `event` and `to` as in the installed receipt graph. Its states contain
  the phase, proposals issued, held spend count, handoff flag, evidence and
  stopped flag, in order. All frames share one original, snapshot and frozen
  time. Repeated events use the same receipt.

  For the satisfaction profile, use `wotex.routines.satisfaction.trace@1`
  with the same fields. Its additional event and evidence are both named
  `satisfied`. A usable current Fact matching the requested Boolean must
  be present throughout, even on a path with no satisfaction event. Unsent
  completion retains any held spend and records no handoff.

  Pin the canonical digest of the complete Witness using the current program,
  source and compiler, empty initial runs, null edge, one permitted original
  and exactly the supplied number of steps. A successful replay carries that
  digest in `trace_digest`. Keep the request and trace with the replay.

  This pure check invokes no backend. It verifies correspondence under the
  supplied assumptions. It does not authenticate receipts, prove interpreter
  execution, authorize a proposal or establish a physical incident.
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
           walk(
             Enum.zip(input.edges, input.frames),
             Map.put(input.env, :edge?, relation),
             ReceiptModel.initial()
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

  defp walk(pairs, environment, initial) do
    state = %{last: initial, states: MapSet.new([initial]), events: %{}}

    result =
      Enum.reduce_while(pairs, state, fn {edge, frame}, acc ->
        case step(edge, frame, acc, environment) do
          {:ok, next} -> {:cont, next}
          error -> {:halt, error}
        end
      end)

    case result do
      %{states: states} -> {:ok, states}
      error -> error
    end
  end

  defp step(edge, frame, acc, environment) do
    with :ok <- Validation.fields(edge, ~w(from event to), [], "/edges"),
         :ok <- Validation.fields(frame, ~w(event snapshot time), [], "/frames"),
         true <- edge["from"] === acc.last,
         true <- environment.edge?.(acc.last, edge["event"], edge["to"]),
         true <- frame["snapshot"] === environment.snapshot and frame["time"] === environment.time,
         %{"original" => original} = event <- frame["event"],
         true <- original === environment.original and label(event) === edge["event"],
         true <- Map.get(acc.events, edge["event"], event) === event do
      {:ok,
       %{
         last: edge["to"],
         states: MapSet.put(acc.states, edge["to"]),
         events: Map.put(acc.events, edge["event"], event)
       }}
    else
      {:error, _} = error -> error
      _ -> Error.refusal(:receipt_trace_mismatch)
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
