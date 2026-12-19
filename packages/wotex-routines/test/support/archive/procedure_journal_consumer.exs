defmodule JournalProcedureArchiveTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Arbitration, Collection, Compiler, Decision, Limits, Profile}

  setup_all do
    data = JSON.decode!(File.read!("composition_procedure.json"))
    packaged = Path.join(List.to_string(:code.priv_dir(:wotex_routines)), "vectors/wro-01.json")
    installed = JSON.decode!(File.read!(packaged))
    {:ok, profile} = Profile.new(data["profile"])
    {:ok, limits} = Limits.new(installed["limits"])

    context =
      Map.merge(Map.take(installed, ~w(registry bases)), %{
        "bindings" => data["bindings"],
        "definitions" => [],
        "arguments" => %{},
        "compiler_basis" => System.fetch_env!("WOTEX_ROUTINES_COMPILER_BASIS")
      })

    {:ok, program} = Compiler.compile(data["source"], context, profile, limits)
    projection = Map.put(data["snapshot"], "active_programs", [program.data["ir_digest"]])
    action = Enum.find(installed["bases"], &(&1["id"] == "example.slow"))

    %{
      profile: profile,
      limits: limits,
      program: program.data,
      cut: projection,
      rise: data["rise"],
      time: data["time"],
      report: action["evidence"]["report_contract"]
    }
  end

  test "a complete decision for the two samples agrees at the scalar threshold", c do
    for value <- [2399, 2400, 2401, 2500] do
      current = put_in(c.cut, ["facts", "temperature", "value"], value)
      row = trigger(%{c | cut: current})
      inputs = for group <- row.selected, proposal <- group, do: proposal["input"]
      assert inputs === if(value > 2400, do: [650_000], else: [])
    end
  end

  test "the complete cut retains a reserved Action until handoff, then waits for a reported match",
       c do
    proposed = trigger(c)
    assert [[effect]] = proposed.selected
    assert effect["operation"] == "invokeaction"
    assert effect["resource_domains"] == ["drive:1", "urn:sample:position"]
    original = effect["step_original"]
    assert [%{"step_original" => ^original, "status" => "proposed"}] = proposed.states

    held =
      record(c, proposed, %{
        "kind" => "admission",
        "ref" => "charge",
        "path" => [],
        "outcome" => "held"
      })

    assert held.selected === proposed.selected
    assert held.states == [%{"step_original" => original, "status" => "reserved"}]
    assert [%{"ref" => "charge", "original" => ^original}] = held.run["spent"]
    sent = record(c, held, %{"kind" => "handoff", "path" => [], "ref" => "issued"})
    assert sent.selected == []
    assert sent.states == []

    queue = report(c, sent, "local_queue")
    response = report(c, queue, "protocol_response")
    correlated = report(c, response, "correlated_report")
    match = report(c, correlated, "reported_match")

    for row <- [queue, response, correlated] do
      assert row.run["status"] == "running"
      assert row.selected == []
      assert row.run["spent"] == held.run["spent"]
    end

    assert match.run["status"] == "completed"
    assert match.selected == []
    assert match.run["spent"] === held.run["spent"]
    assert report(c, match, "reported_match").run === match.run
  end

  test "an expired original and a lost sensor epoch never produce a second Action", c do
    proposed = trigger(c)

    held =
      record(c, proposed, %{
        "kind" => "admission",
        "ref" => "charge",
        "path" => [],
        "outcome" => "held"
      })

    sent = record(c, held, %{"kind" => "handoff", "path" => [], "ref" => "issued"})
    expired = record(c, sent, %{"kind" => "resume"}, 15_030)
    assert expired.run["status"] == "expired"
    assert expired.selected == []
    assert expired.run["spent"] === sent.run["spent"]
    assert [%{"status" => "unknown"}] = expired.run["steps"]
    assert record(c, expired, %{"kind" => "resume"}, 15_031).selected == []

    changed = put_in(c.cut, ["facts", "temperature", "source_epoch"], "sensor:replacement")
    assert trigger(%{c | cut: changed}).selected == []
  end

  defp trigger(c) do
    entry = %{run: nil, edge: nil, snapshot: c.cut}

    low =
      record(
        c,
        entry,
        %{
          "kind" => "fact",
          "binding" => "signal",
          "fact_id" => "signal:1",
          "original" => "trigger:1"
        },
        20
      )

    assert low.run == nil
    assert low.selected == []
    high = put_in(c.cut, ["facts", "signal"], c.rise)

    record(c, %{low | snapshot: high}, %{
      "kind" => "fact",
      "binding" => "signal",
      "fact_id" => "signal:2"
    })
  end

  defp report(c, row, stage) do
    record(c, row, %{
      "kind" => "result",
      "path" => [],
      "stage" => stage,
      "ref" => "stage:" <> stage,
      "outcome" => "accepted",
      "report_contract" => if(stage in ~w(correlated_report reported_match), do: c.report)
    })
  end

  defp record(c, row, fields, elapsed \\ 30) do
    members = %{
      "programs" => [c.program["ir_digest"]],
      "generation" => row.snapshot["membership_generation"]
    }

    event =
      Map.merge(%{"program_digest" => c.program["ir_digest"], "original" => "trigger:2"}, fields)

    entry = %{
      "program" => c.program,
      "snapshot" => row.snapshot,
      "event" => event,
      "prior" => %{"original" => row.run, "busy" => nil, "edge" => row.edge}
    }

    input = %{
      "format" => "wotex.routines.collection-input@2",
      "membership" => members,
      "entries" => [entry],
      "time" => %{c.time | "elapsed_ms" => elapsed}
    }

    assert {:ok, point} = Collection.evaluate(input, c.profile, c.limits)
    assert {:ok, claim} = Decision.new(point, c.profile, c.limits)

    dispositions =
      Map.new(
        point.data["proposals"],
        &{&1["step_original"], %{"constraint" => "allowed", "override" => "none"}}
      )

    assert {:ok, cut} = Arbitration.decide(point, dispositions, 1, c.profile, c.limits)

    current = %{
      "input" => input,
      "dispositions" => dispositions,
      "batch_limit" => 1,
      "arbitration" => cut
    }

    assert {:ok, checked} = Decision.check(claim, current, c.profile, c.limits)
    assert checked["scope"] == "provided_membership_time_cell_only"
    [%{"result" => result}] = checked["transitions"]

    %{
      run: result["run"],
      edge: result["edge"],
      snapshot: row.snapshot,
      selected: checked["arbitration"]["selected"],
      states: checked["proposal_states"]
    }
  end
end
