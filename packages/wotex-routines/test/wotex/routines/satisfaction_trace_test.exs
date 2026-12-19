Code.require_file("../../support/satisfaction_fixtures.exs", __DIR__)
Code.require_file("../../support/trace_fixtures.exs", __DIR__)

defmodule Wotex.Routines.SatisfactionTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Model, ReceiptTrace, Witness}
  alias Wotex.Routines.Test.SatisfactionFixtures, as: S
  alias Wotex.Routines.Test.TraceFixtures, as: T

  setup_all do
    vector = S.vector()
    runner = vector["runner"]
    root = List.to_string(:code.priv_dir(:wotex_routines))

    schema =
      root
      |> Path.join("schemas/wro-04-satisfaction-trace.schema.json")
      |> File.read!()
      |> JSON.decode!()
      |> ExJsonSchema.Schema.resolve()

    %{
      root: root,
      scope: vector["scope"],
      schema: schema,
      graph: runner["edges"],
      initial: hd(runner["states"]),
      paths: S.paths(runner)
    }
  end

  @tag timeout: 120_000
  test "every declared edge replays under both Boolean inputs, Time grammars and four claims",
       ctx do
    assert length(ctx.graph) == 45

    for literal <- [true, false], grammar <- [1, 2] do
      c = example(ctx, literal, grammar)

      for edge <- ctx.graph, claim <- ctx.scope["claims"] do
        prefix = Map.fetch!(ctx.paths, edge["from"])
        edges = List.insert_at(prefix, -1, edge)
        run = sample(c, edges, claim)
        assert :ok = ExJsonSchema.Validator.validate(ctx.schema, run.trace)
        assert {:ok, result} = replay(run)
        assert result["trace_digest"] === T.hash(run.witness)
        refute result["reproduced"]
        assert length(result["transitions"]) == length(edges)
        assert [%{"input" => ^literal}] = Enum.flat_map(result["transitions"], & &1["proposals"])
      end
    end
  end

  test "before or after admission an exact duplicate retains only the original charge", ctx do
    for literal <- [false, true], hold <- [[], ["held"]] do
      c = example(ctx, literal, 2)
      run = path(c, ["manual" | hold] ++ ~w(satisfied satisfied cancel manual))
      assert {:ok, replay} = replay(run)
      assert {:ok, ^replay} = Witness.replay(c.program, run.witness, c.profile, c.limits)
      terminal = Enum.take(replay["transitions"], -4)
      [first, duplicate, cancelled, repeated] = terminal
      completed = first["run"]
      assert duplicate["run"] === completed
      assert cancelled["run"] === %{completed | "status" => "cancelled", "reason" => "cancelled"}
      assert repeated["run"] === cancelled["run"]
      assert Enum.all?(terminal, &(&1["proposals"] === []))

      [step] = completed["steps"]
      assert completed["status"] == "completed"
      assert length(completed["spent"]) == length(hold)
      assert step["receipts"]["admission"] != nil == (hold != [])
      assert %{"outcome" => "matched"} = step["receipts"]["satisfied"]

      for key <- ~w(handoff local_queue protocol_response reported_match correlated_report terminal),
          do: assert(is_nil(step["receipts"][key]))
    end
  end

  test "even a rehashed manual prefix needs a qualified matching Fact", ctx do
    for literal <- [true, false] do
      c = example(ctx, literal, 1)
      run = path(c, ~w(manual held handoff ack match))
      assert {:ok, _} = replay(run)
      fact = c.snapshot["facts"]["actuator"]

      for changed <- [
            nil,
            %{fact | "value" => not literal},
            %{fact | "source_epoch" => "other"},
            %{fact | "quality" => "unknown"},
            %{fact | "continuity" => "lost"},
            %{fact | "replay" => "retained"},
            %{fact | "receipt_epoch" => "other"},
            %{fact | "expires_ms" => c.time["elapsed_ms"]},
            %{fact | "source_time_basis" => T.digest("other basis")}
          ] do
        frames = Enum.map(run.frames, &put_in(&1["snapshot"]["facts"]["actuator"], changed))
        altered = T.rehash(run, frames)
        assert {:ok, _} = Witness.replay(c.program, altered.witness, c.profile, c.limits)

        assert {:error, %Error{code: :unsupported_model_scope, path: "/snapshot/facts"}} =
                 replay(altered)
      end
    end
  end

  test "a changed snapshot, clock, Fact reference or receipt cannot pass by recomputing the hash",
       ctx do
    run = path(example(ctx, true, 2), ~w(manual held satisfied satisfied))

    for changed <- [
          put_in(run.frames, [Access.at(-1), "snapshot", "facts", "actuator"], nil),
          put_in(run.frames, [Access.at(-1), "time", "utc_generation"], "utc:2"),
          put_in(run.frames, [Access.at(-1), "event", "ref"], "other"),
          put_in(run.frames, [Access.at(-1), "event", "fact_id"], "other"),
          put_in(run.frames, [Access.at(-1), "event", "original"], "other")
        ] do
      assert {:error, %Error{code: :receipt_trace_mismatch}} = replay(T.rehash(run, changed))
    end

    for key <- ["fact_id", "report_contract"] do
      frames =
        Enum.map(run.frames, fn frame ->
          if frame["event"]["kind"] == "satisfied" do
            changed = if key == "fact_id", do: "other", else: Map.put(run.contract, "id", "other")
            put_in(frame, ["event", key], changed)
          else
            frame
          end
        end)

      assert {:error, %Error{}} = replay(T.rehash(run, frames))
    end
  end

  test "changed evidence and cross-profile substitutions refuse before returning a replay", ctx do
    c = example(ctx, false, 1)
    run = path(c, ~w(manual held satisfied))
    [first, second, last] = run.trace["edges"]

    for to <- [
          ["completed", 1, 0, false, "satisfied", true],
          ["completed", 1, 1, true, "match", true],
          ["completed", 1, 1, false, "none", true],
          ["completed", 1, 1, false, "satisfied", false]
        ] do
      edges = [first, second, %{last | "to" => to}]

      assert {:error, %Error{code: :receipt_trace_mismatch}} =
               replay(put_in(run.trace["edges"], edges))
    end

    stale = put_in(run.trace["binding"]["model_digest"], T.digest("other"))
    assert {:error, %Error{code: :stale_analysis_binding}} = replay(stale)

    old =
      ctx.root
      |> Path.join("vectors/wro-04-receipt-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    assert {:ok, staged} = Model.compile(c.program, old["scope"], c.profile, c.limits)
    request = T.request(staged, c.time, {12, 37, 65_536})

    other = %{
      run
      | model: staged,
        request: request,
        trace: %{run.trace | "binding" => request["binding"]}
    }

    assert {:error, %Error{code: :unsupported_model_scope}} = replay(other)
    legacy = put_in(other.trace["format"], "wotex.routines.receipt.trace@1")
    assert {:error, %Error{code: :receipt_trace_mismatch}} = replay(legacy)

    assert {:error, %Error{code: :unsupported_model_scope}} =
             replay(put_in(run.trace["format"], "wotex.routines.receipt.trace@1"))
  end

  test "exact budgets count the distinct charged state and all duplicate edges", ctx do
    run = path(example(ctx, false, 2), ~w(manual held satisfied satisfied))
    assert {:ok, result} = replay(run)
    {:ok, bytes} = Wotex.JSON.encode(result)

    bounds = %{
      "max_states" => 4,
      "max_depth" => 4,
      "max_transitions" => 4,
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
  test "repeated satisfaction stops at the 256-step path bound", ctx do
    c = example(ctx, true, 2)

    limits = %{
      "max_states" => 4,
      "max_depth" => 256,
      "max_transitions" => 257,
      "max_output_bytes" => c.limits.data["max_bytes"]
    }

    labels = ~w(manual held) ++ List.duplicate("satisfied", 254)
    assert {:ok, result} = replay(T.rebind(path(c, labels), limits))
    assert length(result["transitions"]) == 256
    assert [_] = Enum.flat_map(result["transitions"], & &1["proposals"])
    assert [_] = List.last(result["transitions"])["run"]["spent"]
    longer = List.insert_at(labels, -1, "satisfied")
    assert {:error, %Error{code: :analysis_bound}} = replay(T.rebind(path(c, longer), limits))
  end

  defp example(ctx, literal, grammar) do
    c = S.example(literal, grammar)
    {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
    request = T.request(model, c.time, {14, 45, 524_288})
    Map.merge(c, %{model: model, request: request, graph: ctx.graph, initial: ctx.initial})
  end

  defp path(c, names) do
    {edges, _} =
      Enum.map_reduce(names, c.initial, fn name, current ->
        edge = Enum.find(c.graph, &(&1["from"] == current and &1["event"] == name))
        {edge, Map.fetch!(edge, "to")}
      end)

    sample(c, edges, "completion_evidence")
  end

  defp sample(c, edges, claim) do
    frames =
      Enum.map(edges, fn edge ->
        %{"event" => S.event(c, edge["event"]), "snapshot" => c.snapshot, "time" => c.time}
      end)

    T.sample(c, "wotex.routines.satisfaction.trace@1", edges, frames, claim)
  end

  defp replay(c),
    do: ReceiptTrace.replay(c.model, c.request, c.trace, c.frames, c.profile, c.limits)
end
