Code.require_file("support/continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.TruthCompletionTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{PredicateMachine, Truth}
  alias Wotex.Routines.Test.ContinuationFixtures

  test "an unknown observation matters only when its two completions disagree" do
    %{profile: profile, limits: limits} = ContinuationFixtures.fixture()

    Enum.reduce(1..5, [[]], fn _, tails ->
      for tail <- tails, value <- [false, true, "unknown"] do
        observations = [value | tail]
        stack = for value <- observations, do: ["literal", value]

        for {name, reduce} <- [{"all", &Enum.all?/1}, {"any", &Enum.any?/1}] do
          pessimistic = reduce.(Enum.map(observations, &(&1 == true)))
          optimistic = reduce.(Enum.map(observations, &(&1 != false)))
          expected = if pessimistic == optimistic, do: pessimistic, else: "unknown"
          code = Enum.reverse(stack, [[name, length(observations)]])

          assert PredicateMachine.run(code, %{}, profile) == {:ok, expected}
          assert Truth.combine(name, observations, profile, limits) == {:ok, expected}
          assert Truth.fold(name, observations) == expected
        end

        observations
      end
    end)
  end
end
