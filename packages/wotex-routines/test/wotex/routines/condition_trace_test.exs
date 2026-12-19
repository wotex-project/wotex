Code.require_file("../../support/condition_fixtures.exs", __DIR__)
Code.require_file("../../support/trace_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ConditionTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{ConditionTrace, Error, Model, ProposalTrace, Witness}
  alias Wotex.Routines.Test.ConditionFixtures, as: C
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.TraceFixtures, as: T

  @format "wotex.routines.condition.trace@1"

  setup_all do
    vector = C.vector()
    graph = vector["runner"]

    schema =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("schemas/wro-04-condition-trace.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    %{schema: schema, scope: vector["scope"], paths: T.paths(graph), graph: graph["edges"]}
  end

  @tag timeout: 240_000
  test "all labelled edges preserve the complete concrete replay for each claim", ctx do
    assert length(ctx.graph) == 44
    assert ctx.scope["claims"] == ~w(proposal_once condition_required stopped_continuation)

    for literal <- [true, false], grammar <- [1, 2], op <- ~w(eq gt lt) do
      c = example(ctx, literal, grammar, op)

      for edge <- ctx.graph, property <- ctx.scope["claims"] do
        steps = List.insert_at(Map.fetch!(ctx.paths, edge["from"]), -1, edge)
        run = T.sample(c, @format, steps, C.frames(c, steps), property)
        assert :ok = ExJsonSchema.Validator.validate(ctx.schema, run.trace)
        assert {:ok, expected} = Witness.replay(c.program, run.witness, c.profile, c.limits)
        assert {:ok, ^expected} = replay(run)
        refute expected["reproduced"]
        assert is_nil(expected["violation_step"])
        assert expected["trace_digest"] == T.hash(run.witness)
        assert length(expected["transitions"]) == length(steps)
        proposals = Enum.flat_map(expected["transitions"], & &1["proposals"])

        assert Enum.map(proposals, & &1["input"]) ===
                 List.duplicate(literal, Enum.at(edge["to"], 1))
      end
    end
  end

  test "unknown and false cannot substitute for each other before or after a proposal", ctx do
    c = example(ctx, true, 1)
    events = ~w(manual-unknown resume-unmet resume-met manual-unmet resume-unknown resume-met)
    run = path(c, events)
    assert {:ok, result} = replay(run)

    assert Enum.map(result["transitions"], & &1["outcome"]) ==
             ~w(blocked blocked running blocked blocked running)

    assert Enum.map(result["transitions"], &length(&1["proposals"])) == [0, 0, 1, 0, 0, 0]

    for {label, index} <- Enum.with_index(events) do
      [kind, truth] = String.split(label, "-")

      for other <- ~w(met unmet unknown), other != truth do
        changed = C.frame(c, kind <> "-" <> other, index + 1)
        frames = List.replace_at(run.frames, index, changed)
        assert {:error, %Error{code: :condition_trace_mismatch}} = replay(T.rehash(run, frames))
      end
    end
  end

  test "qualification uses the original binding and exclusive expiry in each frame", ctx do
    for grammar <- [1, 2] do
      c = example(ctx, false, grammar)
      run = path(c, ~w(manual-met resume-unknown resume-met))
      valid = C.frame(c, "resume-met", 2)
      fact = valid["snapshot"]["facts"]["sensor"]

      for stale <- [
            %{fact | "receipt_ms" => 19, "expires_ms" => 20},
            %{fact | "source_epoch" => "replacement"},
            %{fact | "continuity" => "lost"},
            %{fact | "replay" => "retained"},
            %{fact | "quality" => "stale"},
            %{fact | "receipt_ms" => 21}
          ] do
        frame = put_in(valid, ["snapshot", "facts", "sensor"], stale)
        frames = List.replace_at(run.frames, 1, frame)
        assert {:ok, result} = replay(T.rehash(run, frames))
        assert Enum.map(result["transitions"], &length(&1["proposals"])) == [1, 0, 0]

        met = path(c, ~w(manual-met resume-met resume-met))
        assert {:error, %Error{code: :condition_trace_mismatch}} = replay(T.rehash(met, frames))
      end

      malformed = put_in(valid, ["snapshot", "facts", "sensor", "quality"], "other")
      changed = T.rehash(run, List.replace_at(run.frames, 1, malformed))
      assert {:error, %Error{code: :unsupported_value}} = replay(changed)
    end
  end

  test "the witness digest cannot replace time, original, membership, mapping or snapshot identity",
       ctx do
    run = path(example(ctx, true, 2), ~w(manual-met resume-unmet manual-met))
    [first, second, third] = run.frames

    for changed <- [
          put_in(second, ["time", "elapsed_ms"], 21),
          put_in(second, ["event", "original"], "other"),
          put_in(second, ["event", "kind"], "manual"),
          put_in(second, ["snapshot", "membership_generation"], "other"),
          put_in(second, ["snapshot", "id"], first["snapshot"]["id"]),
          put_in(second, ["snapshot", "binding_bases", "sensor", "source_epoch"], "changed"),
          put_in(second, ["snapshot", "resource_revisions", "resource:1"], 2),
          put_in(second, ["snapshot", "facts", "actuator"], first["snapshot"]["facts"]["sensor"])
        ] do
      assert {:error, %Error{code: :condition_trace_mismatch}} =
               replay(T.rehash(run, [first, changed, third]))
    end

    same = %{third | "snapshot" => first["snapshot"]}
    assert {:ok, _} = replay(T.rehash(run, [first, second, same]))
    conflict = put_in(same, ["snapshot", "facts", "sensor", "value"], 2002)

    assert {:error, %Error{code: :condition_trace_mismatch}} =
             replay(T.rehash(run, [first, second, conflict]))

    later = put_in(third, ["time", "elapsed_ms"], 21)

    assert {:error, %Error{code: :condition_trace_mismatch}} =
             replay(T.rehash(run, [first, second, later]))

    advanced = Enum.map(run.frames, &put_in(&1["time"]["elapsed_ms"], 21))
    assert {:error, %Error{code: :condition_trace_mismatch}} = replay(T.rehash(run, advanced))
  end

  test "a disconnected edge, wrong proposal count or revival after cancellation refuses", ctx do
    run = path(example(ctx, false, 1), ~w(manual-met cancel resume))
    [first, cancel, stopped] = run.trace["edges"]

    for edges <- [
          [first, cancel, first],
          [first, %{cancel | "from" => ["blocked", 1, "unknown"]}, stopped],
          [first, cancel, %{stopped | "to" => ["proposed", 1, "met"]}],
          [first, cancel, %{stopped | "to" => ["cancelled", 1.0, "none"]}],
          [%{first | "to" => ["proposed", 0, "met"]}, cancel, stopped],
          [first, %{cancel | "event" => "manual"}, stopped],
          [first, cancel, %{stopped | "event" => "resume-met"}],
          [first, cancel, %{stopped | "event" => "handoff"}]
        ] do
      assert {:error, %Error{code: :condition_trace_mismatch}} =
               replay(put_in(run.trace["edges"], edges))
    end

    # A legitimate edge from another starting point must still refuse,
    # even with the event and fully rehashed Witness to match.
    other = path(example(ctx, false, 1), ~w(manual-unmet resume-met))
    changed = put_in(run.trace["edges"], [first, cancel, List.last(other.trace["edges"])])
    frames = List.replace_at(run.frames, 2, C.frame(run, "resume-met", 3))
    assert {:error, %Error{code: :condition_trace_mismatch}} = replay(T.rehash(changed, frames))

    broken = put_in(run.trace["edges"], [Map.put(first, "extra", nil), cancel, stopped])
    assert {:error, %Error{code: :unknown_field}} = replay(broken)
    refute ExJsonSchema.Validator.valid?(ctx.schema, broken.trace)
    assert {:error, %Error{code: :invalid_condition_trace}} = replay(%{run | frames: []})

    assert {:error, %Error{code: :invalid_condition_trace}} =
             replay(%{run | frames: tl(run.frames)})

    missing = put_in(run.frames, [Access.at(1), "snapshot"], nil)
    assert {:error, %Error{code: :invalid_condition_trace}} = replay(T.rehash(run, missing))
    removed = Enum.map(run.frames, &put_in(&1["snapshot"]["active_programs"], []))
    assert {:error, %Error{code: :unsupported_model_scope}} = replay(T.rehash(run, removed))
  end

  test "all eleven bindings, the Witness and the exact profile are mandatory", ctx do
    run = path(example(ctx, true, 2), ~w(manual-unknown resume-met))
    assert map_size(run.trace["binding"]) == 11

    for key <- Map.keys(run.trace["binding"]) do
      assert {:error, %Error{code: :stale_analysis_binding}} =
               replay(put_in(run.trace["binding"][key], T.digest("changed")))
    end

    changed = example(ctx, true, 2, "lt")
    assert run.model.data["model_bytes"] == changed.model.data["model_bytes"]

    assert {:error, %Error{code: :stale_analysis_binding}} =
             replay(%{run | model: changed.model, request: changed.request})

    assert {:error, %Error{code: :stale_witness}} =
             replay(put_in(run.trace["witness_digest"], T.digest("other")))

    assert {:error, %Error{code: :unsupported_value}} =
             replay(put_in(run.trace["property"], "completion_evidence"))

    assert {:error, %Error{code: :unsupported_model_scope}} =
             ProposalTrace.replay(
               run.model,
               run.request,
               run.trace,
               run.frames,
               run.profile,
               run.limits
             )

    c = F.compile(F.fixture(), %{"steps" => F.effect("apply", true)})

    scope =
      :wotex_routines
      |> :code.priv_dir()
      |> List.to_string()
      |> Path.join("vectors/wro-04-proposal-prefix.json")
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("scope")

    {:ok, model} = Model.compile(c.program, scope, c.profile, c.limits)
    request = T.request(model, c.time, {3, 5, 65_536})

    assert {:error, %Error{code: :unsupported_model_scope}} =
             replay(%{run | model: model, request: request})
  end

  test "distinct states, repeated edges, model bytes and replay bytes charge exact bounds", ctx do
    events = ~w(manual-unmet resume-unknown manual-met resume-unmet manual-unknown
                resume-met cancel manual resume)
    run = path(example(ctx, true, 1), events)
    assert {:ok, result} = replay(run)
    {:ok, bytes} = Wotex.JSON.encode(result)

    bounds = %{
      "max_states" => 7,
      "max_depth" => 9,
      "max_transitions" => 9,
      "max_model_bytes" => byte_size(run.model.data["model_bytes"]),
      "max_output_bytes" => byte_size(bytes)
    }

    exact = T.rebind(run, bounds)
    assert {:ok, ^result} = replay(exact)

    for {key, value} <- bounds do
      assert {:error, %Error{code: :analysis_bound}} = replay(T.rebind(exact, %{key => value - 1}))
    end
  end

  @tag timeout: 120_000
  test "a stopped run keeps its original count through the last replay", ctx do
    c = example(ctx, false, 2)

    limits = %{
      "max_states" => 4,
      "max_depth" => 256,
      "max_transitions" => 257,
      "max_output_bytes" => c.limits.data["max_bytes"]
    }

    events = ~w(manual-unknown resume-met cancel) ++ List.duplicate("manual", 253)
    assert {:ok, replay} = replay(T.rebind(path(c, events), limits))
    assert length(replay["transitions"]) == 256
    assert [_] = Enum.flat_map(replay["transitions"], & &1["proposals"])

    assert {:error, %Error{code: :analysis_bound}} =
             replay(T.rebind(path(c, List.insert_at(events, -1, "manual")), limits))
  end

  defp example(ctx, literal, grammar, op \\ "gt") do
    c = C.example(literal, grammar, op)
    {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
    request = T.request(model, c.time, {8, 44, 524_288})
    Map.merge(c, %{model: model, request: request, graph: ctx.graph})
  end

  defp path(c, events) do
    {edges, _} =
      Enum.map_reduce(events, ["fresh", 0, "none"], fn name, current ->
        edge = Enum.find(c.graph, &(&1["from"] == current and &1["event"] == name))
        {edge, Map.fetch!(edge, "to")}
      end)

    T.sample(c, @format, edges, C.frames(c, edges), "condition_required")
  end

  defp replay(c),
    do: ConditionTrace.replay(c.model, c.request, c.trace, c.frames, c.profile, c.limits)
end
