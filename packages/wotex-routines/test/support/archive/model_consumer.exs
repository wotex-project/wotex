defmodule ProposalModelArchiveConsumerTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias ArchiveModel.Workers

  alias Wotex.Routines.{
    Analysis,
    AnalysisResult,
    Compiler,
    ConditionTrace,
    DelayTrace,
    Error,
    Limits,
    Model,
    ParallelTrace,
    Profile,
    ProposalTrace,
    ReceiptTrace,
    Witness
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

    scope =
      root
      |> Path.join("vectors/wro-04-proposal-prefix.json")
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("scope")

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
      "compiler_basis" => System.fetch_env!("WOTEX_ROUTINES_COMPILER_BASIS")
    }

    %{
      source: source,
      context: context,
      scope: scope,
      fact: corpus["fact"],
      profile: profile,
      limits: limits,
      basis: basis
    }
  end

  test "released public search facade executes both generated model literals and finite prefixes",
       c do
    for value <- [false, true] do
      {:ok, program} =
        Compiler.compile(
          put_in(c.source, ["steps", "input"], value),
          c.context,
          c.profile,
          c.limits
        )

      {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)
      receipt = search(model.data["model_bytes"], "state(fresh, 0)", "S:State", nil)
      assert receipt.termination == :completed_declared_bound
      assert length(receipt.solutions) == 3

      assert receipt.model_digest == model.data["model_digest"]

      literal = search(model.data["model_bytes"], "requested", "B:Bool", nil)
      assert length(literal.solutions) == 1
      assert hd(literal.solutions).substitution["B:Bool"] == to_string(value)

      IO.write(
        "native model runtime: #{receipt.executable_version}; " <>
          "executable sha256: #{receipt.executable_digest}\n"
      )
    end
  end

  test "a native mutated-model counterexample cannot become a concretely validated runtime incident",
       c do
    {:ok, program} = Compiler.compile(c.source, c.context, c.profile, c.limits)
    {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)

    original =
      search(
        model.data["model_bytes"],
        "state(fresh, 0)",
        "state(P:Phase, N:Nat)",
        "N:Nat > 1 = true"
      )

    assert original.solutions == []

    assert original.termination == :completed_declared_bound,
           inspect(Map.take(original, [:error, :depth_probe]))

    mutated =
      String.replace(
        model.data["model_bytes"],
        "state(proposed, 1) => state(proposed, 1)",
        "state(proposed, 1) => state(proposed, 2)"
      )

    receipt = search(mutated, "state(fresh, 0)", "state(P:Phase, N:Nat)", "N:Nat > 1 = true")
    assert length(receipt.solutions) >= 1
    assert receipt.model_digest != original.model_digest
    frame = frame(c, program)

    witness = %{
      "format" => "wotex.routines.witness@1",
      "property" => "proposal_once",
      "program_digest" => program.data["ir_digest"],
      "source_digest" => program.data["source_digest"],
      "compiler_basis" => program.data["context"]["compiler_basis"],
      "max_steps" => 2,
      "max_originals" => 1,
      "initial" => %{"runs" => [], "edge" => nil},
      "frames" => [frame, frame]
    }

    assert {:ok, replay} = Witness.replay(program, witness, c.profile, c.limits)
    assert replay["reproduced"] == false
  end

  test "public runner binds actual native identity and all phases without positive admission", c do
    for value <- [false, true] do
      {:ok, program} =
        Compiler.compile(
          put_in(c.source, ["steps", "input"], value),
          c.context,
          c.profile,
          c.limits
        )

      {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)
      identity = search(model.data["model_bytes"], "requested", "B:Bool", nil)
      request = analysis_request(model, identity)
      # Enumerating the three states needs depth two. Replaying a stopped
      # self-loop from the start needs one more step under the same binding.
      budget = Map.put(request["effective_limits"], "max_depth", 3)

      request =
        request
        |> Map.put("effective_limits", budget)
        |> put_in(["binding", "budget_digest"], hash(budget))

      options = %{
        maude_path: System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH"),
        deadline_ms: System.monotonic_time(:millisecond) + 5000
      }

      assert {:ok, result} = Analysis.run(model, request, options, c.profile, c.limits)
      assert result.data["execution"] == "completed_bounded", inspect(result)
      check_completion(c, model, request, result)
      check_proposal_paths(c, program, model, request, value)
      assert result.data["admission"] == "inconclusive"
      assert result.data["counts"] == %{"states" => 3, "transitions" => 5}
      assert result.data["findings"] == []
      expired = %{options | deadline_ms: System.monotonic_time(:millisecond) - 1}
      assert {:ok, result} = Analysis.run(model, request, expired, c.profile, c.limits)
      assert result.data["execution"] == "timeout"

      assert {:error, %Error{code: :analysis_completion_mismatch}} =
               Analysis.verify_completion(result, program, c.scope, request, c.profile, c.limits)

      stale = put_in(request, ["binding", "runtime_digest"], digest("changed"))

      assert {:error, %Error{code: :stale_analysis_binding}} =
               Analysis.run(model, stale, options, c.profile, c.limits)
    end
  end

  test "native staged-receipt model preserves held spend and completion threshold", c do
    scope =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-receipt-prefix.json")
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("scope")

    {:ok, program} = Compiler.compile(c.source, c.context, c.profile, c.limits)
    {:ok, model} = Model.compile(program, scope, c.profile, c.limits)

    query = %{
      module: "ROUTINE-RECEIPT-PREFIX",
      initial: "state(fresh, 0, 0, false, none, false)",
      pattern: "S:State",
      max_depth: 8,
      max_solutions: 64
    }

    options = [
      maude_path: System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH"),
      timeout: 2000,
      max_response_bytes: 65_536,
      deadline_ms: System.monotonic_time(:millisecond) + 2000
    ]

    assert {:ok, receipt} =
             ExMaude.Verification.SearchRun.run(model.data["model_bytes"], query, options)

    assert receipt.termination == :completed_declared_bound,
           inspect(Map.take(receipt, [:error, :depth_probe]))

    states = Enum.map(receipt.solutions, &String.replace(&1.substitution["S:State"], ~r/\s+/, ""))
    assert "state(completed,1,1,true,match,true)" in states
    assert "state(unknown,1,1,true,ack,true)" in states
    refute "state(completed,1,1,true,ack,true)" in states

    mutant =
      String.replace(
        model.data["model_bytes"],
        "state(handed, 1, 1, true, none, false) => state(handed, 1, 1, true, ack, false)",
        "state(handed, 1, 1, true, none, false) => state(completed, 1, 1, true, ack, true)"
      )

    assert mutant != model.data["model_bytes"]
    counter_query = %{query | pattern: "state(completed, N:Nat, S:Nat, H:Bool, ack, true)"}
    options = Keyword.put(options, :deadline_ms, System.monotonic_time(:millisecond) + 2000)
    assert {:ok, counter} = ExMaude.Verification.SearchRun.run(mutant, counter_query, options)
    assert length(counter.solutions) >= 1
    assert counter.model_digest != model.data["model_digest"]
    check_acknowledgement(c, program, model, receipt, counter)
  end

  test "public receipt runner executes its own complete scope and preserves both requested literals",
       c do
    scope =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-receipt-prefix.json")
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("scope")

    for value <- [false, true] do
      {:ok, program} =
        Compiler.compile(
          put_in(c.source, ["steps", "input"], value),
          c.context,
          c.profile,
          c.limits
        )

      {:ok, model} = Model.compile(program, scope, c.profile, c.limits)

      query = %{
        module: "ROUTINE-RECEIPT-PREFIX",
        initial: "requested",
        pattern: "B:Bool",
        max_depth: 5,
        max_solutions: 13
      }

      path = System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")

      native = [
        maude_path: path,
        timeout: 2000,
        max_response_bytes: 65_536,
        deadline_ms: System.monotonic_time(:millisecond) + 2000
      ]

      assert {:ok, identity} =
               ExMaude.Verification.SearchRun.run(model.data["model_bytes"], query, native)

      request = analysis_request(model, identity)
      options = %{maude_path: path, deadline_ms: System.monotonic_time(:millisecond) + 5000}
      assert {:ok, result} = Analysis.run(model, request, options, c.profile, c.limits)
      assert result.data["execution"] == "completed_bounded", inspect(result)
      check_completion(c, model, request, result)
      assert result.data["admission"] == "inconclusive"
      assert result.data["counts"] == %{"states" => 12, "transitions" => 37}
      assert result.data["findings"] == []
      expired = %{options | deadline_ms: System.monotonic_time(:millisecond) - 1}
      assert {:ok, timeout} = Analysis.run(model, request, expired, c.profile, c.limits)
      assert timeout.data["execution"] == "timeout"
      stale = put_in(request, ["binding", "runtime_digest"], digest("changed"))

      assert {:error, %Error{code: :stale_analysis_binding}} =
               Analysis.run(model, stale, options, c.profile, c.limits)
    end
  end

  test "the installed runner enumerates parallel decisions and both ordered inputs", c do
    vector =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-parallel-pending.json")
      |> File.read!()
      |> JSON.decode!()

    path = System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")

    query = %{
      module: "ROUTINE-PARALLEL-PENDING",
      initial: "state(fresh, 0, 0, none)",
      pattern: "S:State",
      max_depth: 6,
      max_solutions: 26
    }

    for sample <- vector["runner"]["cases"] do
      [left, right] = sample["inputs"]

      source = %{
        c.source
        | "steps" => %{
            "id" => "pair",
            "kind" => "parallel",
            "branches" => [
              %{c.source["steps"] | "id" => "left", "input" => left},
              %{c.source["steps"] | "id" => "right", "input" => right}
            ]
          }
      }

      assert {:ok, program} = Compiler.compile(source, c.context, c.profile, c.limits)
      assert {:ok, model} = Model.compile(program, vector["scope"], c.profile, c.limits)
      deadline = System.monotonic_time(:millisecond) + 5000
      native = [maude_path: path, timeout: 2000, max_response_bytes: 65_536, deadline_ms: deadline]
      identity = parallel_search(model, native, query, sample)

      request = analysis_request(model, identity)
      options = %{maude_path: path, deadline_ms: deadline}
      assert {:ok, result} = Analysis.run(model, request, options, c.profile, c.limits)
      assert result.data["execution"] == "completed_bounded", inspect(result)
      assert result.data["admission"] == "inconclusive"

      assert result.data["counts"] == %{
               "states" => 25,
               "transitions" => sample["labelled_edge_count"]
             }

      check_completion(c, model, request, result)
      check_parallel_paths(c, program, model, request, sample["normal"])
    end
  end

  test "the installed runner distinguishes false and unknown before and after the write", c do
    vector =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-condition-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    query = %{
      module: "ROUTINE-CONDITION-PREFIX",
      initial: "state(fresh, 0, none)",
      pattern: "S:State",
      max_depth: 2,
      max_solutions: 9
    }

    path = System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")
    expected = Enum.map(vector["runner"]["states"], &("state(" <> Enum.join(&1, ",") <> ")"))
    sensor = hd(c.context["bases"])

    context =
      put_in(c.context, ["bindings", "sensor"], %{
        "basis" => Map.take(sensor, ~w(id version semantic_digest)),
        "thing_id" => c.fact["thing_id"],
        "resource_roles" => %{}
      })

    for literal <- [false, true], op <- ~w(eq gt lt) do
      source = %{
        c.source
        | "bindings" => ~w(output sensor),
          "condition" => %{"op" => op, "binding" => "sensor", "value" => 2000},
          "steps" => %{c.source["steps"] | "input" => literal}
      }

      assert {:ok, program} = Compiler.compile(source, context, c.profile, c.limits)
      assert {:ok, model} = Model.compile(program, vector["scope"], c.profile, c.limits)
      deadline = System.monotonic_time(:millisecond) + 5000
      native = [maude_path: path, timeout: 2000, max_response_bytes: 65_536, deadline_ms: deadline]

      assert {:ok, identity} =
               ExMaude.Verification.SearchRun.run(model.data["model_bytes"], query, native)

      assert identity.termination == :completed_declared_bound

      states =
        Enum.map(identity.solutions, &String.replace(&1.substitution["S:State"], ~r/\s+/, ""))

      assert Enum.sort(states) == Enum.sort(expected)

      for count <- [0, 1], truth <- ~w(unknown unmet) do
        assert "state(blocked,#{count},#{truth})" in states
      end

      request = analysis_request(model, identity)
      options = %{maude_path: path, deadline_ms: deadline}
      assert {:ok, result} = Analysis.run(model, request, options, c.profile, c.limits)
      assert result.data["execution"] == "completed_bounded", inspect(result)
      assert result.data["counts"] == %{"states" => 8, "transitions" => 44}
      assert result.data["admission"] == "inconclusive"
      check_completion(c, model, request, result)

      check_condition_paths(c, program, model, request, op)

      changed = put_in(source, ["condition", "value"], 2001)
      assert {:ok, other} = Compiler.compile(changed, context, c.profile, c.limits)

      assert {:error, %Error{}} =
               Analysis.verify_completion(
                 result,
                 other,
                 vector["scope"],
                 request,
                 c.profile,
                 c.limits
               )
    end
  end

  test "the installed runner distinguishes unsent matches from handed reports", c do
    vector =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-satisfaction-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    query = %{
      module: "ROUTINE-SATISFACTION-PREFIX",
      initial: "state(fresh, 0, 0, false, none, false)",
      pattern: "S:State",
      max_depth: 5,
      max_solutions: 15
    }

    path = System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")
    expected = Enum.map(vector["runner"]["states"], &("state(" <> Enum.join(&1, ",") <> ")"))

    for value <- [false, true] do
      source = put_in(c.source, ["steps", "input"], value)
      assert {:ok, program} = Compiler.compile(source, c.context, c.profile, c.limits)
      assert {:ok, model} = Model.compile(program, vector["scope"], c.profile, c.limits)
      deadline = System.monotonic_time(:millisecond) + 5000
      native = [maude_path: path, timeout: 2000, max_response_bytes: 65_536, deadline_ms: deadline]

      assert {:ok, identity} =
               ExMaude.Verification.SearchRun.run(model.data["model_bytes"], query, native)

      assert identity.termination == :completed_declared_bound

      states =
        Enum.map(identity.solutions, &String.replace(&1.substitution["S:State"], ~r/\s+/, ""))

      assert Enum.sort(states) == Enum.sort(expected)
      assert "state(completed,1,0,false,satisfied,true)" in states
      assert "state(completed,1,1,false,satisfied,true)" in states
      assert "state(completed,1,1,true,match,true)" in states

      {request, first} = satisfaction_case(c, program, analysis_request(model, identity))
      options = %{maude_path: path, deadline_ms: deadline}
      assert {:ok, result} = Analysis.run(model, request, options, c.profile, c.limits)
      assert result.data["execution"] == "completed_bounded", inspect(result)
      check_completion(c, model, request, result)
      assert result.data["counts"] == %{"states" => 14, "transitions" => 45}
      assert result.data["admission"] == "inconclusive"
      assert result.data["findings"] == []
      check_satisfaction(c, program, model, request, first)
    end
  end

  test "a delayed Boolean effect reaches the exact elapsed states with the installed runner", c do
    vector =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-delay-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    for value <- [false, true], {pause, budget} <- [{2, 4}, {100, 1000}] do
      steps = %{
        "id" => "procedure",
        "kind" => "sequence",
        "steps" => [
          %{"id" => "pause", "kind" => "delay", "duration_ms" => pause},
          %{c.source["steps"] | "input" => value}
        ]
      }

      source = %{c.source | "steps" => steps, "run_ms" => budget}
      assert {:ok, program} = Compiler.compile(source, c.context, c.profile, c.limits)
      assert {:ok, model} = Model.compile(program, vector["scope"], c.profile, c.limits)

      query = %{
        module: "ROUTINE-DELAY-PREFIX",
        initial: "requested",
        pattern: "B:Bool",
        max_depth: 5,
        max_solutions: 21
      }

      path = System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")
      deadline = System.monotonic_time(:millisecond) + 5000
      native = [maude_path: path, timeout: 2000, max_response_bytes: 65_536, deadline_ms: deadline]

      assert {:ok, identity} =
               ExMaude.Verification.SearchRun.run(model.data["model_bytes"], query, native)

      request = analysis_request(model, identity)
      options = %{maude_path: path, deadline_ms: deadline}
      assert {:ok, result} = Analysis.run(model, request, options, c.profile, c.limits)
      assert result.data["execution"] == "completed_bounded", inspect(result)
      check_completion(c, model, request, result)
      assert result.data["counts"] == %{"states" => 20, "transitions" => 68}
      assert result.data["admission"] == "inconclusive"
      assert result.data["findings"] == []
      check_delayed_path(c, model, program, request, pause, budget)
    end
  end

  test "a lost worker or caller releases the selected interpreter in either search", c do
    {program, model, request} = analysis_case(c)
    supervisor = start_supervised!({Task.Supervisor, max_children: 1})

    Workers.observe(fn tag ->
      sessions =
        for phase <- [:states, :literal], loss <- [:worker, :caller] do
          task = analyze(supervisor, c, model, request)
          first = Workers.hold(tag)

          observed =
            if phase == :literal do
              complete(first, task)
              [first, Workers.hold(tag)]
            else
              [first]
            end

          held = List.last(observed)
          assert {:error, :max_children} = Task.Supervisor.start_child(supervisor, fn -> :ok end)
          ordinary_proposal(c, program)
          interrupt(loss, task, held)
          Workers.clear(tag)

          replacement = analyze(supervisor, c, model, request)

          restarted =
            for _ <- 1..2 do
              worker = Workers.hold(tag)
              complete(worker, replacement)
              worker
            end

          assert {:ok, result} = Task.await(replacement)
          assert result.data["execution"] == "completed_bounded"
          assert result.data["counts"] == %{"states" => 3, "transitions" => 5}
          assert result.data["admission"] == "inconclusive"
          assert result.data["findings"] == []
          Workers.clear(tag)
          observed ++ restarted
        end

      all = List.flatten(sessions)
      assert length(all) == 14
      assert length(Enum.uniq_by(all, & &1.worker)) == 14
      assert length(Enum.uniq_by(all, & &1.port)) == 14
    end)
  end

  test "a live interpreter and a completed pair of searches each respect the output budget", c do
    {_, model, request} = analysis_case(c)
    supervisor = start_supervised!({Task.Supervisor, max_children: 1})

    Workers.observe(fn tag ->
      task = analyze(supervisor, c, model, output_limit(request, 1))
      worker = Workers.hold(tag)
      Workers.release(worker)
      Workers.retired(worker, {:shutdown, :response_too_large}, :normal)
      Workers.receipt(tag, task.pid, :output_truncation)
      assert {:error, %Error{code: :analysis_output_bound}} = Task.await(task)
      Workers.clear(tag)

      task = analyze(supervisor, c, model, output_limit(request, 1024))
      for _ <- 1..2, do: complete(Workers.hold(tag), task)
      assert {:error, %Error{code: :analysis_output_bound}} = Task.await(task)
      Workers.clear(tag)
    end)
  end

  test "the literal search cannot renew a deadline consumed after state enumeration", c do
    {_, model, request} = analysis_case(c)
    supervisor = start_supervised!({Task.Supervisor, max_children: 1})

    Workers.observe(fn tag ->
      deadline = System.monotonic_time(:millisecond) + 1_000
      task = analyze(supervisor, c, model, request, deadline)
      complete(Workers.hold(tag), task)
      worker = Workers.hold(tag)
      Process.sleep(max(0, deadline + 2 - System.monotonic_time(:millisecond)))
      Workers.release(worker)
      Workers.retired(worker, :normal)
      Workers.receipt(tag, task.pid, :timeout)
      assert {:ok, result} = Task.await(task)
      assert result.data["execution"] == "timeout"
      assert result.data["reason"] == "budget_exhausted"
      assert result.data["admission"] == "inconclusive"
      assert result.data["findings"] == []
      assert result.data["counts"] == %{"states" => nil, "transitions" => nil}
      Workers.clear(tag)
    end)
  end

  defp check_parallel_paths(c, program, model, request, normal) do
    labels =
      ~w(manual prefer-right hold-right prefer-right hold-right prefer-left hold-left cancel resume)

    bounded = put_in(request, ["effective_limits", "max_depth"], length(labels))
    request = output_limit(bounded, 524_288)
    first = Map.put(frame(c, program), "time", request["time_basis"])
    frames = Enum.map(labels, &%{first | "event" => parallel_event(first["event"], &1)})
    right = if normal == "joint", do: "joint", else: "left-suppressed"
    left = if normal == "joint", do: "joint", else: "right-suppressed"

    states = [
      ["fresh", 0, 0, "none"],
      ["live", 0, 0, normal],
      ["live", 0, 0, right],
      ["live", 0, 1, normal],
      ["live", 0, 1, right],
      ["live", 0, 1, normal],
      ["live", 0, 1, left],
      ["live", 1, 1, normal],
      ["cancelled", 1, 1, "none"],
      ["cancelled", 1, 1, "none"]
    ]

    edges =
      Enum.zip_with([states, labels, tl(states)], fn [from, label, to] ->
        %{"from" => from, "event" => label, "to" => to}
      end)

    for property <- model.data["scope"]["claims"] do
      {trace, witness} = trace(program, request, "parallel", property, {frames, edges})
      assert {:ok, direct} = Witness.replay(program, witness, c.profile, c.limits)
      refute direct["reproduced"]

      assert {:ok, replay} =
               ParallelTrace.replay(model, request, trace, frames, c.profile, c.limits)

      assert replay["witness"] === direct
      assert replay["trace_digest"] == hash(trace)
      assert length(replay["cuts"]) == length(labels)

      assert Enum.map(direct["transitions"], &length(&1["run"]["spent"])) == [
               0,
               0,
               1,
               1,
               1,
               1,
               2,
               2,
               2
             ]

      changed = put_in(frames, [Access.at(4), "event", "ref"], "replacement")
      bound = %{trace | "witness_digest" => hash(%{witness | "frames" => changed})}

      assert {:error, %Error{code: :parallel_trace_mismatch}} =
               ParallelTrace.replay(model, request, bound, changed, c.profile, c.limits)
    end
  end

  defp parallel_event(event, "hold-" <> side) do
    index = if side == "left", do: 0, else: 1

    Map.merge(event, %{
      "kind" => "admission",
      "path" => [index],
      "ref" => "hold:#{index}",
      "outcome" => "held"
    })
  end

  defp parallel_event(event, name) when name in ~w(manual cancel), do: %{event | "kind" => name}
  defp parallel_event(event, _), do: %{event | "kind" => "resume"}

  defp parallel_search(model, native, query, sample) do
    bytes = model.data["model_bytes"]
    assert {:ok, identity} = ExMaude.Verification.SearchRun.run(bytes, query, native)
    assert identity.termination == :completed_declared_bound
    states = Enum.map(identity.solutions, &String.replace(&1.substitution["S:State"], ~r/\s+/, ""))
    assert length(Enum.uniq(states)) == 25
    assert length(states) == 25
    assert "state(fresh,0,0,none)" in states

    for a <- 0..1, b <- 0..1 do
      assert "state(cancelled,#{a},#{b},none)" in states

      for choice <- [
            sample["normal"] | ~w(left-unknown right-refused left-suppressed right-suppressed)
          ] do
        assert "state(live,#{a},#{b},#{choice})" in states
      end
    end

    inputs = %{query | initial: "requested", pattern: "I:Inputs"}
    assert {:ok, pair} = ExMaude.Verification.SearchRun.run(bytes, inputs, native)
    assert pair.termination == :completed_declared_bound
    assert [%{substitution: %{"I:Inputs" => value}}] = pair.solutions
    assert String.replace(value, ~r/\s+/, "") == "pair(#{Enum.join(sample["inputs"], ",")})"
    identity
  end

  defp check_condition_paths(c, program, model, request, op) do
    first = frame(c, program)
    time = observation_time(first["time"], c.fact)
    basis = Map.take(c.fact, ~w(profile_digest source_id source_epoch source_time_basis))

    snapshot =
      first["snapshot"]
      |> put_in(["binding_bases", "sensor"], basis)
      |> put_in(["resource_revisions", c.fact["thing_id"]], 1)

    {met, unmet} =
      case op do
        "eq" -> {2000, 2001}
        "gt" -> {2001, 2000}
        "lt" -> {1999, 2000}
      end

    readings = [nil, unmet, met, nil, met, nil, nil]
    events = ~w(manual-unknown resume-unmet resume-met manual-unknown resume-met cancel resume)
    proposed = ["proposed", 1, "met"]
    stopped = ["cancelled", 1, "none"]

    states = [
      ["fresh", 0, "none"],
      ["blocked", 0, "unknown"],
      ["blocked", 0, "unmet"],
      proposed,
      ["blocked", 1, "unknown"],
      proposed,
      stopped,
      stopped
    ]

    edges =
      Enum.zip([states, tl(states), events])
      |> Enum.map(fn {from, to, event} -> %{"from" => from, "event" => event, "to" => to} end)

    frames =
      readings
      |> Enum.zip(events)
      |> Enum.with_index(1)
      |> Enum.map(fn {{value, event}, index} ->
        sample =
          if value,
            do: %{c.fact | "value" => value, "id" => "sample:#{index}", "sequence" => index}

        observed = put_in(snapshot["facts"]["sensor"], sample)
        kind = hd(String.split(event, "-"))

        %{
          "time" => time,
          "event" => %{first["event"] | "kind" => kind},
          "snapshot" => %{observed | "id" => "snapshot:#{index}"}
        }
      end)

    limits = %{request["effective_limits"] | "max_depth" => length(edges)}

    binding = %{
      request["binding"]
      | "time_basis_digest" => hash(time),
        "budget_digest" => hash(limits)
    }

    request = %{request | "time_basis" => time, "effective_limits" => limits, "binding" => binding}
    replay_condition(c, program, model, request, {frames, edges})
  end

  defp replay_condition(c, program, model, request, {frames, edges}) do
    for property <- model.data["scope"]["claims"] do
      {trace, witness} = trace(program, request, "condition", property, {frames, edges})

      assert {:ok, replay} =
               ConditionTrace.replay(model, request, trace, frames, c.profile, c.limits)

      assert {:ok, ^replay} = Witness.replay(program, witness, c.profile, c.limits)
      refute replay["reproduced"]

      assert Enum.map(replay["transitions"], &length(&1["proposals"])) == [0, 0, 1, 0, 0, 0, 0]
      assert List.last(replay["transitions"])["outcome"] == "cancelled"

      changed = put_in(frames, [Access.at(1), "snapshot", "facts", "sensor"], nil)
      bound = %{trace | "witness_digest" => hash(%{witness | "frames" => changed})}

      assert {:error, %Error{code: :condition_trace_mismatch}} =
               ConditionTrace.replay(model, request, bound, changed, c.profile, c.limits)
    end
  end

  defp trace(program, request, kind, property, {frames, edges}) do
    witness = %{
      "format" => "wotex.routines.witness@1",
      "program_digest" => program.data["ir_digest"],
      "source_digest" => program.data["source_digest"],
      "compiler_basis" => program.data["context"]["compiler_basis"],
      "initial" => %{"runs" => [], "edge" => nil},
      "max_originals" => 1,
      "max_steps" => length(frames),
      "frames" => frames,
      "property" => property
    }

    trace = %{
      "format" => "wotex.routines.#{kind}.trace@1",
      "binding" => request["binding"],
      "property" => property,
      "witness_digest" => hash(witness),
      "edges" => edges
    }

    {trace, witness}
  end

  defp observation_time(time, fact) do
    {:ok, instant, _} = DateTime.from_iso8601(fact["source_time"])
    utc = DateTime.to_unix(instant, :millisecond) + 500

    Map.merge(time, %{
      "format" => "wotex.routines.time@2",
      "utc_generation" => "utc:1",
      "elapsed_ms" => 20,
      "utc_low_ms" => utc,
      "utc_high_ms" => utc
    })
  end

  defp satisfaction_case(c, program, request) do
    first = frame(c, program)
    time = observation_time(first["time"], c.fact)

    fact = %{
      c.fact
      | "thing_id" => c.context["bindings"]["output"]["thing_id"],
        "affordance_name" => c.basis["affordance"]["name"],
        "value" => program.data["ir"]["steps"]["input"],
        "unit" => nil,
        "profile_digest" => c.basis["semantic_digest"],
        "source_id" => "source:1"
    }

    snapshot =
      first["snapshot"]
      |> put_in(["facts", "output"], fact)
      |> put_in(["binding_bases", "output", "source_time_basis"], fact["source_time_basis"])

    request = put_in(request, ["binding", "time_basis_digest"], hash(time))
    {%{request | "time_basis" => time}, %{first | "time" => time, "snapshot" => snapshot}}
  end

  defp check_satisfaction(c, program, model, request, first) do
    manual = first["event"]

    held =
      Map.merge(manual, %{
        "kind" => "admission",
        "path" => [],
        "ref" => "held:1",
        "outcome" => "held"
      })

    satisfied =
      Map.merge(manual, %{
        "kind" => "satisfied",
        "path" => [],
        "ref" => "satisfied:1",
        "fact_id" => c.fact["id"],
        "report_contract" => c.basis["evidence"]["report_contract"]
      })

    fresh = ["fresh", 0, 0, false, "none", false]
    proposed = ["proposed", 1, 0, false, "none", false]
    reserved = ["reserved", 1, 1, false, "none", false]

    for spend <- [0, 1] do
      completed = ["completed", 1, spend, false, "satisfied", true]
      prior = if spend == 0, do: proposed, else: reserved
      charge = if spend == 0, do: [], else: [{proposed, "held", held, reserved}]

      steps =
        [{fresh, "manual", manual, proposed} | charge] ++
          [
            {prior, "satisfied", satisfied, completed},
            {completed, "satisfied", satisfied, completed}
          ]

      frames = Enum.map(steps, fn {_, _, event, _} -> %{first | "event" => event} end)

      edges =
        Enum.map(steps, fn {from, event, _, to} ->
          %{"from" => from, "event" => event, "to" => to}
        end)

      replay_satisfaction(c, program, model, request, {spend, frames, edges})
    end
  end

  defp replay_satisfaction(c, program, model, request, {spend, frames, edges}) do
    for property <- model.data["scope"]["claims"] do
      {trace, witness} = trace(program, request, "satisfaction", property, {frames, edges})

      assert {:ok, replay} = ReceiptTrace.replay(model, request, trace, frames, c.profile, c.limits)
      assert {:ok, ^replay} = Witness.replay(program, witness, c.profile, c.limits)
      assert replay["reproduced"] == false
      [done, duplicate] = Enum.take(replay["transitions"], -2)
      assert done["run"] === duplicate["run"]
      assert length(done["run"]["spent"]) == spend

      assert [%{"receipts" => %{"satisfied" => %{"outcome" => "matched"}, "handoff" => nil}}] =
               done["run"]["steps"]

      missing = Enum.map(frames, &put_in(&1["snapshot"]["facts"]["output"], nil))
      changed = %{trace | "witness_digest" => hash(%{witness | "frames" => missing})}

      assert {:error, %Error{code: :unsupported_model_scope}} =
               ReceiptTrace.replay(model, request, changed, missing, c.profile, c.limits)
    end
  end

  defp check_delayed_path(c, model, program, request, pause, budget) do
    initial = frame(c, program)

    frames = [
      initial
      | Enum.map([pause - 1, pause, budget - 1, budget], fn offset ->
          %{
            initial
            | "event" => %{initial["event"] | "kind" => "resume"},
              "time" => %{initial["time"] | "elapsed_ms" => offset}
          }
        end)
    ]

    states = [
      ["fresh", 0, 0],
      ["waiting", 0, 0],
      ["waiting", pause - 1, 0],
      ["proposed", pause, 1],
      ["proposed", budget - 1, 1],
      ["expired", budget, 1]
    ]

    edges =
      Enum.zip([states, tl(states), ~w(manual early due last deadline)])
      |> Enum.map(fn {from, to, label} -> %{"from" => from, "event" => label, "to" => to} end)

    for claim <- ~w(proposal_once delay_not_early deadline_closed stopped_continuation) do
      {trace, witness} = trace(program, request, "delay", claim, {frames, edges})

      assert {:ok, replay} = DelayTrace.replay(model, request, trace, frames, c.profile, c.limits)
      assert {:ok, ^replay} = Witness.replay(program, witness, c.profile, c.limits)
      assert replay["reproduced"] == false
      assert Enum.map(replay["transitions"], &length(&1["proposals"])) == [0, 0, 1, 0, 0]
      run = List.last(replay["transitions"])["run"]
      assert run["status"] == "expired"
      assert run["reason"] == "deadline_elapsed"
      assert List.last(run["steps"])["started_ms"] == pause
      assert run["spent"] == []

      changed = put_in(frames, [Access.at(2), "time", "elapsed_ms"], pause - 1)
      bound = %{trace | "witness_digest" => hash(%{witness | "frames" => changed})}

      assert {:error, %Error{code: :delay_trace_mismatch}} =
               DelayTrace.replay(model, request, bound, changed, c.profile, c.limits)
    end
  end

  defp check_acknowledgement(c, program, model, receipt, mutant) do
    request = analysis_request(model, receipt)
    frame = frame(c, program)
    event = Map.put(frame["event"], "path", [])
    held = Map.merge(event, %{"kind" => "admission", "ref" => "permit:1", "outcome" => "held"})
    handoff = Map.merge(event, %{"kind" => "handoff", "ref" => "handoff:1"})

    ack =
      Map.merge(event, %{
        "kind" => "result",
        "ref" => "ack:1",
        "outcome" => "accepted",
        "stage" => "protocol_response",
        "report_contract" => nil
      })

    frames = [frame | Enum.map([held, handoff, ack], &%{frame | "event" => &1})]

    states = [
      ["fresh", 0, 0, false, "none", false],
      ["proposed", 1, 0, false, "none", false],
      ["reserved", 1, 1, false, "none", false],
      ["handed", 1, 1, true, "none", false],
      ["handed", 1, 1, true, "ack", false]
    ]

    edges =
      Enum.zip([states, tl(states), ~w(manual held handoff ack)])
      |> Enum.map(fn {from, to, label} -> %{"from" => from, "event" => label, "to" => to} end)

    {trace, witness} = trace(program, request, "receipt", "completion_evidence", {frames, edges})

    assert {:ok, replay} = ReceiptTrace.replay(model, request, trace, frames, c.profile, c.limits)
    assert {:ok, ^replay} = Witness.replay(program, witness, c.profile, c.limits)
    assert replay["reproduced"] == false
    step = get_in(replay, ["transitions", Access.at(3), "run", "steps", Access.at(0)])
    assert step["status"] == "handed_off"
    assert step["receipts"]["protocol_response"]["outcome"] == "accepted"
    refute step["receipts"]["reported_match"]

    changed = put_in(trace, ["binding", "model_digest"], mutant.model_digest)

    assert {:error, %Error{code: :stale_analysis_binding}} =
             ReceiptTrace.replay(model, request, changed, frames, c.profile, c.limits)

    false_completion = ["completed", 1, 1, true, "ack", true]
    changed = put_in(trace, ["edges", Access.at(3), "to"], false_completion)

    assert {:error, %Error{code: :receipt_trace_mismatch}} =
             ReceiptTrace.replay(model, request, changed, frames, c.profile, c.limits)
  end

  defp output_limit(request, bytes) do
    bounded = put_in(request, ["effective_limits", "max_output_bytes"], bytes)
    put_in(bounded, ["binding", "budget_digest"], hash(bounded["effective_limits"]))
  end

  defp analysis_case(c) do
    {:ok, program} = Compiler.compile(c.source, c.context, c.profile, c.limits)
    {:ok, model} = Model.compile(program, c.scope, c.profile, c.limits)
    identity = search(model.data["model_bytes"], "requested", "B:Bool", nil)
    {program, model, analysis_request(model, identity)}
  end

  defp analyze(
         supervisor,
         c,
         model,
         request,
         deadline \\ System.monotonic_time(:millisecond) + 5_000
       ) do
    options = %{
      maude_path: System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH"),
      deadline_ms: deadline
    }

    # A task result may precede the supervisor's exit notification.
    await_capacity(supervisor, System.monotonic_time(:millisecond) + 1_000)

    Task.Supervisor.async_nolink(supervisor, fn ->
      Analysis.run(model, request, options, c.profile, c.limits)
    end)
  end

  defp await_capacity(supervisor, deadline) do
    if Task.Supervisor.children(supervisor) != [] do
      assert System.monotonic_time(:millisecond) < deadline
      Process.sleep(1)
      await_capacity(supervisor, deadline)
    end
  end

  defp complete(worker, task) do
    Workers.release(worker)
    Workers.retired(worker, :normal)
    Workers.receipt(worker.tag, task.pid, :completed_declared_bound)
  end

  defp interrupt(:worker, task, observed) do
    Process.exit(observed.worker, :kill)
    Workers.retired(observed, :killed)
    Workers.receipt(observed.tag, task.pid, :worker_loss)
    assert {:ok, result} = Task.await(task)
    assert result.data["execution"] == "error"
    assert result.data["reason"] == "incomplete"
    assert result.data["admission"] == "inconclusive"
    assert result.data["findings"] == []
    assert result.data["counts"] == %{"states" => nil, "transitions" => nil}
  end

  defp interrupt(:caller, task, observed) do
    assert nil == Task.shutdown(task, :brutal_kill)
    Workers.retired(observed, :killed)
  end

  defp ordinary_proposal(c, program) do
    point = frame(c, program)
    prior = %{"original" => nil, "busy" => nil, "edge" => nil}

    assert {:ok, result} =
             Wotex.Routines.Kernel.advance(
               program,
               point["event"],
               point["snapshot"],
               point["time"],
               prior,
               c.profile,
               c.limits
             )

    assert [%{"input" => false}] = result["proposals"]
    assert [] == result["run"]["spent"]
  end

  defp search(bytes, initial, pattern, condition) do
    query = %{
      module: "ROUTINE-PROPOSAL-PREFIX",
      initial: initial,
      pattern: pattern,
      max_depth: 8,
      max_solutions: 16
    }

    query = if condition, do: Map.put(query, :condition, condition), else: query

    assert {:ok, receipt} =
             ExMaude.Verification.SearchRun.run(bytes, query,
               maude_path: System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH"),
               timeout: 2000,
               max_response_bytes: 65_536,
               deadline_ms: System.monotonic_time(:millisecond) + 2000
             )

    receipt
  end

  defp frame(c, program) do
    %{
      "event" => %{
        "kind" => "manual",
        "original" => "original:1",
        "program_digest" => program.data["ir_digest"]
      },
      "time" => %{
        "epoch" => "boot:1",
        "elapsed_ms" => 0,
        "clock_generation" => "clock:1",
        "utc_low_ms" => nil,
        "utc_high_ms" => nil
      },
      "snapshot" => %{
        "id" => "snapshot:1",
        "membership_generation" => "membership:1",
        "active_programs" => [program.data["ir_digest"]],
        "resource_revisions" => %{"urn:cell:output" => 1, "cell:1" => 1},
        "binding_bases" => %{
          "output" => %{
            "profile_digest" => c.basis["semantic_digest"],
            "source_id" => "source:1",
            "source_epoch" => "connection:1",
            "source_time_basis" => nil
          }
        },
        "facts" => %{"output" => nil}
      }
    }
  end

  defp check_proposal_paths(c, program, model, request, literal) do
    first = frame(c, program)
    manual = Map.put(first, "time", request["time_basis"])
    cancel = put_in(manual["event"]["kind"], "cancel")
    initial = ["fresh", 0]
    active = ["proposed", 1]
    stopped = ["cancelled", 1]
    start = %{"from" => initial, "event" => "manual", "to" => active}
    stop = %{"from" => active, "event" => "cancel", "to" => stopped}

    paths = [
      {[manual], [start]},
      {[manual, manual], [start, %{start | "from" => active}]},
      {[manual, cancel], [start, stop]},
      {[manual, cancel, manual], [start, stop, %{start | "from" => stopped, "to" => stopped}]},
      {[manual, cancel, cancel], [start, stop, %{stop | "from" => stopped}]}
    ]

    for {frames, edges} <- paths, property <- ~w(proposal_once fixed_absolute_proposal) do
      {trace, witness} = trace(program, request, "proposal", property, {frames, edges})

      assert {:ok, replay} =
               ProposalTrace.replay(model, request, trace, frames, c.profile, c.limits)

      assert {:ok, ^replay} = Witness.replay(program, witness, c.profile, c.limits)
      refute replay["reproduced"]
      assert [proposal] = Enum.flat_map(replay["transitions"], & &1["proposals"])
      assert proposal["thing_id"] === c.context["bindings"]["output"]["thing_id"]
      assert proposal["installed_basis"] === c.context["bindings"]["output"]["basis"]
      assert proposal["input"] === literal

      moved = Enum.map(frames, &update_in(&1["time"]["elapsed_ms"], fn n -> n + 1 end))
      changed = %{trace | "witness_digest" => hash(%{witness | "frames" => moved})}

      assert {:error, %Error{code: :proposal_trace_mismatch}} =
               ProposalTrace.replay(model, request, changed, moved, c.profile, c.limits)
    end
  end

  defp check_completion(c, model, request, result) do
    program = model.data["program"]
    scope = model.data["scope"]

    # Round-trip just the result. The request and program come from the present inputs.
    {:ok, bytes} = Wotex.JSON.encode(result.data)
    cached = JSON.decode!(bytes)

    verify = fn previous, selected ->
      Analysis.verify_completion(previous, program, scope, selected, c.profile, c.limits)
    end

    assert :ok = verify.(result, request)
    assert :ok = verify.(cached, request)
    assert :ok = AnalysisResult.current(cached, request["binding"], c.limits)

    for count <- ~w(states transitions) do
      undercounted = update_in(cached, ["counts", count], &(&1 - 1))
      assert :ok = AnalysisResult.current(undercounted, request["binding"], c.limits)
      assert {:error, %Error{code: :analysis_completion_mismatch}} = verify.(undercounted, request)
    end

    for key <- Map.keys(request["binding"]) do
      replaced = put_in(request, ["binding", key], digest("different subject"))
      assert {:error, %Error{code: :stale_analysis_binding}} = verify.(cached, replaced)
    end

    for {field, key, selection} <- [
          {"time_basis", "time_basis_digest", %{"clock_generation" => "replacement"}},
          {"runtime", "runtime_digest", %{"executable_digest" => digest("new binary")}},
          {"effective_limits", "budget_digest", %{"total_ms" => 4000}}
        ] do
      changed = update_in(request, [field], &Map.merge(&1, selection))
      rebound = put_in(changed, ["binding", key], hash(changed[field]))
      assert {:error, %Error{code: :stale_analysis_evidence}} = verify.(cached, rebound)
    end

    assert :ok = verify.(cached, request)
  end

  defp analysis_request(model, receipt) do
    program = model.data["program"]
    context = program["context"]

    assert receipt.executable_digest ==
             "sha256:" <> System.fetch_env!("WOTEX_ROUTINES_MAUDE_SHA256")

    runtime = %{
      "ex_maude_version" => "0.5.0",
      "ex_maude_digest" => System.fetch_env!("WOTEX_ROUTINES_MODEL_CLOSURE"),
      "executable_digest" => receipt.executable_digest,
      "executable_version" => receipt.executable_version,
      "parser_version" => "ex_maude.search-run.v3",
      "backend" => "port"
    }

    time = %{
      "epoch" => "boot:1",
      "elapsed_ms" => 0,
      "clock_generation" => "clock:1",
      "utc_low_ms" => nil,
      "utc_high_ms" => nil
    }

    {states, transitions, depth} =
      case model.data["scope"]["profile"] do
        "proposal-prefix@1" ->
          {3, 5, 2}

        "receipt-prefix@1" ->
          {12, 37, 5}

        "satisfaction-prefix@1" ->
          {14, 45, 5}

        "condition-prefix@1" ->
          {8, 44, 2}

        "parallel-pending@1" ->
          [a, b] = program["ir"]["steps"]["branches"]
          {25, if(a["input"] == b["input"], do: 217, else: 209), 6}

        "delay-prefix@1" ->
          {20, 68, 5}
      end

    limits = %{
      "total_ms" => 5000,
      "max_states" => states,
      "max_transitions" => transitions,
      "max_depth" => depth,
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

  defp hash(value) do
    {:ok, bytes} = Wotex.JSON.encode(value)
    digest(bytes)
  end

  defp digest(bytes), do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
