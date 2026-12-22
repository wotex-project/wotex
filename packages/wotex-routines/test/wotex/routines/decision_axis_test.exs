defmodule Wotex.Routines.DecisionAxisTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.DecisionAxis

  @domain 0..12

  test "the interval holds exactly the points between the same cuts" do
    for point <- @domain, seed <- 1..40 do
      :rand.seed(:exsss, {point, seed, 3})
      cuts = for _ <- 1..Enum.random(0..5)//1, do: Enum.random(-3..15)

      axis = Enum.reduce(cuts, DecisionAxis.new(point, 0, 12), &DecisionAxis.nearest(&2, &1))
      same = Enum.filter(@domain, &(side(&1, cuts) == side(point, cuts)))

      assert DecisionAxis.interval(axis, false) == %{
               "min" => Enum.min(same),
               "max" => Enum.max(same)
             }

      assert DecisionAxis.interval(axis, true) == %{"min" => point, "max" => Enum.max(same)}
    end
  end

  test "a clock without a coordinate stays without one" do
    assert DecisionAxis.nearest(nil, 5) == nil
  end

  # A cut separates the points before it from the points at or after it.
  defp side(point, cuts), do: for(cut <- cuts, cut in @domain, do: point >= cut)
end
