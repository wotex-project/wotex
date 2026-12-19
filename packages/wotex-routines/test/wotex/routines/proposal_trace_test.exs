defmodule Wotex.Routines.ProposalTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Model, ProposalTrace, ReceiptTrace, Witness, WitnessProperties}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.TraceFixtures, as: T

  Code.require_file("../../support/continuation_fixtures.exs", __DIR__)
  Code.require_file("../../support/trace_fixtures.exs", __DIR__)

  @prefixes [
    ~w(manual),
    ~w(manual manual),
    ~w(manual cancel),
    ~w(manual cancel manual),
    ~w(manual cancel cancel)
  ]

  setup_all do
    vector = read("vectors/wro-04-proposal-prefix.json")

    %{
      scope: vector["scope"],
      graph: vector["runner"]["edges"],
      schema: ExJsonSchema.Schema.resolve(read("schemas/wro-04-proposal-trace.schema.json")),
      witness: ExJsonSchema.Schema.resolve(read("schemas/wro-04-witness.schema.json"))
    }
  end

  test "all five labelled edges agree with the model text and the two concrete claims", ctx do
    assert length(ctx.graph) == 5
    assert ctx.scope["claims"] == ~w(proposal_once fixed_absolute_proposal)

    for literal <- [false, true], grammar <- [1, 2] do
      c = example(ctx, literal, grammar)
      assert parse_edges(c.model.data["model_bytes"]) == ctx.graph

      for events <- @prefixes, property <- ctx.scope["claims"] do
        run = path(c, events, property)
        assert :ok = ExJsonSchema.Validator.validate(ctx.schema, run.trace)
        assert :ok = ExJsonSchema.Validator.validate(ctx.witness, run.witness)
        assert {:ok, expected} = Witness.replay(c.program, run.witness, c.profile, c.limits)
        assert {:ok, ^expected} = replay(run)
        assert :ok = ExJsonSchema.Validator.validate(ctx.witness, expected)
        assert expected["trace_digest"] == T.hash(run.witness)
        refute expected["reproduced"]
        assert is_nil(expected["violation_step"])
        assert length(expected["transitions"]) == length(events)
        assert [proposal] = Enum.flat_map(expected["transitions"], & &1["proposals"])
        assert proposal["input"] === literal
        assert proposal["thing_id"] === c.context["bindings"]["actuator"]["thing_id"]
        assert proposal["installed_basis"] === c.context["bindings"]["actuator"]["basis"]
        assert proposal["operation"] == "writeproperty"
        assert proposal["completion"] == "reported_match"
        assert Enum.all?(expected["transitions"], &(&1["run"]["spent"] == []))
      end
    end
  end

  test "the fixed proposal property independently checks the entire descriptor", ctx do
    c = example(ctx, true, 1)
    assert {:ok, transition} = F.advance(c)
    [proposal] = transition["proposals"]

    check = fn proposals ->
      changed = Map.put(transition, "proposals", proposals)

      WitnessProperties.violated?(
        "fixed_absolute_proposal",
        nil,
        changed,
        c.program.data,
        MapSet.new()
      )
    end

    refute check.([])
    refute check.([proposal])
    assert check.([proposal, proposal])
    assert check.([Map.put(proposal, "other", true)])
    assert map_size(proposal) == 13

    for key <- Map.keys(proposal) do
      assert check.([Map.delete(proposal, key)])
      assert check.([Map.put(proposal, key, if(key == "input", do: false, else: "changed"))])
    end

    run = path(c, ~w(manual))
    other = F.compile(F.fixture(), %{"steps" => F.delayed_effect()})

    assert {:error, %Error{code: :unsupported_model_scope, path: "/property"}} =
             Witness.replay(other.program, run.witness, c.profile, c.limits)
  end

  test "disconnected edges, missing emissions and renewed proposals after cancellation fail", ctx do
    run = path(example(ctx, false, 1), ~w(manual cancel manual))
    [first, cancel, stopped] = run.trace["edges"]

    for edges <- [
          [first, cancel, first],
          [first, cancel, %{stopped | "to" => ["proposed", 1]}],
          [first, cancel, %{stopped | "to" => ["cancelled", 2]}],
          [%{first | "to" => ["proposed", 0]}, cancel, stopped],
          [first, %{cancel | "event" => "manual"}, stopped],
          [first, cancel, %{stopped | "to" => ["cancelled", 1.0]}],
          [first, cancel, %{stopped | "event" => "handoff"}]
        ] do
      assert {:error, %Error{code: :proposal_trace_mismatch}} =
               replay(put_in(run.trace["edges"], edges))
    end

    broken = put_in(run.trace["edges"], [Map.put(first, "extra", nil), cancel, stopped])
    assert {:error, %Error{code: :unknown_field}} = replay(broken)
    refute ExJsonSchema.Validator.valid?(ctx.schema, broken.trace)
    assert {:error, %Error{code: :invalid_proposal_trace}} = replay(%{run | frames: []})
    assert {:error, %Error{code: :invalid_proposal_trace}} = replay(put_in(run.trace["edges"], []))
  end

  test "recomputing the witness cannot change the event, snapshot, original or time", ctx do
    run = path(example(ctx, true, 2), ~w(manual manual cancel))

    for changed <- [
          put_in(run.frames, [Access.at(1), "time", "elapsed_ms"], 1),
          put_in(run.frames, [Access.at(2), "snapshot", "id"], "later"),
          put_in(run.frames, [Access.at(2), "event", "original"], "other"),
          put_in(run.frames, [Access.at(2), "event", "kind"], "manual"),
          put_in(run.frames, [Access.at(1), "event", "program_digest"], T.digest("other"))
        ] do
      assert {:error, %Error{code: :proposal_trace_mismatch}} = replay(T.rehash(run, changed))
    end

    missing = put_in(run.frames, [Access.at(0), "event"], nil)
    assert {:error, %Error{code: :invalid_proposal_trace}} = replay(T.rehash(run, missing))

    moved = Enum.map(run.frames, &put_in(&1["time"]["utc_generation"], "later"))
    assert {:error, %Error{code: :proposal_trace_mismatch}} = replay(T.rehash(run, moved))
    empty = Enum.map(run.frames, &put_in(&1["snapshot"]["active_programs"], []))
    assert {:error, %Error{code: :unsupported_model_scope}} = replay(T.rehash(run, empty))
  end

  test "every subject, the full witness digest and the selected profile are required", ctx do
    run = path(example(ctx, true, 2), ~w(manual cancel))

    for key <- Map.keys(run.trace["binding"]) do
      assert {:error, %Error{code: :stale_analysis_binding}} =
               replay(put_in(run.trace["binding"][key], T.digest("changed")))
    end

    assert {:error, %Error{code: :stale_witness}} =
             replay(put_in(run.trace["witness_digest"], T.digest("other")))

    assert {:error, %Error{code: :unsupported_value}} =
             replay(put_in(run.trace["property"], "completion_evidence"))

    assert {:error, %Error{code: :unsupported_model_scope}} =
             ReceiptTrace.replay(
               run.model,
               run.request,
               run.trace,
               run.frames,
               run.profile,
               run.limits
             )

    scope = read("vectors/wro-04-receipt-prefix.json")["scope"]
    {:ok, model} = Model.compile(run.program, scope, run.profile, run.limits)
    request = T.request(model, run.time, {12, 37, 65_536})

    assert {:error, %Error{code: :unsupported_model_scope}} =
             replay(%{run | model: model, request: request})
  end

  test "depth and transitions charge replays while the state count charges distinct states", ctx do
    run = path(example(ctx, true, 1), ~w(manual manual cancel cancel manual))
    assert {:ok, result} = replay(run)
    {:ok, bytes} = Wotex.JSON.encode(result)

    bounds = %{
      "max_states" => 3,
      "max_depth" => 5,
      "max_transitions" => 5,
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
  test "a cancelled proposal stays inert through the last permitted replay", ctx do
    c = example(ctx, false, 2)

    limits = %{
      "max_states" => 3,
      "max_depth" => 256,
      "max_transitions" => 257,
      "max_output_bytes" => c.limits.data["max_bytes"]
    }

    events = ~w(manual cancel) ++ List.duplicate("manual", 254)
    assert {:ok, replay} = replay(T.rebind(path(c, events), limits))
    assert length(replay["transitions"]) == 256
    assert [_] = Enum.flat_map(replay["transitions"], & &1["proposals"])

    assert {:error, %Error{code: :analysis_bound}} =
             replay(T.rebind(path(c, List.insert_at(events, -1, "manual")), limits))
  end

  defp read(file) do
    :wotex_routines
    |> :code.priv_dir()
    |> List.to_string()
    |> Path.join(file)
    |> File.read!()
    |> JSON.decode!()
  end

  defp parse_edges(bytes) do
    ~r/rl \[([a-z-]+)\] : state\(([a-z]+), (\d+)\) => state\(([a-z]+), (\d+)\) \./
    |> Regex.scan(bytes, capture: :all_but_first)
    |> Enum.map(fn [label, before, n, after_phase, m] ->
      %{
        "from" => [before, String.to_integer(n)],
        "to" => [after_phase, String.to_integer(m)],
        "event" => hd(String.split(label, "-"))
      }
    end)
  end

  defp example(ctx, literal, grammar) do
    c = F.compile(F.fixture(), %{"steps" => F.effect("apply", literal)})
    {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)

    time =
      if grammar == 1,
        do: c.time,
        else: Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})

    request = T.request(model, time, {3, 5, 524_288})
    Map.merge(c, %{model: model, request: request, graph: ctx.graph, time: time})
  end

  defp path(c, events, property \\ "fixed_absolute_proposal") do
    {edges, _} =
      Enum.map_reduce(events, ["fresh", 0], fn name, current ->
        edge = Enum.find(c.graph, &(&1["from"] == current and &1["event"] == name))
        {edge, Map.fetch!(edge, "to")}
      end)

    frames =
      for event <- events,
          do: %{"event" => %{c.event | "kind" => event}, "time" => c.time, "snapshot" => c.snapshot}

    T.sample(c, "wotex.routines.proposal.trace@1", edges, frames, property)
  end

  defp replay(c),
    do: ProposalTrace.replay(c.model, c.request, c.trace, c.frames, c.profile, c.limits)
end
