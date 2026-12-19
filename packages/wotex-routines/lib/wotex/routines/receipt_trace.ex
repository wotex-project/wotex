defmodule Wotex.Routines.ReceiptTrace do
  @moduledoc """
  Checks a finite receipt-model path against concrete routine transitions.

  Supply the regenerated `Wotex.Routines.Model`, the full request used by
  `Wotex.Routines.Analysis.run/5`, a closed receipt trace and one concrete
  event/snapshot/time frame per edge. Only `receipt-prefix@1` is supported.

  A `wotex.routines.receipt.trace@1` names the request's `binding`, a single
  `property`, the `witness_digest` and an ordered `edges` list. Each edge has
  `from`, `event` and `to` as in the installed receipt graph. Its states contain
  the phase, proposals issued, held spend count, handoff flag, evidence and
  stopped flag, in order. All frames share one original, snapshot and frozen
  time. Repeated events use the same receipt.

  Pin the canonical digest of the complete Witness using the current program,
  source and compiler, empty initial runs, null edge, one permitted original
  and exactly the supplied number of steps. A successful replay carries that
  digest in `trace_digest`. Keep the request and trace with the replay.

  This pure check invokes no backend. It verifies correspondence under the
  supplied assumptions. It does not authenticate receipts, prove interpreter
  execution, authorize a proposal or establish a physical incident.
  """

  alias Wotex.Routines.{
    AnalysisRequest,
    Error,
    Limits,
    Profile,
    ReceiptModel,
    Validation,
    Witness
  }

  @fields ~w(format binding property witness_digest edges)
  @terminal ~w(completed refused failed unknown cancelled expired partial)

  @doc "Replays a current labelled path and returns its checked concrete Witness result."
  @spec replay(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def replay(model, request, trace, frames, profile, limits) do
    with {:ok, prepared} <- AnalysisRequest.prepare(model, request, profile, limits),
         {:ok, trace, limits} <- Validation.admit(trace, limits, nil),
         :ok <- identity(prepared, trace),
         {:ok, frames, _} <- Validation.admit(frames, limits, nil),
         :ok <- check_path(prepared, trace["edges"], frames),
         program = prepared.model["program"],
         {:ok, witness} <- witness(program, trace, frames, limits),
         {:ok, replay} <- Witness.replay(program, witness, profile, limits),
         :ok <- compare(program, trace["edges"], replay["transitions"]),
         :ok <- output(replay, request["effective_limits"], limits) do
      {:ok, replay}
    end
  end

  defp identity(
         %{model: %{"scope" => %{"profile" => "receipt-prefix@1"} = scope}} = prepared,
         trace
       ) do
    with :ok <- Validation.fields(trace, @fields),
         :ok <- Validation.choice(trace["format"], ["wotex.routines.receipt.trace@1"], "/format"),
         :ok <- Validation.choice(trace["property"], scope["claims"], "/property"),
         :ok <- Validation.digest(trace["witness_digest"], "/witness_digest") do
      if trace["binding"] === prepared.binding,
        do: :ok,
        else: Error.refusal(:stale_analysis_binding)
    end
  end

  defp identity(_, _), do: Error.refusal(:unsupported_model_scope)

  defp check_path(prepared, [_ | _] = edges, frames)
       when is_list(edges) and is_list(frames) and length(edges) == length(frames) do
    budget = prepared.request["effective_limits"]
    count = length(edges)
    initial = ReceiptModel.initial()

    if count <= min(256, min(budget["max_depth"], budget["max_transitions"])) and
         byte_size(prepared.model["model_bytes"]) <= budget["max_model_bytes"] do
      with {:ok, environment} <- environment(hd(frames), prepared),
           {:ok, states} <- walk(Enum.zip(edges, frames), environment, initial) do
        if MapSet.size(states) <= budget["max_states"],
          do: :ok,
          else: Error.refusal(:analysis_bound)
      end
    else
      Error.refusal(:analysis_bound)
    end
  end

  defp check_path(_, _, _), do: Error.refusal(:invalid_receipt_trace)

  defp environment(%{"event" => %{"original" => original}, "snapshot" => snapshot}, prepared) do
    digest = prepared.binding["ir_digest"]

    case snapshot do
      %{"active_programs" => [^digest]} ->
        {:ok, %{original: original, snapshot: snapshot, time: prepared.request["time_basis"]}}

      _ ->
        Error.refusal(:unsupported_model_scope, "/snapshot")
    end
  end

  defp environment(_, _), do: Error.refusal(:invalid_receipt_trace)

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
         true <- ReceiptModel.edge?(acc.last, edge["event"], edge["to"]),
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

  defp label(%{"kind" => kind}) when kind in ~w(manual cancel handoff), do: kind
  defp label(%{"kind" => "admission", "outcome" => kind}) when kind in ~w(held refused), do: kind

  defp label(%{"kind" => "result", "stage" => "reported_match", "outcome" => "accepted"}),
    do: "match"

  defp label(%{"kind" => "result", "stage" => "protocol_response", "outcome" => "accepted"}),
    do: "ack"

  defp label(%{"kind" => "result", "stage" => "protocol_response", "outcome" => outcome})
       when outcome in ~w(failed unknown), do: outcome

  defp label(_), do: nil

  defp witness(program, trace, frames, limits) do
    witness = %{
      "format" => "wotex.routines.witness@1",
      "property" => trace["property"],
      "program_digest" => program["ir_digest"],
      "source_digest" => program["source_digest"],
      "compiler_basis" => program["context"]["compiler_basis"],
      "initial" => %{"runs" => [], "edge" => nil},
      "max_originals" => 1,
      "max_steps" => length(frames),
      "frames" => frames
    }

    with {:ok, digest} <- Validation.hash(witness, limits) do
      if digest == trace["witness_digest"],
        do: {:ok, witness},
        else: Error.refusal(:stale_witness, "/witness_digest")
    end
  end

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

  defp output(replay, budget, limits) do
    with {:ok, bytes} <- Wotex.JSON.encode(replay, Validation.json_options(limits.data)),
         true <- byte_size(bytes) <= budget["max_output_bytes"] do
      :ok
    else
      _ -> Error.refusal(:analysis_bound)
    end
  end
end
