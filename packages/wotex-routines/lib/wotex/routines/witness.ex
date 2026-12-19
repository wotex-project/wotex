defmodule Wotex.Routines.Witness do
  @moduledoc """
  Replays a finite supplied counterexample through the pure routine kernel.

  `Wotex.Routines.Witness.replay/4` takes a compiled program, closed witness
  map, `Wotex.Routines.Profile` and `Wotex.Routines.Limits`. The witness binds
  the exact program/source/compiler identities, selects a software property,
  and supplies initial retained runs/edge plus complete event/snapshot/time
  frames. It selects at most 256 frames and 1,024 originals, further bounded
  by the caller's Limits. Initial state may contain at most one live run.

  Replay retains an original ledger, calls `Wotex.Routines.Kernel.advance/7`
  for each frame and checks `"proposal_once"`, `"fixed_absolute_proposal"`,
  `"held_spend_retained"`, `"stopped_continuation"`, `"completion_evidence"`,
  `"delay_not_early"`, `"deadline_closed"` or `"condition_required"`.
  The delay check accepts only a two-step root sequence
  of a delay followed by an effect. It checks the elapsed time since the
  delay began. The deadline check compares the accepted elapsed time of
  each new proposal with the exclusive root deadline. Success returns
  `{:ok, result}` with the trace/program identities, complete transitions,
  `"reproduced"` and the first zero-based `"violation_step"` or `nil`.
  Invalid inputs or failed transition correspondence return `{:error, error}`
  with a `Wotex.Routines.Error`. Full nested results must fit the supplied
  limits without truncation.

  The fixed proposal check takes the same single Boolean Property write
  as `proposal-prefix@1`. Every emitted descriptor must match the installed
  binding, root step and run identity, including the completion threshold.
  A transition with no proposal meets that property vacuously. Use
  `Wotex.Routines.ProposalTrace.replay/6` to check the required emission,
  count and event sequence as well.

  The condition check selects the single comparison and Boolean write
  supported by `condition-prefix@1`. Every new proposal requires a true
  comparison at its own frame. Unknown observations block emission.
  A previously proposed step may remain in history when the input changes.

  The completion-evidence property accepts a coherent satisfied receipt for an
  unsent absolute Property write requiring `"reported_match"`, as well as the
  existing qualified handoff/result stages. `Wotex.Routines.Run` still checks
  receipt, path and held-spend coherence, and a fresh satisfaction frame must
  pass the kernel's current Fact qualification. A retained receipt is history;
  replay does not manufacture handoff or refund admission spend. This concrete
  replay support does not broaden `Wotex.Routines.Model`'s frozen model scopes.

  The consumer supplies the finite environment, authentic originals, qualified
  observations and clock bases. Replay performs no model search, persistence
  or physical effect. A nonviolating trace proves no universal safety claim,
  and neither result authenticates history or grants execution authority.
  """

  alias Wotex.Routines.{
    Compiler,
    Edge,
    Error,
    Kernel,
    Limits,
    Model,
    Profile,
    Run,
    Validation,
    WitnessProperties
  }

  @fields ~w(format property program_digest source_digest compiler_basis max_steps max_originals initial frames)
  @properties ~w(proposal_once fixed_absolute_proposal condition_required held_spend_retained stopped_continuation completion_evidence delay_not_early deadline_closed)
  @terminal ~w(completed refused failed unknown cancelled expired partial)

  @doc "Replays a closed finite Witness under a fully regenerated current Program."
  @spec replay(term(), term(), Profile.t(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def replay(program, witness, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, program} <- Compiler.to_map(program, profile, limits),
         {:ok, witness, limits} <- Validation.admit(witness, limits, nil),
         :ok <- check(witness, program, limits),
         {:ok, initial} <- initial(witness, program, profile, limits),
         {:ok, trace_digest} <- Validation.hash(witness, limits),
         {:ok, state} <- replay_frames(witness, program, initial, profile, limits) do
      result = %{
        "format" => "wotex.routines.replay@1",
        "property" => witness["property"],
        "trace_digest" => trace_digest,
        "program_digest" => program["ir_digest"],
        "source_digest" => program["source_digest"],
        "compiler_basis" => program["context"]["compiler_basis"],
        "reproduced" => state.violation != nil,
        "violation_step" => state.violation,
        "transitions" => Enum.reverse(state.transitions)
      }

      with :ok <- Validation.bounded(result, limits), do: {:ok, result}
    end
  end

  defp check(witness, program, limits) do
    with :ok <- Validation.fields(witness, @fields),
         :ok <- Validation.choice(witness["format"], ["wotex.routines.witness@1"], "/format"),
         :ok <- Validation.choice(witness["property"], @properties, "/property"),
         :ok <- property_scope(witness["property"], program),
         :ok <- selection(witness["max_steps"], 256, limits, "/max_steps"),
         :ok <- selection(witness["max_originals"], 1024, limits, "/max_originals"),
         :ok <- correspondence(witness, program) do
      case witness["frames"] do
        frames when is_list(frames) and frames != [] ->
          if length(frames) <= witness["max_steps"],
            do: :ok,
            else: Error.refusal(:witness_step_bound, "/frames")

        _ ->
          Error.refusal(:invalid_type, "/frames")
      end
    end
  end

  defp property_scope("condition_required", program) do
    if Model.condition_program?(program),
      do: :ok,
      else: Error.refusal(:unsupported_model_scope, "/property")
  end

  defp property_scope("fixed_absolute_proposal", program) do
    if Model.proposal_program?(program),
      do: :ok,
      else: Error.refusal(:unsupported_model_scope, "/property")
  end

  defp property_scope("delay_not_early", %{
         "ir" => %{
           "steps" => %{
             "kind" => "sequence",
             "steps" => [%{"kind" => "delay"}, %{"kind" => "effect"}]
           }
         }
       }),
       do: :ok

  defp property_scope("delay_not_early", _),
    do: Error.refusal(:unsupported_model_scope, "/property")

  defp property_scope(_, _), do: :ok

  defp selection(value, maximum, limits, path) do
    with :ok <- Validation.integer(value, limits, path, 1) do
      if value <= maximum and value <= limits.data["max_collection_size"],
        do: :ok,
        else: Error.refusal(:witness_bound, path)
    end
  end

  defp correspondence(witness, program) do
    subjects = %{
      "program_digest" => program["ir_digest"],
      "source_digest" => program["source_digest"],
      "compiler_basis" => program["context"]["compiler_basis"]
    }

    Validation.each(Map.to_list(subjects), fn {key, expected} ->
      if witness[key] == expected, do: :ok, else: Error.refusal(:stale_witness, "/" <> key)
    end)
  end

  defp initial(witness, program, profile, limits) do
    initial = witness["initial"]

    with :ok <- Validation.fields(initial, ~w(runs edge), [], "/initial"),
         {:ok, runs} <- runs(initial["runs"], witness["max_originals"], program, profile, limits),
         {:ok, edge} <- edge(initial["edge"], program, profile, limits) do
      {:ok,
       %{
         runs: Map.new(runs, &{&1["original"], &1}),
         edge: edge,
         seen: WitnessProperties.started(runs),
         transitions: [],
         prefix: {2, 1},
         violation: nil
       }}
    end
  end

  defp runs(values, maximum, program, profile, limits) when is_list(values) do
    if length(values) > maximum,
      do: Error.refusal(:witness_original_bound, "/initial/runs"),
      else: checked_runs(values, program, profile, limits)
  end

  defp runs(_, _, _, _, _), do: Error.refusal(:invalid_type, "/initial/runs")

  defp checked_runs(values, program, profile, limits) do
    result =
      Enum.reduce_while(values, {:ok, []}, fn value, {:ok, runs} ->
        case Run.to_map(value, program, profile, limits) do
          {:ok, run} -> {:cont, {:ok, [run | runs]}}
          error -> {:halt, error}
        end
      end)

    with {:ok, runs} <- result,
         true <- length(runs) == length(Enum.uniq_by(runs, & &1["original"])),
         true <- Enum.count(runs, &(&1["status"] not in @terminal)) <= 1 do
      {:ok, Enum.reverse(runs)}
    else
      false -> Error.refusal(:incoherent_witness_history, "/initial/runs")
      error -> error
    end
  end

  defp edge(nil, _, _, _), do: {:ok, nil}
  defp edge(value, program, profile, limits), do: Edge.to_map(value, program, profile, limits)

  defp replay_frames(witness, program, initial, profile, limits) do
    Enum.reduce_while(Enum.with_index(witness["frames"]), {:ok, initial}, fn {frame, index},
                                                                             {:ok, state} ->
      case frame(frame, index, state, witness, program, profile, limits) do
        {:ok, state} -> {:cont, {:ok, state}}
        error -> {:halt, error}
      end
    end)
  end

  defp frame(frame, index, state, witness, program, profile, limits) do
    with :ok <- Validation.fields(frame, ~w(event snapshot time), [], "/frames/#{index}"),
         prior = prior(state, frame["event"]),
         {:ok, transition} <-
           Kernel.advance(
             program,
             frame["event"],
             frame["snapshot"],
             frame["time"],
             prior,
             profile,
             limits
           ),
         {:ok, runs} <- retain(state.runs, transition["run"], witness["max_originals"]),
         {:ok, prefix} <- charge(transition, state.prefix, limits) do
      violated =
        if witness["property"] == "condition_required" do
          WitnessProperties.condition_violated?(transition, program, frame, limits)
        else
          WitnessProperties.violated?(
            witness["property"],
            prior["original"],
            transition,
            program,
            state.seen
          )
        end

      seen = Enum.reduce(transition["proposals"], state.seen, &MapSet.put(&2, &1["step_original"]))

      {:ok,
       %{
         state
         | runs: runs,
           edge: transition["edge"],
           seen: seen,
           transitions: [transition | state.transitions],
           prefix: prefix,
           violation: if(state.violation == nil and violated, do: index, else: state.violation)
       }}
    end
  end

  # Kernel already checked each complete transition, including integer bounds.
  # Encode a singleton to check the extra array depth. Its two brackets are
  # shared across the prefix and every additional member costs one comma.
  # The Witness step ceiling already fits the array member limit.
  defp charge(transition, {bytes, nodes}, limits) do
    opts = Validation.json_options(limits.data)
    separator = if nodes == 1, do: 0, else: 1

    with {:ok, single} <- Wotex.JSON.encode([transition], opts),
         size = bytes + byte_size(single) - 2 + separator,
         true <- size <= limits.data["max_bytes"],
         count = count_nodes(transition, nodes),
         true <- count <= limits.data["max_nodes"] do
      {:ok, {size, count}}
    else
      _ -> Error.refusal(:limit_or_json_error)
    end
  end

  # Wotex.JSON counts the container and each value. Object keys only cost bytes.
  defp count_nodes(values, count) when is_list(values),
    do: Enum.reduce(values, count + 1, &count_nodes/2)

  defp count_nodes(values, count) when is_map(values),
    do: :maps.fold(fn _, value, acc -> count_nodes(value, acc) end, count + 1, values)

  defp count_nodes(_, count), do: count + 1

  defp prior(state, event) do
    original = if is_map(event), do: Map.get(state.runs, event["original"]), else: nil

    busy =
      Enum.find_value(state.runs, fn {_, run} ->
        if run["status"] not in @terminal, do: run
      end)

    %{"original" => original, "busy" => busy, "edge" => state.edge}
  end

  defp retain(runs, nil, _), do: {:ok, runs}

  defp retain(runs, run, maximum) do
    runs = Map.put(runs, run["original"], run)

    if map_size(runs) <= maximum,
      do: {:ok, runs},
      else: Error.refusal(:witness_original_bound, "/frames")
  end
end
