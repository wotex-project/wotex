defmodule Wotex.Routines.ReceiptModelTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{
    Analysis,
    Basis,
    Compiler,
    Error,
    Kernel,
    Limits,
    Model,
    Profile,
    ReceiptTrace,
    SourceTransitionOracle
  }

  setup_all do
    root =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()

    corpus =
      root
      |> Path.join("vectors/wro-01.json")
      |> File.read!()
      |> JSON.decode!()

    vector =
      root
      |> Path.join("vectors/wro-04-receipt-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    scope = Map.fetch!(vector, "scope")

    {:ok, limits} = Limits.new(corpus["limits"])

    {:ok, profile} =
      Profile.new(%{
        "source_bytes" => 65_536,
        "source_depth" => 32,
        "expanded_nodes" => 64,
        "predicate_nodes" => 64,
        "invocation_depth" => 4,
        "parallel_width" => 4,
        "effects" => 16,
        "waits" => 16,
        "active_definitions" => 64,
        "active_runs" => 64,
        "pending_work" => 64,
        "run_ms" => 86_400_000
      })

    basis = Enum.at(corpus["bases"], 2)

    source = %{
      "format" => "wotex.routines.source@1",
      "profile" => "bounded-composition@1",
      "id" => "procedure",
      "revision" => "1",
      "parameters" => %{},
      "bindings" => ["output"],
      "trigger" => %{"kind" => "manual"},
      "condition" => %{"op" => "literal", "value" => true},
      "steps" => %{
        "id" => "apply",
        "kind" => "effect",
        "binding" => "output",
        "input" => false,
        "completion" => "reported_match"
      },
      "overlap" => "reject",
      "run_ms" => 1000
    }

    context = %{
      "registry" => corpus["registry"],
      "bases" => corpus["bases"],
      "bindings" => %{
        "output" => %{
          "basis" => Map.take(basis, ~w(id version semantic_digest)),
          "thing_id" => "urn:cell:output",
          "resource_roles" => %{"target" => "cell:1"}
        }
      },
      "definitions" => [],
      "arguments" => %{},
      "compiler_basis" => "sha256:" <> String.duplicate("7", 64)
    }

    %{
      root: root,
      corpus: corpus,
      scope: scope,
      graph: vector["runner"]["edges"],
      limits: limits,
      profile: profile,
      source: source,
      context: context,
      basis: basis
    }
  end

  test "emitted receipt rules agree with public kernel and independent source AST", c do
    paths = [
      ~w(manual-first manual-proposed held held-repeat-reserved handoff handoff-repeat ack ack-repeat match-after-ack manual-completed cancel-completed),
      ~w(manual-first held handoff match manual-completed cancel-completed),
      ~w(manual-first refused manual-refused cancel-refused),
      ~w(manual-first held handoff failed manual-failed cancel-failed),
      ~w(manual-first held handoff unknown manual-unknown cancel-unknown),
      ~w(manual-first cancel-proposed manual-cancelled cancel-cancelled),
      ~w(manual-first held cancel-reserved manual-cancelled cancel-cancelled),
      ~w(manual-first held handoff cancel-handed manual-unknown cancel-unknown),
      ~w(manual-first held handoff ack cancel-acked manual-unknown cancel-unknown)
    ]

    for value <- [false, true], labels <- paths do
      source = put_in(c.source, ["steps", "input"], value)
      {:ok, program} = Compiler.compile(source, c.context, c.profile, c.limits)
      assert {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)
      {:ok, data} = Model.to_map(model, c.profile, c.limits)
      assert String.contains?(data["model_bytes"], "eq requested = #{value} .")
      rules = parse(data["model_bytes"])

      oracle =
        SourceTransitionOracle.new(source, [], %{"output" => c.basis["timing"]["deadline_ms"]})

      {snapshot, time} = inputs(c, program)
      initial = ~w(fresh 0 0 false none false)

      Enum.reduce(labels, {nil, oracle, initial, 0}, fn label, {run, oracle, state, count} ->
        event = event(c, program, label)
        assert {:ok, oracle, proposed} = SourceTransitionOracle.advance(oracle, event, time, %{})

        assert {:ok, result} =
                 Kernel.advance(
                   program,
                   event,
                   snapshot,
                   time,
                   %{"original" => run, "busy" => nil, "edge" => nil},
                   c.profile,
                   c.limits
                 )

        next = rewrite(rules, state, label)
        count = count + length(result["proposals"])
        view = SourceTransitionOracle.view(oracle, proposed)
        expected = view_state(result["run"], count)
        assert next == expected, label
        assert next == view_state(view, count), label
        assert length(proposed) == length(result["proposals"])
        for proposal <- result["proposals"], do: assert(proposal["input"] == value)
        {result["run"], oracle, next, count}
      end)

      schema =
        c.root
        |> Path.join("schemas/wro-04-model.schema.json")
        |> File.read!()
        |> JSON.decode!()
        |> ExJsonSchema.Schema.resolve()

      assert ExJsonSchema.Validator.validate(schema, c.scope) == :ok
      assert ExJsonSchema.Validator.validate(schema, data) == :ok
    end
  end

  test "unsupported receipt thresholds and incomplete analysis requests refuse", c do
    {:ok, program} = Compiler.compile(c.source, c.context, c.profile, c.limits)
    {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)

    request = %{
      "format" => "wotex.routines.analysis.request@1",
      "binding" => %{},
      "effective_limits" => %{},
      "runtime" => %{},
      "time_basis" => %{}
    }

    options = %{maude_path: "/explicit", deadline_ms: System.monotonic_time(:millisecond) + 1000}

    assert {:error, %Error{code: :missing_field}} =
             Analysis.run(model, request, options, c.profile, c.limits)

    source = put_in(c.source, ["steps", "completion"], "protocol_response")
    basis = put_in(c.basis, ["evidence", "completion"], "protocol_response")
    {:ok, digest} = Basis.semantic_digest(basis, c.limits)
    basis = %{basis | "semantic_digest" => digest}
    context = %{c.context | "bases" => List.replace_at(c.context["bases"], 2, basis)}

    registry =
      Enum.map(context["registry"], fn record ->
        if record["id"] == basis["id"], do: %{record | "semantic_digest" => digest}, else: record
      end)

    context = %{context | "registry" => registry}
    context = put_in(context, ["bindings", "output", "basis", "semantic_digest"], digest)
    {:ok, program} = Compiler.compile(source, context, c.profile, c.limits)

    assert {:error, %Error{code: :unsupported_model_scope}} =
             Model.compile(program, c.scope, c.profile, c.limits)

    bytes =
      String.replace(
        model.data["model_bytes"],
        "state(handed, 1, 1, true, ack, false)",
        "state(completed, 1, 1, true, ack, true)"
      )

    forged = %{
      model
      | data: %{
          model.data
          | "model_bytes" => bytes,
            "model_digest" => "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
        }
    }

    assert {:error, %Error{code: :stale_or_forged_model}} =
             Model.to_map(forged, c.profile, c.limits)
  end

  @tag timeout: 120_000
  test "the longest duplicate path keeps one proposal and refuses a further step", c do
    budget = %{
      "max_depth" => 256,
      "max_transitions" => 257,
      "max_states" => 2,
      "max_output_bytes" => c.limits.data["max_bytes"]
    }

    exact = sample(c, List.duplicate("manual", 256)) |> rebudget(budget)
    assert {:ok, result} = replay(c, exact)
    assert length(result["transitions"]) == 256
    assert [_] = Enum.flat_map(result["transitions"], & &1["proposals"])
    assert result["reproduced"] == false
    over = sample(c, List.duplicate("manual", 257)) |> rebudget(budget)
    assert {:error, %Error{code: :analysis_bound}} = replay(c, over)
  end

  @tag timeout: 120_000
  test "every independent graph edge replays under both Boolean literals and four properties", c do
    schema =
      c.root
      |> Path.join("schemas/wro-04-receipt-trace.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    assert length(c.graph) == 37
    assert length(Enum.uniq(c.graph)) == 37
    paths = paths(c.graph)
    assert map_size(paths) == 12

    digests = %{
      false => "sha256:79ce74c8de0263c03f35ae53929c2a323e720d6fdb32aa6dd8ea34a52fbb9c81",
      true => "sha256:382d72c9e1b7bdb096535ee7a4165cb7462360d4f4da96edf374a25a08b7ca2b"
    }

    for value <- [false, true], edge <- c.graph, property <- c.scope["claims"] do
      labels = Enum.reverse([edge["event"] | Map.fetch!(paths, edge["from"])])
      example = sample(c, labels, value, property)
      assert example.model.data["model_digest"] == digests[value]
      assert List.last(example.trace["edges"]) == edge
      assert ExJsonSchema.Validator.validate(schema, example.trace) == :ok
      assert {:ok, result} = replay(c, example)
      assert result["trace_digest"] == example.trace["witness_digest"]
      assert result["property"] == property
      assert length(result["transitions"]) == length(labels)
      assert result["reproduced"] == false
      assert result["violation_step"] == nil
    end
  end

  test "a fabricated acknowledgement completion and altered state components cannot match", c do
    example = sample(c, ~w(manual held handoff ack))
    assert {:ok, replay} = replay(c, example)
    step = get_in(replay, ["transitions", Access.at(3), "run", "steps", Access.at(0)])
    assert step["status"] == "handed_off"
    assert step["receipts"]["protocol_response"]["outcome"] == "accepted"
    refute step["receipts"]["reported_match"]

    states = [
      ["completed", 1, 1, true, "ack", true],
      ["handed", 2, 1, true, "ack", false],
      ["handed", 1, 0, true, "ack", false],
      ["handed", 1, 1, false, "ack", false],
      ["handed", 1, 1, true, "match", false],
      ["handed", 1, 1, true, "ack", true],
      ["handed", 1.0, 1, true, "ack", false]
    ]

    for state <- states do
      forged = put_in(example, [:trace, "edges", Access.at(3), "to"], state)
      assert {:error, %Error{code: :receipt_trace_mismatch}} = replay(c, forged)
    end
  end

  test "an altered binding, witness digest, projection or unsupported scope refuses reuse", c do
    example = sample(c, ~w(manual held handoff match))

    for key <- Map.keys(example.trace["binding"]) do
      forged = put_in(example.trace["binding"][key], digest("other"))
      assert {:error, %Error{code: :stale_analysis_binding}} = replay(c, forged)
    end

    forged = put_in(example.request["runtime"]["executable_version"], "replaced")
    assert {:error, %Error{code: :stale_analysis_binding}} = replay(c, forged)

    old = put_in(example.trace["witness_digest"], digest("other"))
    assert {:error, %Error{code: :stale_witness}} = replay(c, old)

    shifted = put_in(example, [:trace, "edges", Access.at(1), "from"], hd(c.graph)["from"])
    assert {:error, %Error{code: :receipt_trace_mismatch}} = replay(c, shifted)

    scope =
      c.root
      |> Path.join("vectors/wro-04-proposal-prefix.json")
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("scope")

    {:ok, model} = Model.compile(example.model.data["program"], scope, c.profile, c.limits)
    changed = %{example | model: model, request: request(model, example.request["time_basis"])}
    assert {:error, %Error{code: :unsupported_model_scope}} = replay(c, changed)
  end

  test "rehashed frames cannot replace original, receipt, stage, clock, environment or event", c do
    example = sample(c, ~w(manual held held handoff ack ack match))
    assert {:ok, _} = replay(c, example)
    frames = example.frames
    later = rehash(example, Enum.map(frames, &put_in(&1["time"]["elapsed_ms"], 21)))

    # The concrete sequence remains possible but no longer has the request's frozen time.
    assert {:ok, _} =
             Wotex.Routines.Witness.replay(
               later.model.data["program"],
               later.witness,
               c.profile,
               c.limits
             )

    assert {:error, %Error{code: :receipt_trace_mismatch}} = replay(c, later)

    canary = "other:consumer"

    changes = [
      put_in(frames, [Access.at(1), "event", "original"], canary),
      put_in(frames, [Access.at(2), "event", "ref"], canary),
      put_in(frames, [Access.at(5), "event", "ref"], canary),
      put_in(frames, [Access.at(1), "snapshot", "id"], canary),
      put_in(frames, [Access.at(2), "time", "elapsed_ms"], 21),
      put_in(frames, [Access.at(1), "event", "outcome"], "refused"),
      put_in(frames, [Access.at(3), "event", "kind"], "cancel"),
      put_in(frames, [Access.at(4), "event", "stage"], "local_queue"),
      put_in(frames, [Access.at(0), "event", "program_digest"], digest(canary)),
      put_in(frames, [Access.at(1), "event", "path"], [0]),
      put_in(frames, [Access.at(0), "event", "extra"], canary),
      put_in(frames, [Access.at(0), "snapshot", "active_programs"], []),
      put_in(frames, [Access.at(0), "event"], %{}),
      put_in(frames, [Access.at(3), "event"], nil),
      put_in(frames, [Access.at(0)], nil)
    ]

    for change <- changes do
      assert {:error, %Error{} = error} = replay(c, rehash(example, change))
      refute inspect(error) =~ canary
    end
  end

  test "closed trace, path counts, model bytes and the complete replay obey exact limits", c do
    example = sample(c, ~w(manual manual held handoff ack match))
    assert {:ok, result} = replay(c, example)
    {:ok, bytes} = Wotex.JSON.encode(result)

    bounds = %{
      "max_states" => 6,
      "max_depth" => 6,
      "max_transitions" => 6,
      "max_model_bytes" => byte_size(example.model.data["model_bytes"]),
      "max_output_bytes" => byte_size(bytes)
    }

    assert {:ok, ^result} = replay(c, rebudget(example, bounds))

    for {field, limit} <- bounds do
      changed = rebudget(example, %{field => limit - 1})
      assert {:error, %Error{code: :analysis_bound}} = replay(c, changed)
    end

    for changes <- [
          %{"edges" => []},
          %{"edges" => nil},
          %{"property" => "other"},
          %{"format" => "trace"},
          %{"extra" => nil}
        ] do
      assert {:error, %Error{}} = replay(c, %{example | trace: Map.merge(example.trace, changes)})
    end

    extra = put_in(example, [:trace, "edges", Access.at(0), "extra"], true)
    assert {:error, %Error{code: :unknown_field}} = replay(c, extra)
    assert {:error, %Error{}} = replay(c, %{example | frames: tl(example.frames)})
    assert {:error, %Error{}} = replay(c, %{example | frames: nil})
  end

  # Follow only the checked-in graph, independently of generated model syntax.
  defp paths(graph) do
    paths = %{hd(graph)["from"] => []}

    Enum.reduce(1..5, paths, fn _, previous ->
      Enum.reduce(graph, previous, fn edge, acc ->
        case Map.fetch(previous, edge["from"]) do
          {:ok, labels} -> Map.put_new(acc, edge["to"], [edge["event"] | labels])
          :error -> acc
        end
      end)
    end)
  end

  defp request(model, time) do
    program = model.data["program"]
    context = program["context"]

    runtime = %{
      "ex_maude_version" => "0.5.0",
      "ex_maude_digest" => digest("selected package closure"),
      "executable_digest" => digest("selected interpreter"),
      "executable_version" => "3.5.1",
      "parser_version" => "ex_maude.search-run.v3",
      "backend" => "port"
    }

    limits = %{
      "total_ms" => 1000,
      "max_states" => 12,
      "max_transitions" => 37,
      "max_depth" => 16,
      "max_model_bytes" => 65_536,
      "max_output_bytes" => 65_536
    }

    binding = %{
      "scope_digest" => model.data["scope_digest"],
      "model_digest" => model.data["model_digest"],
      "source_digest" => program["source_digest"],
      "ir_digest" => program["ir_digest"],
      "compiler_basis" => context["compiler_basis"],
      "behaviour_digest" => hash(context["bases"]),
      "mapping_digest" => hash(Map.take(context, ~w(registry bindings))),
      "runtime_digest" => hash(runtime),
      "policy_digest" => model.data["scope"]["policy_digest"],
      "time_basis_digest" => hash(time),
      "budget_digest" => hash(limits)
    }

    %{
      "format" => "wotex.routines.analysis.request@1",
      "binding" => binding,
      "effective_limits" => limits,
      "runtime" => runtime,
      "time_basis" => time
    }
  end

  defp sample(c, labels, value \\ false, property \\ "completion_evidence") do
    source = put_in(c.source, ["steps", "input"], value)
    {:ok, program} = Compiler.compile(source, c.context, c.profile, c.limits)
    {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)
    {snapshot, time} = inputs(c, program)
    request = request(model, time)

    edges =
      Enum.map_reduce(labels, hd(c.graph)["from"], fn label, state ->
        edge = Enum.find(c.graph, &(&1["from"] == state and &1["event"] == label))
        {edge, Map.fetch!(edge, "to")}
      end)
      |> elem(0)

    frames =
      Enum.map(labels, fn label ->
        %{"event" => event(c, program, label), "snapshot" => snapshot, "time" => time}
      end)

    witness = %{
      "format" => "wotex.routines.witness@1",
      "program_digest" => program.data["ir_digest"],
      "source_digest" => program.data["source_digest"],
      "compiler_basis" => program.data["context"]["compiler_basis"],
      "initial" => %{"edge" => nil, "runs" => []},
      "property" => property,
      "max_originals" => 1,
      "max_steps" => length(frames),
      "frames" => frames
    }

    trace = %{
      "format" => "wotex.routines.receipt.trace@1",
      "binding" => request["binding"],
      "property" => property,
      "edges" => edges,
      "witness_digest" => hash(witness)
    }

    %{model: model, request: request, trace: trace, frames: frames, witness: witness}
  end

  defp replay(c, example) do
    ReceiptTrace.replay(
      example.model,
      example.request,
      example.trace,
      example.frames,
      c.profile,
      c.limits
    )
  end

  defp rehash(example, frames) do
    witness = %{example.witness | "frames" => frames}

    %{
      example
      | trace: %{example.trace | "witness_digest" => hash(witness)},
        frames: frames,
        witness: witness
    }
  end

  defp rebudget(example, changes) do
    budget = Map.merge(example.request["effective_limits"], changes)
    binding = %{example.trace["binding"] | "budget_digest" => hash(budget)}
    request = %{example.request | "effective_limits" => budget, "binding" => binding}
    %{example | request: request, trace: %{example.trace | "binding" => binding}}
  end

  defp hash(value) do
    {:ok, bytes} = Wotex.JSON.encode(value)
    digest(bytes)
  end

  defp digest(bytes), do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  defp parse(bytes) do
    Regex.scan(
      ~r/rl \[([^\]]+)\] : state\(([^)]+)\) => state\(([^)]+)\) \./,
      bytes,
      capture: :all_but_first
    )
    |> Map.new(fn [label, left, right] ->
      {label, {String.split(left, ", "), String.split(right, ", ")}}
    end)
  end

  defp rewrite(rules, state, label) do
    {left, right} = Map.fetch!(rules, label)

    substitutions =
      Enum.zip(left, state)
      |> Enum.reduce(%{}, fn {pattern, value}, found ->
        if String.contains?(pattern, ":"), do: Map.put(found, pattern, value), else: found
      end)

    assert Enum.map(left, &Map.get(substitutions, &1, &1)) == state
    Enum.map(right, &Map.get(substitutions, &1, &1))
  end

  defp view_state(run, count) do
    step = hd(run["steps"])
    phase = if step["status"] == "handed_off", do: "handed", else: step["status"]
    receipts = step["receipts"]

    evidence =
      cond do
        match?(%{"outcome" => "accepted"}, receipts["reported_match"]) -> "match"
        match?(%{"outcome" => "accepted"}, receipts["protocol_response"]) -> "ack"
        true -> "none"
      end

    status = run["status"] || run["outcome"]
    stopped = status in ~w(partial completed refused failed unknown cancelled expired)

    [
      phase,
      to_string(count),
      to_string(length(run["spent"])),
      to_string(receipts["handoff"] != nil),
      evidence,
      to_string(stopped)
    ]
  end

  defp event(c, program, label) do
    base = %{"original" => "original:one", "program_digest" => program.data["ir_digest"]}

    cond do
      String.starts_with?(label, "manual") ->
        Map.put(base, "kind", "manual")

      String.starts_with?(label, "cancel") ->
        Map.put(base, "kind", "cancel")

      String.starts_with?(label, "held") ->
        Map.merge(base, %{
          "kind" => "admission",
          "path" => [],
          "ref" => "receipt:held",
          "outcome" => "held"
        })

      label == "refused" ->
        Map.merge(base, %{
          "kind" => "admission",
          "path" => [],
          "ref" => "receipt:refused",
          "outcome" => "refused"
        })

      String.starts_with?(label, "handoff") ->
        Map.merge(base, %{"kind" => "handoff", "path" => [], "ref" => "receipt:handoff"})

      true ->
        result(c, base, label)
    end
  end

  defp result(c, base, label) do
    stage = if String.starts_with?(label, "match"), do: "reported_match", else: "protocol_response"
    outcome = if label in ~w(failed unknown), do: label, else: "accepted"
    ref = if label == "ack-repeat", do: "ack", else: label

    Map.merge(base, %{
      "kind" => "result",
      "path" => [],
      "ref" => "receipt:" <> ref,
      "outcome" => outcome,
      "stage" => stage,
      "report_contract" => if(stage == "reported_match", do: c.basis["evidence"]["report_contract"])
    })
  end

  defp inputs(c, program) do
    snapshot = %{
      "id" => "snapshot:one",
      "membership_generation" => "membership:one",
      "active_programs" => [program.data["ir_digest"]],
      "resource_revisions" => %{"urn:cell:output" => 1, "cell:1" => 1},
      "binding_bases" => %{
        "output" => %{
          "profile_digest" => c.basis["semantic_digest"],
          "source_id" => "output:one",
          "source_epoch" => "connection:one",
          "source_time_basis" => nil
        }
      },
      "facts" => %{"output" => nil}
    }

    time = %{
      "epoch" => "boot:one",
      "clock_generation" => "clock:one",
      "elapsed_ms" => 20,
      "utc_low_ms" => nil,
      "utc_high_ms" => nil
    }

    {snapshot, time}
  end
end
