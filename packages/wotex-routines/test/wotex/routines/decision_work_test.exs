Code.require_file("../../support/decision_fixtures.exs", __DIR__)

defmodule Wotex.Routines.DecisionWorkTest do
  @moduledoc false

  # The call counters cover the whole VM for the short duration of derive/2.
  use ExUnit.Case, async: false

  alias Wotex.Routines.{DecisionCell, ExecutionTree}
  alias Wotex.Routines.Test.{ContinuationFixtures, DecisionFixtures}

  @calls [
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
        {cell, counts} = visits(point.data, c.limits)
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

  defp visits(data, limits) do
    Code.ensure_loaded!(DecisionCell)
    session = :trace.session_create(__MODULE__, self(), [])

    try do
      for mfa <- @calls, do: assert(1 == :trace.function(session, mfa, true, [:call_count]))
      assert {:ok, cell} = DecisionCell.derive(data, limits)

      counts =
        Map.new(@calls, fn {_, name, _} = mfa ->
          {:call_count, count} = :trace.info(session, mfa, :call_count)
          {name, count}
        end)

      {cell, counts}
    after
      :trace.session_destroy(session)
    end
  end
end
