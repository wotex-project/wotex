Code.require_file("../../support/parallel_fixtures.exs", __DIR__)
Code.require_file("../../support/trace_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ParallelModelTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{
    Analysis,
    AnalysisExecution,
    AnalysisProfile,
    AnalysisRequest,
    Compiler,
    Error,
    Model,
    Profile,
    Witness
  }

  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.ParallelFixtures, as: P
  alias Wotex.Routines.Test.TraceFixtures, as: T

  setup_all do
    vector = P.vector()

    schema =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("schemas/wro-04-model.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    %{schema: schema, scope: vector["scope"], runner: vector["runner"]}
  end

  test "every literal rule and state follows the independent outcome table", ctx do
    assert :ok = ExJsonSchema.Validator.validate(ctx.schema, ctx.scope)

    digests =
      for sample <- ctx.runner["cases"] do
        c = example(ctx, sample)
        data = c.model.data
        assert {:ok, ^data} = Model.to_map(c.model, c.profile, c.limits)
        assert :ok = ExJsonSchema.Validator.validate(ctx.schema, data)
        assert {:ok, query} = AnalysisProfile.select(data)
        assert query.module == ctx.runner["module"]
        assert query.initial == ctx.runner["initial"]
        assert query.depth == ctx.runner["max_depth"]
        assert query.solutions == ctx.runner["max_solutions"]
        assert map_size(c.graph.paths) == ctx.runner["state_count"]
        assert query.states == MapSet.new(c.states)
        assert query.transitions == sample["labelled_edge_count"]
        assert length(c.graph.edges) == query.transitions
        assert Enum.max(Enum.map(Map.values(c.graph.paths), &length/1)) <= query.depth

        expected =
          for %{"event" => label, "from" => from, "to" => to} <- c.graph.edges do
            "rl [#{label}] : state(#{Enum.join(from, ",")}) => state(#{Enum.join(to, ",")}) ."
          end

        bytes = data["model_bytes"]
        assert bytes =~ "mod #{query.module} is"
        assert bytes =~ "eq requested = #{c.literal} ."
        refute bytes =~ "urn:workcell"
        refute bytes =~ "actuator"
        assert length(expected) == length(Enum.uniq(expected))
        rules = for [rule] <- Regex.scan(~r/rl \[.*?\] : .*? \./, bytes), do: rule
        assert Enum.sort(rules) == Enum.sort(expected)
        data["model_digest"]
      end

    assert length(Enum.uniq(digests)) == 4
  end

  test "only one installed target, two direct Boolean writes and room for both are supported",
       ctx do
    c = P.example([true, false], 1)
    pair = c.source["steps"]
    [left, right] = pair["branches"]

    for other <- [
          F.compile(F.fixture()),
          F.compile(c, %{
            "steps" => %{"id" => "ordered", "kind" => "sequence", "steps" => [left, right]}
          }),
          F.compile(c, %{"steps" => %{pair | "branches" => [left]}}),
          F.compile(c, %{"steps" => %{pair | "branches" => [left, right, F.effect("third")]}}),
          F.compile(c, %{"condition" => %{"op" => "literal", "value" => false}}),
          F.compile(F.fixture(sensor: true), %{"steps" => pair})
        ] do
      assert {:error, %Error{code: :unsupported_model_scope}} =
               Model.compile(other.program, ctx.scope, other.profile, other.limits)
    end

    {:ok, small} = Profile.new(%{c.profile.data | "pending_work" => 1})
    {:ok, limited} = Compiler.compile(c.source, c.context, small, c.limits)

    assert {:error, %Error{code: :unsupported_model_scope}} =
             Model.compile(limited, ctx.scope, small, c.limits)

    for changed <- [
          %{ctx.scope | "claims" => Enum.reverse(ctx.scope["claims"])},
          %{ctx.scope | "omissions" => tl(ctx.scope["omissions"])},
          %{ctx.scope | "environment" => "manual_receipts_complete_pending_arbitration"}
        ] do
      assert {:error, %Error{code: :unsupported_model_scope}} =
               Model.compile(c.program, changed, c.profile, c.limits)
    end
  end

  test "a repeated held receipt is charged once and an abandoned pair never restarts", ctx do
    events =
      ~w(manual prefer-right hold-right prefer-right hold-right prefer-left hold-left cancel resume)

    for sample <- ctx.runner["cases"], grammar <- [1, 2] do
      c = example(ctx, sample, grammar)
      edges = P.path(c.graph, events)
      frames = Enum.map(events, &P.frame(c, &1))

      for property <- ctx.scope["claims"] do
        witness = T.sample(c, "wotex.routines.parallel.trace@1", edges, frames, property).witness
        assert {:ok, replay} = Witness.replay(c.program, witness, c.profile, c.limits)
        refute replay["reproduced"]
        transitions = replay["transitions"]
        assert Enum.map(transitions, &length(&1["proposals"])) == [2, 0, 0, 0, 0, 0, 0, 0, 0]
        assert Enum.map(transitions, &length(&1["run"]["spent"])) == [0, 0, 1, 1, 1, 1, 2, 2, 2]
        assert List.last(transitions)["run"]["status"] == "cancelled"
      end
    end
  end

  test "an exact state set and the ordered pair share the search budget", ctx do
    for sample <- ctx.runner["cases"], grammar <- [1, 2] do
      c = example(ctx, sample, grammar)
      assert {:ok, result} = execute(c, c.states, [c.literal])
      assert result.data["execution"] == "completed_bounded"
      assert result.data["admission"] == "inconclusive"
      assert result.data["findings"] == []

      assert result.data["counts"] == %{
               "states" => 25,
               "transitions" => sample["labelled_edge_count"]
             }

      assert :ok = completion(c, result)
      assert :ok = completion(c, JSON.decode!(JSON.encode!(result.data)))
      assert :ok = completion(%{c | program: c.program.data}, result)

      changed = update_in(result.data, ["counts", "transitions"], &(&1 - 1))
      assert {:error, %Error{code: :analysis_completion_mismatch}} = completion(c, changed)
    end
  end

  test "a missing or repeated state or a reversed or missing pair cannot prove completion", ctx do
    c = example(ctx, Enum.at(ctx.runner["cases"], 1))
    [first, second | rest] = c.states

    for {states, inputs} <- [
          {[first | rest], [c.literal]},
          {[second, second | rest], [c.literal]},
          {[first | c.states], [c.literal]},
          {c.states, []},
          {c.states, [c.literal, c.literal]},
          {c.states, ["pair(true, false)"]},
          {c.states, ["pair(false, false)"]},
          {c.states, ["false"]}
        ] do
      assert {:ok, result} = execute(c, states, inputs)
      assert result.data["execution"] == "error"
      assert result.data["reason"] == "correspondence_failed"
      assert result.data["admission"] == "inconclusive"
      assert result.data["counts"] == %{"states" => nil, "transitions" => nil}
    end
  end

  test "state, transition, byte and depth cutoffs apply before a search", ctx do
    for sample <- ctx.runner["cases"] do
      c = example(ctx, sample)

      for key <- ~w(max_states max_transitions max_depth max_model_bytes) do
        small = update_in(c.request, ["effective_limits", key], &(&1 - 1))
        request = put_in(small, ["binding", "budget_digest"], T.hash(small["effective_limits"]))
        assert {:ok, prepared} = AnalysisRequest.prepare(c.model, request, c.profile, c.limits)
        forbidden = fn _, _, _ -> flunk("search started below #{key}") end
        deadline = System.monotonic_time(:millisecond) + 1000
        assert {:ok, result} = AnalysisExecution.run(prepared, "/unused", deadline, forbidden)
        assert result.data["execution"] == "truncated"
        assert result.data["admission"] == "inconclusive"

        assert {:error, %Error{code: :analysis_completion_bound}} =
                 completion(%{c | request: request}, result)
      end
    end
  end

  test "a retained completion cannot move to another binding, policy or input order", ctx do
    c = example(ctx, Enum.at(ctx.runner["cases"], 1))
    assert {:ok, result} = execute(c, c.states, [c.literal])
    mapped = put_in(c.context["bindings"]["actuator"]["thing_id"], "urn:workcell:replacement")
    mapped = F.compile(mapped, %{})
    changed = P.example([true, false], 1)
    policy = %{c.scope | "policy_digest" => T.digest("different policy")}

    for candidate <- [
          %{c | program: mapped.program},
          %{c | program: changed.program},
          %{c | scope: policy}
        ] do
      assert {:error, %Error{code: :stale_analysis_binding}} = completion(candidate, result)
    end
  end

  defp completion(c, result),
    do: Analysis.verify_completion(result, c.program, c.scope, c.request, c.profile, c.limits)

  defp example(ctx, sample, grammar \\ 1) do
    inputs = sample["inputs"]
    c = P.example(inputs, grammar)
    graph = P.graph(ctx.runner, sample)
    {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
    initial = T.request(model, c.time, {25, sample["labelled_edge_count"], 65_536})

    limits = %{
      initial["effective_limits"]
      | "max_depth" => 6,
        "max_model_bytes" => byte_size(model.data["model_bytes"])
    }

    request = put_in(initial["binding"]["budget_digest"], T.hash(limits))

    Map.merge(c, %{
      scope: ctx.scope,
      model: model,
      request: %{request | "effective_limits" => limits},
      graph: graph,
      states: Enum.map(Map.keys(graph.paths), &("state(" <> Enum.join(&1, ",") <> ")")),
      literal: "pair(#{Enum.join(inputs, ", ")})"
    })
  end

  defp execute(c, states, inputs) do
    {:ok, prepared} = AnalysisRequest.prepare(c.model, c.request, c.profile, c.limits)
    deadline = System.monotonic_time(:millisecond) + 1000

    search = fn bytes, query, options ->
      assert bytes == c.model.data["model_bytes"]
      assert options[:deadline_ms] == deadline
      assert query.module == "ROUTINE-PARALLEL-PENDING"
      assert query.max_solutions == 26 and query.max_depth == 6

      values =
        case {query.initial, query.pattern} do
          {"state(fresh, 0, 0, none)", "S:State"} -> states
          {"requested", "I:Inputs"} -> inputs
          _ -> flunk("unexpected search")
        end

      {:ok,
       %{
         model_digest: c.model.data["model_digest"],
         executable_digest: c.request["runtime"]["executable_digest"],
         executable_version: "3.5.1",
         parser_version: "ex_maude.search-run.v3",
         backend: :port,
         termination: :completed_declared_bound,
         solutions: Enum.map(values, &%{substitution: %{query.pattern => &1}}),
         error: nil
       }}
    end

    AnalysisExecution.run(prepared, "/unused", deadline, search)
  end
end
