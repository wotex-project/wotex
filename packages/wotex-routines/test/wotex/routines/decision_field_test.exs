Code.require_file("../../support/decision_fixtures.exs", __DIR__)

defmodule Wotex.Routines.DecisionFieldTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Decision, Error, Validation}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.DecisionFixtures, as: D

  @tag timeout: 180_000
  test "every field in a rehashed staged transition and its complete contributors is checked" do
    for grammar <- [1, 2] do
      c = fixture(grammar)
      [held | rest] = sequence(c)
      final = List.last(rest)
      assert [%{"status" => "reserved"}] = held.data["proposal_states"]
      assert [%{"status" => "proposed"}] = final.data["proposal_states"]
      assert [%{"path" => [1, 0]}] = final.data["proposals"]

      [first, second] = for collection <- [held, final], do: challenge(c, collection)
      assert {first, second} == if(grammar == 1, do: {231, 275}, else: {245, 289})
    end
  end

  test "a different valid receipt, including its recomputed digest and spend, cannot be substituted" do
    for grammar <- [1, 2], c = fixture(grammar), point <- sequence(c) do
      input = point.data["input"]
      path = ["entries", Access.at(0), "event", "ref"]
      alternate = D.collection(c, update_in(input, path, &("other:" <> &1)))
      assert alternate.data["transitions"] !== point.data["transitions"]
      assert %Decision{} = D.decision(c, alternate)

      claim = D.decision(c, point)
      refuse(c, claim.data, %{alternate.data | "input" => input}, path)
    end
  end

  @tag timeout: 180_000
  test "every changed edge field, prior coordinate and sampled fact invalidates the proof" do
    for grammar <- [1, 2] do
      c = fixture(grammar)
      {low, high} = edge(c)
      assert hd(low.data["transitions"])["result"]["outcome"] == "no-edge"
      assert hd(high.data["transitions"])["result"]["edge"]["baseline"] == true
      assert length(high.data["proposals"]) == 1

      [first, second] = for collection <- [low, high], do: challenge(c, collection)
      assert {first, second} == if(grammar == 1, do: {86, 165}, else: {89, 171})
    end
  end

  test "negative and unknown members cannot be relabelled as each other after rehashing" do
    for grammar <- [1, 2] do
      c = fixture(grammar)

      [negative, unknown] =
        for truth <- [false, "unknown"] do
          steps = %{
            "id" => "branch",
            "kind" => "if",
            "condition" => %{"op" => "literal", "value" => truth},
            "then" => F.effect("unused"),
            "else" => %{"kind" => "noop", "id" => "otherwise"}
          }

          program = F.compile(c, %{"steps" => steps})
          point = D.collection(c, D.input(c, [program]))
          assert point.data["proposals"] == []
          assert challenge(c, point) == if(grammar == 1, do: 92, else: 98)
          point
        end

      assert hd(negative.data["transitions"])["result"]["outcome"] == "completed"
      assert hd(unknown.data["transitions"])["result"]["outcome"] == "blocked"

      for {left, right} <- [{negative, unknown}, {unknown, negative}] do
        original = D.decision(c, left)
        path = ["transitions", Access.at(0), "result", "run", "steps", Access.at(0), "branch"]
        wrong = put_in(left.data, path, get_in(right.data, path))
        assert wrong !== left.data
        refuse(c, original.data, wrong, [:branch])
      end
    end
  end

  defp challenge(c, collection) do
    claim = D.decision(c, collection)
    assert {:ok, _} = D.proof(fn -> Decision.to_map(claim.data, c.profile, c.limits) end)
    fields = leaves(Map.take(collection.data, ~w(transitions proposals proposal_states)), [])

    for {path, value} <- fields do
      access = Enum.map(path, fn key -> if is_integer(key), do: Access.at(key), else: key end)
      wrong = put_in(collection.data, access, change(value))
      assert wrong !== collection.data
      refuse(c, claim.data, wrong, path)
    end

    length(fields)
  end

  defp refuse(c, claim, changed, path) do
    collection = rehash(changed, "collection_digest", c.limits)
    decision = rehash(%{claim | "collection" => collection}, "decision_digest", c.limits)

    D.proof(fn ->
      assert {:error, %Error{}} =
               Decision.verify_point(claim["collection"]["input"], collection, c.profile, c.limits),
             inspect(path)

      assert {:error, %Error{}} = Decision.to_map(decision, c.profile, c.limits), inspect(path)
    end)
  end

  defp rehash(data, key, limits) do
    {:ok, digest} = Validation.hash(Map.delete(data, key), limits)
    Map.put(data, key, digest)
  end

  defp leaves(data, path) when is_map(data) and map_size(data) > 0 do
    Enum.flat_map(data, fn {key, value} -> leaves(value, [key | path]) end)
  end

  defp leaves([_ | _] = data, path) do
    data
    |> Enum.with_index()
    |> Enum.flat_map(fn {value, index} -> leaves(value, [index | path]) end)
  end

  defp leaves(data, path), do: [{Enum.reverse(path), data}]

  defp change(nil), do: "changed"
  defp change(true), do: false
  defp change(false), do: true
  defp change(n) when is_integer(n), do: n + 1
  defp change([]), do: [0]
  defp change(%{}), do: %{"added" => true}
  defp change("sha256:0" <> tail), do: "sha256:1" <> tail
  defp change("sha256:" <> <<_, tail::binary>>), do: "sha256:0" <> tail
  defp change(text) when is_binary(text), do: text <> ":changed"

  defp fixture(1), do: F.fixture(sensor: true)

  defp fixture(2) do
    c = fixture(1)
    time = Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
    %{c | time: time}
  end

  defp sequence(c) do
    branch = %{
      "id" => "branch",
      "kind" => "if",
      "condition" => %{"op" => "literal", "value" => true},
      "then" => F.effect("chosen"),
      "else" => F.effect("other", true)
    }

    steps = %{"id" => "sequence", "kind" => "sequence", "steps" => [F.effect("one"), branch]}
    program = F.compile(c, %{"steps" => steps})
    first = D.collection(c, D.input(c, [program]))
    held = receipt(c, first, %{"kind" => "admission", "ref" => "charge", "outcome" => "held"})
    sent = receipt(c, held, %{"kind" => "handoff", "ref" => "mark"})

    results =
      Enum.scan(
        ~w(local_queue protocol_response correlated_report reported_match),
        sent,
        fn stage, point ->
          contract =
            if stage in ~w(correlated_report reported_match),
              do: hd(c.context["bases"])["evidence"]["report_contract"]

          receipt(c, point, %{
            "kind" => "result",
            "ref" => "reported:" <> stage,
            "stage" => stage,
            "outcome" => "accepted",
            "report_contract" => contract
          })
        end
      )

    [held, sent | results]
  end

  defp receipt(c, previous, fields) do
    input = D.retained(previous)
    extra = Map.put(fields, "path", [0])
    D.collection(c, update_in(input, ["entries", Access.at(0), "event"], &Map.merge(&1, extra)))
  end

  defp edge(c) do
    trigger = %{
      "kind" => "edge",
      "binding" => "sensor",
      "direction" => "rising",
      "debounce_ms" => 0,
      "cooldown_ms" => 20,
      "hysteresis" => %{"enter" => 2500, "exit" => 1500}
    }

    program = F.compile(c, %{"trigger" => trigger})
    low = F.sample(program, 1, 20, 1000)
    high = F.sample(program, 2, 30, 3000)
    first = D.collection(c, D.input(low, [low]))
    edge = hd(first.data["transitions"])["result"]["edge"]
    input = put_in(D.input(high, [high]), ["entries", Access.at(0), "prior", "edge"], edge)
    {first, D.collection(c, input)}
  end
end
