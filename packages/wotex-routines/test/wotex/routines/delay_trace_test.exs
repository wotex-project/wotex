defmodule Wotex.Routines.DelayTraceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{DelayTrace, Error, Model, ReceiptTrace, Witness, WitnessProperties}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  Code.require_file("../../support/continuation_fixtures.exs", __DIR__)

  setup_all do
    root = List.to_string(:code.priv_dir(:wotex_routines))

    vector =
      root
      |> Path.join("vectors/wro-04-delay-prefix.json")
      |> File.read!()
      |> JSON.decode!()

    schemas =
      for name <- ~w(witness delay-trace), into: %{} do
        resolved =
          root
          |> Path.join("schemas/wro-04-#{name}.schema.json")
          |> File.read!()
          |> JSON.decode!()
          |> ExJsonSchema.Schema.resolve()

        {name, resolved}
      end

    %{scope: vector["scope"], runner: vector["runner"], schemas: schemas}
  end

  @tag timeout: 240_000
  test "every labelled edge replays under both Boolean inputs and both Time grammars", ctx do
    for literal <- [true, false], mode <- [:legacy, :split] do
      source = example(ctx, literal, mode)
      assert length(ctx.runner["edges"]) == 68

      for [id, label, _] <- ctx.runner["edges"], property <- ctx.scope["claims"] do
        labels = List.insert_at(Enum.at(ctx.runner["paths"], id), -1, label)
        c = sample(source, labels, property)

        assert {:ok, result} = replay(c)
        assert result["trace_digest"] == c.trace["witness_digest"]
        assert result["property"] == property
        assert length(result["transitions"]) == length(labels)
        assert result["reproduced"] == false
        assert result["violation_step"] == nil

        assert Enum.all?(result["transitions"], fn tx ->
                 Enum.all?(tx["proposals"], &(&1["input"] === literal and &1["path"] == [1]))
               end)
      end
    end
  end

  test "the last concrete input survives a stopped continuation and repeats", ctx do
    base = example(ctx, false, :split)

    for ending <- ~w(cancel back generation epoch late deadline), property <- ctx.scope["claims"] do
      c = sample(base, ~w(manual early due last) ++ [ending, "manual", "resume"], property)
      assert {:ok, result} = replay(c)
      assert :ok = ExJsonSchema.Validator.validate(ctx.schemas["delay-trace"], c.trace)
      assert :ok = ExJsonSchema.Validator.validate(ctx.schemas["witness"], c.witness)
      assert :ok = ExJsonSchema.Validator.validate(ctx.schemas["witness"], result)
      assert result["trace_digest"] == hash(c.witness)
      [_, _, due, _, stopped, again, resumed] = result["transitions"]
      assert [proposal] = due["proposals"]
      assert proposal["input"] == false
      assert stopped["run"] === again["run"]
      assert again["run"] === resumed["run"]
      assert List.last(resumed["run"]["steps"])["started_ms"] == base.time["elapsed_ms"] + 100
    end
  end

  test "freshly bound but substituted clock samples, events and snapshots refuse", ctx do
    base = example(ctx, true, :split)

    for label <- ~w(start early due last deadline late back epoch generation manual cancel) do
      c = sample(base, path(label))
      last = List.last(c.frames)
      time = last["time"]

      for changed <- [
            put_in(last, ["time", "elapsed_ms"], time["elapsed_ms"] + 1),
            put_in(last, ["time", "utc_generation"], "utc:2"),
            put_in(last, ["time", "utc_high_ms"], time["utc_high_ms"] + 1),
            put_in(last, ["event", "original"], "original:2"),
            put_in(last, ["snapshot", "id"], "snapshot:2"),
            put_in(last, ["event", "kind"], "handoff"),
            %{last | "time" => Map.drop(time, ~w(utc_generation format))}
          ] do
        forged = rehash(c, List.replace_at(c.frames, -1, changed))
        assert {:error, %Error{code: :delay_trace_mismatch}} = replay(forged)
      end
    end

    for ending <- ~w(epoch generation back) do
      c = sample(base, ["manual", "due", ending, "resume"])
      [_, due | _] = c.frames
      changed = List.replace_at(c.frames, -1, due)
      assert {:error, %Error{code: :delay_trace_mismatch}} = replay(rehash(c, changed))
    end
  end

  test "stale identities, malformed paths and plausible but wrong edge labels cannot enter", ctx do
    c =
      ctx
      |> example(true, :legacy)
      |> sample(~w(manual due last deadline))

    [first, due, last, stop] = c.trace["edges"]

    assert {:error, %Error{code: :unsupported_model_scope}} =
             ReceiptTrace.replay(c.model, c.request, c.trace, c.frames, c.profile, c.limits)

    for name <- Map.keys(c.trace["binding"]) do
      trace = put_in(c.trace, ["binding", name], digest("different"))
      assert {:error, %Error{code: :stale_analysis_binding}} = replay(%{c | trace: trace})
    end

    changed = put_in(c.request, ["time_basis", "elapsed_ms"], c.time["elapsed_ms"] + 1)
    assert {:error, %Error{code: :stale_analysis_binding}} = replay(%{c | request: changed})
    stale = Map.put(c.trace, "witness_digest", digest("other"))
    assert {:error, %Error{code: :stale_witness}} = replay(%{c | trace: stale})

    for bad <- [
          nil,
          [],
          %{},
          7,
          "due",
          [first],
          [last, due, first, stop],
          [first, Map.put(due, "extra", 0), last, stop],
          [first, %{due | "to" => ["proposed", 100, 0]}, last, stop],
          [first, %{due | "from" => ["waiting", 99, 0]}, last, stop],
          [first, due, %{last | "event" => "due"}, stop],
          [first, due, last, %{stop | "event" => "late"}]
        ] do
      assert {:error, %Error{}} = replay(%{c | trace: Map.put(c.trace, "edges", bad)})
    end

    for bad <- [nil, [], 0, "manual", [%{}, %{}, %{}, %{}], List.duplicate(nil, 4)] do
      assert {:error, %Error{}} = replay(%{c | frames: bad})
    end

    for trace <- [
          Map.delete(c.trace, "format"),
          Map.put(c.trace, "extra", true),
          Map.put(c.trace, "property", "completion_evidence"),
          Map.put(c.trace, "format", "wotex.routines.receipt.trace@1")
        ] do
      assert {:error, %Error{}} = replay(%{c | trace: trace})
      assert {:error, _} = ExJsonSchema.Validator.validate(ctx.schemas["delay-trace"], trace)
    end
  end

  @tag timeout: 120_000
  test "all 256 steps can replay but a longer path refuses before the kernel", ctx do
    source = example(ctx, false, :legacy)
    labels = ~w(manual due cancel) ++ List.duplicate("resume", 253)
    budgets = %{"max_depth" => 256, "max_transitions" => 257, "max_output_bytes" => 8_388_608}
    full = rebind(sample(source, labels), budgets)
    assert {:ok, result} = replay(full)
    assert length(result["transitions"]) == 256
    assert List.last(result["transitions"])["run"]["status"] == "cancelled"
    longer = rebind(sample(source, List.insert_at(labels, -1, "manual")), budgets)
    assert {:error, %Error{code: :analysis_bound}} = replay(longer)
  end

  defp path(label) when label in ~w(start early due last deadline late), do: ["manual", label]
  defp path(label), do: ["manual", "early", "due", label]

  test "output bytes, distinct states, model bytes, depth and transitions have hard limits", ctx do
    c =
      ctx
      |> example(true, :legacy)
      |> sample(~w(manual manual due due deadline resume))

    assert {:ok, result} = replay(c)
    {:ok, bytes} = Wotex.JSON.encode(result)

    bounds = %{
      "max_states" => 4,
      "max_depth" => 6,
      "max_transitions" => 6,
      "max_output_bytes" => byte_size(bytes),
      "max_model_bytes" => byte_size(c.model.data["model_bytes"])
    }

    exact = rebind(c, bounds)
    assert {:ok, ^result} = replay(exact)

    for {name, ceiling} <- bounds do
      assert {:error, %Error{code: :analysis_bound}} = replay(rebind(exact, %{name => ceiling - 1}))
    end
  end

  test "the concrete properties examine the accepted coordinate and require a delay", ctx do
    c =
      ctx
      |> example(true, :split)
      |> sample(~w(manual due))

    assert {:ok, %{"transitions" => [first, tx]}} = replay(c)
    program = c.program.data
    run = tx["run"]

    for {property, coordinate, violated} <- [
          {"delay_not_early", run["start_ms"] + 99, true},
          {"delay_not_early", run["start_ms"] + 100, false},
          {"deadline_closed", run["deadline_ms"] - 1, false},
          {"deadline_closed", run["deadline_ms"], true}
        ] do
      test_tx = put_in(tx, ["run", "last_ms"], coordinate)

      assert WitnessProperties.violated?(property, first["run"], test_tx, program, MapSet.new()) ==
               violated

      refute WitnessProperties.violated?(property, nil, first, program, MapSet.new())
    end

    simple = F.compile(F.fixture())

    assert {:error, %Error{code: :unsupported_model_scope}} =
             Witness.replay(simple.program, c.witness, c.profile, c.limits)
  end

  defp example(ctx, literal, mode) do
    [delay, effect] = F.delayed_effect()["steps"]
    steps = %{F.delayed_effect() | "steps" => [delay, %{effect | "input" => literal}]}
    c = F.compile(F.fixture(), %{"steps" => steps})

    time =
      if mode == :legacy,
        do: c.time,
        else: Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})

    {:ok, model} = Model.compile(c.program, ctx.scope, c.profile, c.limits)
    Map.merge(c, %{model: model, runner: ctx.runner, request: request(model, time), time: time})
  end

  defp sample(c, labels, property \\ "delay_not_early") do
    states = c.runner["states"]
    graph = c.runner["edges"]

    {pairs, _} =
      Enum.map_reduce(labels, {0, c.time}, fn name, {id, prior} ->
        [_, _, next] = Enum.find(graph, fn [i, label, _] -> id == i and label == name end)
        to = Enum.at(states, next)
        edge = %{"from" => Enum.at(states, id), "event" => name, "to" => to}

        event =
          case name do
            "manual" -> c.event
            "cancel" -> %{F.resume(c).event | "kind" => "cancel"}
            _ -> F.resume(c).event
          end

        time = clock(name, prior, c.time)
        frame = %{"event" => event, "snapshot" => c.snapshot, "time" => time}
        {{edge, frame}, {next, time}}
      end)

    {edges, frames} = Enum.unzip(pairs)
    program = c.program.data

    witness = %{
      "format" => "wotex.routines.witness@1",
      "program_digest" => program["ir_digest"],
      "source_digest" => program["source_digest"],
      "compiler_basis" => program["context"]["compiler_basis"],
      "initial" => %{"edge" => nil, "runs" => []},
      "property" => property,
      "max_originals" => 1,
      "max_steps" => length(frames),
      "frames" => frames
    }

    trace = %{
      "format" => "wotex.routines.delay.trace@1",
      "binding" => c.request["binding"],
      "property" => property,
      "edges" => edges,
      "witness_digest" => hash(witness)
    }

    Map.merge(c, %{trace: trace, frames: frames, witness: witness})
  end

  defp clock("epoch", time, _), do: %{time | "epoch" => "boot:2"}
  defp clock("generation", time, _), do: %{time | "clock_generation" => "elapsed:2"}
  defp clock("back", time, _), do: Map.update!(time, "elapsed_ms", &(&1 - 1))
  defp clock(label, time, _) when label in ~w(cancel manual resume), do: time

  defp clock(label, _, start) do
    offsets = %{
      "start" => 0,
      "early" => 99,
      "due" => 100,
      "last" => 999,
      "deadline" => 1000,
      "late" => 1001
    }

    Map.update!(start, "elapsed_ms", &(&1 + Map.fetch!(offsets, label)))
  end

  defp replay(c), do: DelayTrace.replay(c.model, c.request, c.trace, c.frames, c.profile, c.limits)

  defp rehash(c, frames) do
    witness = %{c.witness | "frames" => frames}
    %{c | frames: frames, witness: witness, trace: %{c.trace | "witness_digest" => hash(witness)}}
  end

  defp rebind(c, changes) do
    budget = Map.merge(c.request["effective_limits"], changes)
    binding = %{c.trace["binding"] | "budget_digest" => hash(budget)}
    request = %{c.request | "effective_limits" => budget, "binding" => binding}
    %{c | request: request, trace: %{c.trace | "binding" => binding}}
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
      "max_states" => 20,
      "max_transitions" => 68,
      "max_depth" => 16,
      "max_model_bytes" => 65_536,
      "max_output_bytes" => 524_288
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
