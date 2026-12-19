Code.require_file("../../support/decision_fixtures.exs", __DIR__)
Code.require_file("../../support/decision_reference.exs", __DIR__)

defmodule Wotex.Routines.PrecedenceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Arbitration, Collection, Decision, Error}
  alias Wotex.Routines.Test.{ContinuationFixtures, DecisionFixtures, DecisionReference}

  @ordinary %{"constraint" => "allowed", "override" => "none"}
  @choices (for constraint <- ~w(allowed refused unknown),
                override <- ~w(none selected suppressed) do
              %{"constraint" => constraint, "override" => override}
            end)

  for grammar <- [1, 2], phase <- [:fresh, :retained] do
    @tag timeout: 240_000
    test "Time@#{grammar} #{phase} decisions agree with every pair of consumer dispositions" do
      c = fixture(unquote(grammar))

      counts =
        for left <- [false, true], right <- [false, true] do
          members = [{"left", left, "one"}, {"right", right, "one"}]
          point = point(c, members, unquote(phase))
          assert [a, b] = point.data["proposals"]
          assert {:ok, certificate} = Decision.new(point, c.profile, c.limits)

          comparisons =
            for first <- @choices, second <- @choices do
              rules = %{a["step_original"] => first, b["step_original"] => second}
              compare(c, point, certificate, rules, 1)
            end

          length(comparisons)
        end

      assert counts == [81, 81, 81, 81]
    end
  end

  test "two writers conflict before batching even with other free domains" do
    for grammar <- [1, 2], phase <- [:fresh, :retained] do
      c = fixture(grammar)

      members = [
        {"a", false, "shared"},
        {"b", true, "shared"},
        {"c", false, "free"},
        {"d", false, "free"},
        {"e", true, "other"}
      ]

      point = point(c, members, phase)
      assert {:ok, certificate} = Decision.new(point, c.profile, c.limits)

      rules = Map.new(point.data["proposals"], &{&1["step_original"], @ordinary})

      for batch <- 1..5 do
        result = compare(c, point, certificate, rules, batch)
        assert length(result["selected"]) == min(batch, 2)
        assert Enum.count(result["decisions"], &(&1["outcome"] == "conflict")) == 2
      end
    end
  end

  test "the verifier rejects extra groups, missing contributors, swapped decisions and stale policy" do
    c = fixture(2)
    point = point(c, [{"left", true, "pair"}, {"right", true, "pair"}], :retained)
    assert [a, b] = point.data["proposals"]
    assert {:ok, certificate} = Decision.new(point, c.profile, c.limits)
    rules = %{a["step_original"] => @ordinary, b["step_original"] => @ordinary}
    expected = compare(c, point, certificate, rules, 1)
    assert [[^a, ^b]] = expected["selected"]
    original = context(point, rules, 1, expected)

    altered = put_in(rules, [b["step_original"], "constraint"], "unknown")

    for wrong <- [
          put_in(original, ["arbitration", "selected"], [[a]]),
          put_in(original, ["arbitration", "selected"], [[a, b], [a]]),
          put_in(original, ["arbitration", "selected"], [[b, a]]),
          update_in(original, ["arbitration", "decisions"], &Enum.reverse/1),
          update_in(original, ["arbitration", "decisions"], &tl/1),
          update_in(original, ["arbitration", "decisions"], &Enum.take(&1, 1)),
          put_in(original, ["arbitration", "dispositions"], altered),
          put_in(original, ["arbitration", "batch_limit"], 2),
          put_in(original, ["arbitration", "collection_digest"], String.duplicate("0", 64)),
          %{original | "dispositions" => altered},
          put_in(%{original | "dispositions" => altered}, ["arbitration", "dispositions"], altered)
        ] do
      assert {:error, %Error{code: :stale_decision_arbitration}} =
               Decision.check(certificate, wrong, c.profile, c.limits)
    end
  end

  test "the declared input membership and every member's snapshot are independently required" do
    c = fixture(1)
    point = point(c, [{"left", true, "pair"}, {"right", false, "pair"}], :retained)
    input = point.data["input"]

    for changed <- [
          update_in(input, ["entries"], &tl/1),
          update_in(input, ["entries"], &Enum.take(&1, 1)),
          update_in(input, ["entries", Access.at(0), "snapshot", "active_programs"], &tl/1),
          put_in(input, ["entries", Access.at(0), "snapshot", "membership_generation"], "other")
        ] do
      assert {:error, %Error{code: :incomplete_collection}} =
               Collection.evaluate(changed, c.profile, c.limits)
    end
  end

  defp fixture(1), do: ContinuationFixtures.fixture()

  defp fixture(2) do
    c = fixture(1)

    %{
      c
      | time: Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
    }
  end

  defp point(c, members, phase) do
    input = DecisionFixtures.input(c, DecisionFixtures.members(c, members))
    assert {:ok, fresh} = Collection.evaluate(input, c.profile, c.limits)
    assert length(fresh.data["proposals"]) == length(members)

    if phase == :retained do
      retained = DecisionFixtures.retained(fresh)
      assert {:ok, point} = Collection.evaluate(retained, c.profile, c.limits)
      assert point.data["proposals"] === fresh.data["proposals"]
      assert Enum.all?(point.data["transitions"], &(&1["result"]["proposals"] == []))
      point
    else
      fresh
    end
  end

  defp compare(c, point, certificate, rules, batch) do
    expected = DecisionReference.decide(point.data, rules, batch)
    assert {:ok, ^expected} = Arbitration.decide(point, rules, batch, c.profile, c.limits)
    current = context(point, rules, batch, expected)

    assert {:ok, %{"arbitration" => ^expected}} =
             Decision.check(certificate, current, c.profile, c.limits)

    expected
  end

  defp context(point, rules, batch, expected) do
    %{
      "input" => point.data["input"],
      "dispositions" => rules,
      "batch_limit" => batch,
      "arbitration" => expected
    }
  end
end
