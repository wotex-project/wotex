defmodule SourceProcedureArchiveTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Compiler, Kernel, Limits, Profile, Transition}

  setup_all do
    fixture = JSON.decode!(File.read!("composition_procedure.json"))
    path = Path.join(to_string(:code.priv_dir(:wotex_routines)), "vectors/wro-01.json")
    corpus = JSON.decode!(File.read!(path))
    {:ok, limits} = Limits.new(corpus["limits"])
    {:ok, profile} = Profile.new(fixture["profile"])
    [_, _, _, slow, _] = corpus["bases"]

    context = %{
      "registry" => corpus["registry"],
      "bases" => corpus["bases"],
      "bindings" => fixture["bindings"],
      "definitions" => [],
      "arguments" => %{},
      "compiler_basis" => System.fetch_env!("WOTEX_ROUTINES_COMPILER_BASIS")
    }

    {:ok, program} = Compiler.compile(fixture["source"], context, profile, limits)
    low = Map.put(fixture["snapshot"], "active_programs", [program.data["ir_digest"]])
    high = put_in(low, ["facts", "signal"], fixture["rise"])

    %{
      source: fixture["source"],
      profile: profile,
      limits: limits,
      slow: slow,
      program: program,
      low: low,
      high: high,
      time: fixture["time"]
    }
  end

  test "a rising Event and qualified scalar yield exactly the installed slow Action", c do
    assert c.source["condition"] == %{"op" => "gt", "binding" => "temperature", "value" => 2400}
    assert c.slow["timing"]["duration_ms"] == 120_000
    assert c.slow["timing"]["deadline_ms"] == 15_000
    assert c.slow["effects"]["repeat"] == "never"

    for {value, expected} <- [{2399, []}, {2400, []}, {2401, [650_000]}, {2500, [650_000]}] do
      snapshot = put_in(c.high, ["facts", "temperature", "value"], value)
      high = rise(c, snapshot)
      assert high["edge"]["baseline"] == true
      assert Enum.map(high["proposals"], & &1["input"]) === expected

      if expected != [] do
        assert [
                 %{
                   "path" => [],
                   "operation" => "invokeaction",
                   "completion" => "reported_match",
                   "resource_domains" => ["drive:1", "urn:sample:position"]
                 } = effect
               ] = high["proposals"]

        assert effect["installed_basis"] === Map.take(c.slow, ~w(id version semantic_digest))
        assert high["run"]["deadline_ms"] == 180_030
        assert [%{"deadline_ms" => 15_030}] = high["run"]["steps"]
      end
    end
  end

  test "replay, lost continuity and clock or quality changes cannot generate the Action", c do
    for binding <- ["signal", "temperature"],
        {key, value} <- [
          {"quality", "invalid"},
          {"replay", "replayed"},
          {"continuity", "lost"},
          {"source_epoch", "other"},
          {"receipt_epoch", "other"},
          {"expires_ms", 30},
          {"source_time_trust", "unknown"}
        ] do
      snapshot = put_in(c.high, ["facts", binding, key], value)
      result = rise(c, snapshot)
      assert result["proposals"] == []
      if binding == "signal", do: assert(result["outcome"] == "no-edge")
    end
  end

  test "the report threshold preserves the same charged original across four software stages", c do
    first = rise(c, c.high)
    [proposal] = first["proposals"]
    held = receipt(c, first, %{"kind" => "admission", "ref" => "charge", "outcome" => "held"})
    sent = receipt(c, held, %{"kind" => "handoff", "ref" => "issued"})
    assert held["proposals"] == []
    assert sent["proposals"] == []
    assert [%{"original" => original, "ref" => "charge"}] = sent["run"]["spent"]
    assert original == proposal["step_original"]

    final =
      Enum.reduce(
        ~w(local_queue protocol_response correlated_report reported_match),
        sent,
        fn stage, point ->
          contract =
            if stage in ~w(correlated_report reported_match),
              do: c.slow["evidence"]["report_contract"]

          next =
            receipt(c, point, %{
              "kind" => "result",
              "stage" => stage,
              "ref" => "stage:" <> stage,
              "outcome" => "accepted",
              "report_contract" => contract
            })

          assert next["proposals"] == []
          assert next["outcome"] == if(stage == "reported_match", do: "completed", else: "running")
          assert next["run"]["spent"] === sent["run"]["spent"]
          next
        end
      )

    assert [%{"status" => "completed"}] = final["run"]["steps"]
  end

  defp rise(c, high) do
    first =
      point(c, c.low, 20, nil, nil, %{
        "kind" => "fact",
        "binding" => "signal",
        "fact_id" => "signal:1",
        "original" => "trigger:1"
      })

    assert first["outcome"] == "no-edge"
    assert first["edge"]["baseline"] == false
    assert first["run"] == nil

    point(c, high, 30, nil, first["edge"], %{
      "kind" => "fact",
      "binding" => "signal",
      "fact_id" => "signal:2"
    })
  end

  defp receipt(c, point, fields) do
    point(c, c.high, 30, point["run"], point["edge"], Map.put(fields, "path", []))
  end

  defp point(c, snapshot, now, run, edge, fields) do
    prior = %{"original" => run, "edge" => edge, "busy" => nil}

    event =
      Map.merge(
        %{"program_digest" => c.program.data["ir_digest"], "original" => "trigger:2"},
        fields
      )

    time = %{c.time | "elapsed_ms" => now}

    assert {:ok, result} =
             Kernel.advance(c.program, event, snapshot, time, prior, c.profile, c.limits)

    assert :ok =
             Transition.verify(c.program, event, snapshot, time, prior, result, c.profile, c.limits)

    result
  end
end
