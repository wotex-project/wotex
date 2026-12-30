Code.require_file("../../support/decision_fixtures.exs", __DIR__)
Code.require_file("../../support/decision_reference.exs", __DIR__)

defmodule Wotex.Routines.DecisionWorkTest do
  @moduledoc false

  # Isolate each measurement because call_count covers the whole VM.
  use ExUnit.Case, async: false

  alias Wotex.Routines.{
    Compiler,
    Decision,
    DecisionArbitration,
    DecisionCell,
    DecisionCollection,
    DecisionPending,
    ExecutionTree,
    Transition,
    TransitionTree
  }

  alias Wotex.Routines.Test.{ContinuationFixtures, DecisionFixtures, DecisionReference}

  @cell_calls [
    {DecisionCell, :entry, 3},
    {DecisionCell, :fact, 3},
    {DecisionCell, :run, 3},
    {DecisionCell, :started, 3},
    {DecisionCell, :cut, 3},
    {ExecutionTree, :nodes, 1}
  ]

  test "retained work visits each member, step and history once per decision cell" do
    c = ContinuationFixtures.fixture()

    for count <- [1, 16, 64] do
      first = DecisionFixtures.collection(c, DecisionFixtures.capacity_input(c, count))
      retained = DecisionFixtures.collection(c, DecisionFixtures.retained(first))
      assert length(first.data["proposals"]) == count * 16
      assert retained.data["proposals"] === first.data["proposals"]

      for {point, copies} <- [{first, 1}, {retained, 2}] do
        {cell, calls} = measure(@cell_calls, fn -> DecisionCell.derive(point.data, c.limits) end)
        counts = Map.new(calls, fn {{_, name, _}, count} -> {name, count} end)
        assert cell["elapsed"] === %{"min" => 20, "max" => 1019}

        # Each member has one parallel root, four groups and sixteen effects.
        # Its three history slots are original, busy and result. A populated
        # slot contributes one deadline per step plus last_ms and deadline_ms.
        assert counts === %{
                 entry: count,
                 nodes: 21 * count,
                 fact: count,
                 run: 3 * count,
                 started: 21 * count * copies,
                 cut: 23 * count * copies
               }
      end
    end
  end

  @tag timeout: 180_000
  test "public checking verifies the complete fresh and retained set before the sixteen-group cut" do
    c = ContinuationFixtures.fixture()

    for members <- [1, 16, 64] do
      first = DecisionFixtures.collection(c, DecisionFixtures.capacity_input(c, members))
      retained = DecisionFixtures.collection(c, DecisionFixtures.retained(first))

      for {point, histories} <- [{first, 1}, {retained, 2}] do
        decision = DecisionFixtures.decision(c, point)
        expected = expected_calls(members, histories)
        context = context(point.data)

        {checked, counts} =
          measure(Map.keys(expected), fn ->
            DecisionFixtures.proof(fn -> Decision.check(decision, context, c.profile, c.limits) end)
          end)

        assert counts === expected
        assert checked["arbitration"] === context["arbitration"]
        assert checked["proposal_states"] === point.data["proposal_states"]
        assert length(checked["arbitration"]["decisions"]) == 16 * members
        assert length(checked["arbitration"]["selected"]) == min(members, 16)
      end
    end
  end

  defp context(point) do
    dispositions =
      point["proposals"]
      |> Enum.with_index()
      |> Map.new(fn {proposal, index} ->
        override = if rem(index, 2) == 0, do: "selected", else: "none"
        {proposal["step_original"], %{"constraint" => "allowed", "override" => override}}
      end)

    %{
      "input" => point["input"],
      "batch_limit" => 16,
      "dispositions" => dispositions,
      "arbitration" => DecisionReference.decide(point, dispositions, 16)
    }
  end

  defp expected_calls(members, histories) do
    # Fresh transitions emit sixteen new proposals. A retained resume emits
    # none, but both must prove every pending contributor. Each member has
    # eight ordinary candidates after overrides and one equivalence group.
    emitted = if histories == 1, do: 16, else: 0

    %{
      {Compiler, :compile, 4} => 2 * members,
      {DecisionCollection, :admit, 2} => 0,
      {DecisionCollection, :from_bounded_value, 1} => 1,
      {DecisionCollection, :verify_bounded, 4} => 1,
      {DecisionCollection, :entry, 3} => members,
      {Transition, :verify, 8} => members,
      {TransitionTree, :visit, 3} => 21 * members,
      {TransitionTree, :proposal, 5} => (16 + emitted) * members,
      {DecisionPending, :visit, 3} => 21 * members,
      {DecisionPending, :proposal, 4} => 16 * members,
      {DecisionArbitration, :disposition_outcome, 4} => 16 * members,
      {DecisionArbitration, :incompatible_domain?, 3} => 9 * members,
      {DecisionArbitration, :select_group, 4} => min(members, 16),
      {DecisionCell, :entry, 3} => members,
      {DecisionCell, :started, 3} => 21 * members * histories,
      {DecisionCell, :cut, 3} => 23 * members * histories
    }
  end

  defp measure(calls, operation) do
    for {module, _, _} <- calls, do: Code.ensure_loaded!(module)
    session = :trace.session_create(__MODULE__, self(), [])

    try do
      for mfa <- calls, do: assert(1 == :trace.function(session, mfa, true, [:call_count]))
      assert {:ok, result} = operation.()

      counts =
        Map.new(calls, fn mfa ->
          {:call_count, count} = :trace.info(session, mfa, :call_count)
          {mfa, count}
        end)

      {result, counts}
    after
      :trace.session_destroy(session)
    end
  end
end
