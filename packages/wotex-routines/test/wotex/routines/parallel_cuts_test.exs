Code.require_file("../../support/parallel_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ParallelCutsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Arbitration, Collection, Decision}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.ParallelFixtures, as: P

  @tag timeout: 420_000
  test "every parallel edge agrees with the complete cut under both clocks and every input pair" do
    runner = P.vector()["runner"]

    counts =
      for sample <- runner["cases"], grammar <- [1, 2] do
        c = P.example(sample["inputs"], grammar)
        graph = P.graph(runner, sample)
        initial = %{["fresh", 0, 0, "none"] => nil}

        # Keep a shortest concrete prefix for each reachable state. A
        # retained cut has no new proposals even when both branches count.
        reached =
          Enum.reduce(graph.edges, initial, fn edge, reached ->
            prior = Map.fetch!(reached, edge["from"])
            run = check(c, edge, prior, runner["outcomes"])
            Map.put_new(reached, edge["to"], run)
          end)

        assert map_size(reached) == 25
        assert length(graph.edges) == sample["labelled_edge_count"]
        length(graph.edges)
      end

    assert Enum.sum(counts) == 1704
  end

  defp check(c, edge, prior, outcomes) do
    frame = P.frame(c, edge["event"])
    input = P.input(c, frame, prior)
    assert {:ok, collection} = Collection.evaluate(input, c.profile, c.limits)
    assert [%{"result" => tx}] = collection.data["transitions"]
    assert {:ok, ^tx} = F.advance(%{c | event: frame["event"]}, prior)
    assert length(tx["proposals"]) == if(is_nil(prior), do: 2, else: 0)

    [phase, left, right, decision] = edge["to"]
    run = tx["run"]
    assert length(run["spent"]) == left + right
    assert tx["outcome"] == run["status"]

    expected =
      if phase == "cancelled" do
        assert run["status"] == "cancelled"
        assert Enum.all?(run["steps"], &(&1["status"] == "cancelled"))
        []
      else
        assert run["status"] == "running"
        assert [root, a, b] = run["steps"]
        assert root["status"] == "waiting"
        states = for charge <- [left, right], do: if(charge == 1, do: "reserved", else: "proposed")
        assert [a["status"], b["status"]] == states
        states
      end

    assert Enum.map(collection.data["proposal_states"], & &1["status"]) == expected

    assert Enum.map(collection.data["proposals"], & &1["path"]) ==
             Enum.take([[0], [1]], length(expected))

    check_arbitration(c, input, collection, edge["event"], outcomes[decision])
    run
  end

  defp check_arbitration(c, input, collection, event, outcomes) do
    proposals = collection.data["proposals"]
    dispositions = P.dispositions(event, proposals)
    assert {:ok, claim} = Arbitration.decide(collection, dispositions, 1, c.profile, c.limits)
    assert Enum.map(claim["decisions"], & &1["outcome"]) == outcomes

    assert Enum.map(claim["decisions"], & &1["step_original"]) ==
             Enum.map(proposals, & &1["step_original"])

    group =
      for {proposal, result} <- Enum.zip(proposals, outcomes),
          result in ~w(selected coalesced),
          do: proposal

    assert claim["selected"] === if(group == [], do: [], else: [group])

    current = %{
      "input" => input,
      "batch_limit" => 1,
      "dispositions" => dispositions,
      "arbitration" => claim
    }

    assert {:ok, decision} = Decision.new(collection, c.profile, c.limits)
    assert {:ok, checked} = Decision.check(decision, current, c.profile, c.limits)
    assert checked["arbitration"] === claim
    assert checked["proposal_states"] === collection.data["proposal_states"]
    assert checked["transitions"] === collection.data["transitions"]
  end
end
