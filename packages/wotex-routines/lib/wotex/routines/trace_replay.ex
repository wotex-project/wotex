defmodule Wotex.Routines.TraceReplay do
  @moduledoc false

  alias Wotex.Routines.{AnalysisRequest, Error, Limits, Profile, Validation, Witness}

  @fields ~w(format binding property witness_digest edges)
  @traces %{
    proposal: {"proposal-prefix@1", "wotex.routines.proposal.trace@1", :invalid_proposal_trace},
    receipt: {"receipt-prefix@1", "wotex.routines.receipt.trace@1", :invalid_receipt_trace},
    satisfaction:
      {"satisfaction-prefix@1", "wotex.routines.satisfaction.trace@1", :invalid_receipt_trace},
    delay: {"delay-prefix@1", "wotex.routines.delay.trace@1", :invalid_delay_trace}
  }

  # Bind every subject before a projection reads its path. Keep the
  # transition relations and their checks of the concrete result separate.
  @doc false
  @spec prepare(
          :delay | :proposal | :receipt | :satisfaction,
          term(),
          term(),
          term(),
          term(),
          Profile.t(),
          Limits.t()
        ) ::
          {:ok, map()} | {:error, Error.t()}
  def prepare(kind, model, request, trace, frames, profile, limits) do
    {scope, format, invalid} = Map.fetch!(@traces, kind)

    with {:ok, prepared} <- AnalysisRequest.prepare(model, request, profile, limits),
         {:ok, trace, limits} <- Validation.admit(trace, limits, nil),
         :ok <- identity(prepared, trace, scope, format),
         {:ok, frames, _} <- Validation.admit(frames, limits, nil),
         :ok <- check_path(prepared, trace["edges"], frames, invalid),
         {:ok, env} <- environment(hd(frames), prepared, invalid) do
      {:ok,
       %{
         program: prepared.model["program"],
         profile: profile,
         limits: limits,
         budget: prepared.request["effective_limits"],
         trace: trace,
         edges: trace["edges"],
         frames: frames,
         env: env
       }}
    end
  end

  @doc false
  @spec run(map(), MapSet.t()) :: {:ok, map()} | {:error, Error.t()}
  def run(input, states) do
    if MapSet.size(states) <= input.budget["max_states"] do
      with {:ok, witness} <- witness(input.program, input.trace, input.frames, input.limits),
           {:ok, replay} <- Witness.replay(input.program, witness, input.profile, input.limits),
           :ok <- output(replay, input.budget, input.limits) do
        {:ok, replay}
      end
    else
      Error.refusal(:analysis_bound)
    end
  end

  # All fixed-time projections bind every frame to one snapshot and
  # original. Each model supplies its own relation and event labels.
  @doc false
  @spec frozen(map(), list(), (list(), term(), term() -> boolean()), (map() -> term()), atom()) ::
          {:ok, MapSet.t()} | {:error, Error.t()}
  def frozen(input, initial, edge?, label, mismatch) do
    environment = Map.merge(input.env, %{edge?: edge?, label: label, mismatch: mismatch})
    pairs = Enum.zip(input.edges, input.frames)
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
         true <- original === environment.original and environment.label.(event) === edge["event"],
         true <- Map.get(acc.events, edge["event"], event) === event do
      {:ok,
       %{
         last: edge["to"],
         states: MapSet.put(acc.states, edge["to"]),
         events: Map.put(acc.events, edge["event"], event)
       }}
    else
      {:error, _} = error -> error
      _ -> Error.refusal(environment.mismatch)
    end
  end

  defp identity(
         %{model: %{"scope" => %{"profile" => name} = scope}} = prepared,
         trace,
         name,
         format
       ) do
    with :ok <- Validation.fields(trace, @fields),
         :ok <- Validation.choice(trace["format"], [format], "/format"),
         :ok <- Validation.choice(trace["property"], scope["claims"], "/property"),
         :ok <- Validation.digest(trace["witness_digest"], "/witness_digest") do
      if trace["binding"] === prepared.binding,
        do: :ok,
        else: Error.refusal(:stale_analysis_binding)
    end
  end

  defp identity(_, _, _, _), do: Error.refusal(:unsupported_model_scope)

  defp check_path(prepared, [_ | _] = edges, frames, _)
       when is_list(edges) and is_list(frames) and length(edges) == length(frames) do
    budget = prepared.request["effective_limits"]

    if length(edges) <= min(256, min(budget["max_depth"], budget["max_transitions"])) and
         byte_size(prepared.model["model_bytes"]) <= budget["max_model_bytes"],
       do: :ok,
       else: Error.refusal(:analysis_bound)
  end

  defp check_path(_, _, _, invalid), do: Error.refusal(invalid)

  defp environment(%{"event" => %{"original" => original}, "snapshot" => snapshot}, prepared, _) do
    digest = prepared.binding["ir_digest"]

    case snapshot do
      %{"active_programs" => [^digest]} ->
        {:ok, %{original: original, snapshot: snapshot, time: prepared.request["time_basis"]}}

      _ ->
        Error.refusal(:unsupported_model_scope, "/snapshot")
    end
  end

  defp environment(_, _, invalid), do: Error.refusal(invalid)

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

  defp output(replay, budget, limits) do
    with {:ok, bytes} <- Wotex.JSON.encode(replay, Validation.json_options(limits.data)),
         true <- byte_size(bytes) <= budget["max_output_bytes"] do
      :ok
    else
      _ -> Error.refusal(:analysis_bound)
    end
  end
end
