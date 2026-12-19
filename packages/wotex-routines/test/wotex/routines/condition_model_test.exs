Code.require_file("../../support/condition_fixtures.exs", __DIR__)
Code.require_file("../../support/trace_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ConditionModelTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{
    AnalysisProfile,
    Compiler,
    Error,
    Evaluation,
    Model,
    Witness,
    WitnessProperties
  }

  alias Wotex.Routines.Test.ConditionFixtures, as: C
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.TraceFixtures, as: T

  setup_all do
    vector = C.vector()
    graph = vector["runner"]
    root = List.to_string(:code.priv_dir(:wotex_routines))

    %{
      scope: vector["scope"],
      graph: graph,
      paths: T.paths(graph),
      model_schema: schema(root, "model"),
      witness_schema: schema(root, "witness")
    }
  end

  test "every rule, observation and search bound matches the independent graph", ctx do
    runner = ctx.graph
    assert length(runner["states"]) == 8
    assert length(runner["edges"]) == 44
    assert Enum.sort(Map.keys(ctx.paths)) == Enum.sort(runner["states"])
    assert Enum.max(Enum.map(Map.values(ctx.paths), &length/1)) == 2

    expected =
      for edge <- runner["edges"] do
        "rl [#{edge["event"]}] : #{state(edge["from"])} => #{state(edge["to"])} ."
      end

    assert Enum.uniq(expected) == expected

    for literal <- [true, false], op <- ~w(eq gt lt) do
      c = C.example(literal, 1, op)
      assert {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
      assert {:ok, data} = Model.to_map(model, c.profile, c.limits)
      assert :ok = ExJsonSchema.Validator.validate(ctx.model_schema, ctx.scope)
      assert :ok = ExJsonSchema.Validator.validate(ctx.model_schema, data)
      assert {:ok, query} = AnalysisProfile.select(data)
      assert query.module == runner["module"]
      assert query.initial == runner["initial"]
      assert query.depth == runner["max_depth"]
      assert query.solutions == runner["max_solutions"]
      assert MapSet.size(query.states) == runner["state_count"]
      assert query.states == MapSet.new(runner["states"], &state/1)
      assert query.transitions == runner["labelled_edge_count"]

      bytes = data["model_bytes"]
      assert bytes =~ "mod #{query.module} is"
      assert bytes =~ "eq requested = #{literal} ."
      rules = for [rule] <- Regex.scan(~r/rl \[.*?\] : .*? \./, bytes), do: rule
      assert Enum.sort(rules) == Enum.sort(expected)
    end
  end

  @tag timeout: 120_000
  test "each labelled edge agrees with current public evaluation and retained kernel state", ctx do
    for literal <- [false, true], grammar <- [1, 2], op <- ~w(eq gt lt) do
      c = C.example(literal, grammar, op)

      for edge <- ctx.graph["edges"] do
        steps = List.insert_at(Map.fetch!(ctx.paths, edge["from"]), -1, edge)

        steps
        |> Enum.zip(C.frames(c, steps))
        |> Enum.reduce({nil, 0}, &check_edge(c, &1, &2))
      end
    end
  end

  test "an unknown observation keeps earlier proposals and never creates one" do
    for grammar <- [1, 2] do
      c = C.example(true, grammar)
      current = C.frame(c, "manual-met", 1)
      assert {:ok, first} = F.advance(input(c, current))
      assert [_] = first["proposals"]
      fresh = C.frame(c, "resume-met", 2)
      fact = fresh["snapshot"]["facts"]["sensor"]

      for bad <- unknowns(fact) do
        frame = put_in(fresh, ["snapshot", "facts", "sensor"], bad)
        assert {:ok, "unknown"} = evaluate(c, frame)
        assert WitnessProperties.condition_violated?(first, c.program.data, frame, c.limits)
        assert {:ok, blocked} = F.advance(input(c, frame), first["run"])
        assert blocked["outcome"] == "blocked"
        assert blocked["run"]["steps"] == first["run"]["steps"]
        assert blocked["proposals"] == []
        assert {:ok, recovered} = F.advance(input(c, C.frame(c, "resume-met", 3)), blocked["run"])
        assert recovered["outcome"] == "running"
        assert recovered["proposals"] == []

        start = put_in(frame, ["event", "kind"], "manual")
        assert {:ok, waiting} = F.advance(input(c, start))
        assert waiting["outcome"] == "blocked"
        assert waiting["proposals"] == []
      end

      malformed = put_in(fresh, ["snapshot", "facts", "sensor", "quality"], "unrecognized")

      assert {:error, %Error{code: :unsupported_value}} =
               F.advance(input(c, malformed), first["run"])
    end
  end

  test "Witness checks the observation at the emission and keeps every transition", ctx do
    for grammar <- [1, 2], literal <- [false, true] do
      c = C.example(literal, grammar)
      assert {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
      request = T.request(model, c.time, {8, 44, 65_536})
      c = Map.merge(c, %{model: model, request: request})

      frames =
        ~w(manual-unknown resume-unmet resume-met manual-unknown resume-unmet resume-met cancel manual)
        |> Enum.with_index(1)
        |> Enum.map(fn {name, index} -> C.frame(c, name, index) end)

      sample = T.sample(c, "wotex.routines.condition.trace@1", [], frames, "condition_required")
      assert :ok = ExJsonSchema.Validator.validate(ctx.witness_schema, sample.witness)
      assert {:ok, result} = Witness.replay(c.program, sample.witness, c.profile, c.limits)
      assert :ok = ExJsonSchema.Validator.validate(ctx.witness_schema, result)
      refute result["reproduced"]
      assert is_nil(result["violation_step"])
      assert Enum.map(result["transitions"], &length(&1["proposals"])) == [0, 0, 1, 0, 0, 0, 0, 0]
      issued = Enum.at(result["transitions"], 2)

      refute WitnessProperties.condition_violated?(
               issued,
               c.program.data,
               Enum.at(frames, 2),
               c.limits
             )

      assert WitnessProperties.condition_violated?(
               issued,
               c.program.data,
               Enum.at(frames, 1),
               c.limits
             )

      other = F.compile(F.fixture())

      changed =
        Map.merge(sample.witness, %{
          "program_digest" => other.program.data["ir_digest"],
          "source_digest" => other.program.data["source_digest"]
        })

      assert {:error, %Error{code: :unsupported_model_scope}} =
               Witness.replay(other.program, changed, other.profile, other.limits)
    end
  end

  test "only the declared single comparison and output can select this model", ctx do
    c = C.example(true, 1)
    condition = c.source["condition"]
    compound = %{"op" => "not", "arg" => condition}
    all = %{"op" => "all", "args" => [condition, condition]}
    incompatible = put_in(c.source, ["steps", "completion"], "local_queue")

    assert {:error, %Error{code: :incompatible_effect}} =
             Compiler.compile(incompatible, c.context, c.profile, c.limits)

    for other <- [
          F.compile(F.fixture()),
          F.compile(c, %{"condition" => compound}),
          F.compile(c, %{"condition" => all}),
          F.compile(c, %{"steps" => F.delayed_effect()}),
          C.example(true, 1, "lt", -27_315),
          C.example(false, 2, "gt", 100_000)
        ] do
      assert {:error, %Error{code: :unsupported_model_scope}} =
               Model.compile(other.program, ctx.scope, other.profile, other.limits)
    end

    for other <- ~w(proposal receipt satisfaction delay) do
      root = List.to_string(:code.priv_dir(:wotex_routines))
      vector = JSON.decode!(File.read!(Path.join(root, "vectors/wro-04-#{other}-prefix.json")))

      assert {:error, %Error{code: :unsupported_model_scope}} =
               Model.compile(c.program, vector["scope"], c.profile, c.limits)

      scope = %{ctx.scope | "profile" => other <> "-prefix@1"}

      assert {:error, %Error{code: :unsupported_model_scope}} =
               Model.compile(c.program, scope, c.profile, c.limits)
    end

    assert {:error, %Error{code: :unsupported_model_scope}} =
             Model.compile(c.program, %{ctx.scope | "omissions" => []}, c.profile, c.limits)
  end

  test "changed threshold, operator and projection bytes invalidate retained evidence", ctx do
    c = C.example(true, 1)
    assert {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)

    for other <- [C.example(true, 1, "gt", 2001), C.example(true, 1, "eq"), C.example(false, 1)] do
      assert {:error, %Error{code: :stale_model_binding}} =
               Model.current(model, other.program, ctx.scope, c.profile, c.limits)
    end

    bytes = String.replace(model.data["model_bytes"], "blocked,0,unknown", "blocked,0,unmet")
    forged = %{model.data | "model_bytes" => bytes, "model_digest" => T.digest(bytes)}

    assert {:error, %Error{code: :stale_or_forged_model}} =
             Model.to_map(forged, c.profile, c.limits)
  end

  defp check_edge(c, {edge, frame}, {run, before}) do
    assert {:ok, t} = F.advance(input(c, frame), run)
    [phase, count, truth] = edge["to"]
    expected = if count > before, do: [c.source["steps"]["input"]], else: []
    assert Enum.map(t["proposals"], & &1["input"]) === expected
    assert t["run"]["spent"] == []
    assert t["outcome"] == t["run"]["status"]
    [step] = t["run"]["steps"]
    assert Enum.all?(step["receipts"], fn {_, receipt} -> is_nil(receipt) end)
    assert step["started_ms"] == if(count == 1, do: c.time["elapsed_ms"])
    assert status(phase, count) == {t["outcome"], t["run"]["reason"], step["status"]}

    if truth != "none" do
      assert {:ok, value} = evaluate(c, frame)
      assert truth == Map.fetch!(%{true => "met", false => "unmet", "unknown" => "unknown"}, value)
    end

    {t["run"], count}
  end

  defp status("blocked", 0), do: {"blocked", "condition_blocked", "unsent"}
  defp status("blocked", 1), do: {"blocked", "condition_blocked", "proposed"}
  defp status("proposed", 1), do: {"running", nil, "proposed"}
  defp status("cancelled", _), do: {"cancelled", "cancelled", "cancelled"}

  defp unknowns(fact) do
    [
      nil,
      %{fact | "receipt_ms" => 19, "expires_ms" => 20},
      %{fact | "continuity" => "lost"},
      %{fact | "source_epoch" => "other"},
      %{fact | "replay" => "retained"},
      %{fact | "receipt_ms" => 21},
      %{fact | "source_id" => "other"},
      %{fact | "quality" => "stale"}
    ]
  end

  defp evaluate(c, frame),
    do: Evaluation.evaluate(c.program, frame["snapshot"], frame["time"], c.profile, c.limits)

  defp input(c, frame), do: %{c | event: frame["event"], snapshot: frame["snapshot"]}
  defp state(values), do: "state(" <> Enum.join(values, ",") <> ")"

  defp schema(root, name) do
    root
    |> Path.join("schemas/wro-04-#{name}.schema.json")
    |> File.read!()
    |> JSON.decode!()
    |> ExJsonSchema.Schema.resolve()
  end
end
