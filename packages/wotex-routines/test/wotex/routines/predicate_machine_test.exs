Code.require_file("../../support/continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.PredicateMachineTest do
  @moduledoc false

  # A condition runs as a small stack program. Random conditions compare that
  # program with a direct recursive evaluation of the same tree.

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, PredicateMachine}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  @conditions 2_000
  @truths [true, false, "unknown"]

  setup_all do
    Map.take(F.fixture(), [:profile, :limits])
  end

  test "a compiled condition has the value of its tree", c do
    seen =
      for seed <- 1..@conditions, into: MapSet.new() do
        {tree, random} = tree(3, :rand.seed_s(:exsss, {seed, 5, 11}))
        {values, _} = values(random)
        expected = evaluate(tree, values)

        assert {:ok, expected} == run(code(tree), values, c), "seed #{seed}: #{inspect(tree)}"
        expected
      end

    assert seen == MapSet.new(@truths)
  end

  test "a comparison is unknown for a missing, unknown or non-integer value", c do
    for operation <- ~w(gt lt), values <- [%{}, %{"a" => :unknown}, %{"a" => {:known, true}}] do
      assert {:ok, "unknown"} == run([[operation, "a", 1]], values, c)
    end

    assert {:ok, "unknown"} == run([["gt", "a", true]], %{"a" => {:known, 1}}, c)
    assert {:ok, "unknown"} == run([["eq", "a", 1]], %{"a" => :unknown}, c)
    assert {:ok, false} == run([["eq", "a", 1]], %{"a" => {:known, 1.0}}, c)
  end

  test "a malformed program is refused", c do
    for code <- [
          :not_a_list,
          [["not"]],
          [["all", 1]],
          [["literal", true], ["any", 2]],
          [["literal", true], ["all", 0]],
          [["literal", true], ["all", -1]],
          [["literal", true], ["literal", false]],
          [["literal", nil]],
          [["literal", 1], ["not"]],
          [["eq", :sensor, 1]],
          [["ge", "sensor", 1]],
          [["literal", true], ["xor", 1]],
          ["literal"]
        ] do
      assert {:error, %Error{code: :invalid_predicate_program}} = run(code, %{}, c),
             inspect(code)
    end
  end

  test "a decisive value cannot hide an underflow or consume the enclosing argument", c do
    for {op, winner, other} <- [{"all", false, "any"}, {"any", true, "all"}] do
      width = c.profile.data["predicate_nodes"] - 3
      stack = [["literal", winner] | List.duplicate(["literal", "unknown"], width - 1)]

      assert {:error, %Error{code: :invalid_predicate_program}} =
               run(Enum.reverse(stack, [[op, width + 1]]), %{}, c)

      # The inner result is decisive, but the outer operator still needs its own argument.
      for outer <- [true, false, "unknown"] do
        code = [["literal", outer] | Enum.reverse(stack, [[op, width], [other, 2]])]
        assert run(code, %{}, c) == {:ok, outer}
      end
    end
  end

  test "a program must have an instruction and stay within the profile", c do
    maximum = c.profile.data["predicate_nodes"]
    longest = [["literal", true] | List.duplicate(["not"], maximum - 1)]

    assert {:ok, truth} = run(longest, %{}, c)
    assert truth == (rem(maximum, 2) == 1)
    assert {:error, %Error{code: :predicate_bound}} = run([["literal", true] | longest], %{}, c)
    assert {:error, %Error{code: :predicate_bound}} = run([], %{}, c)
  end

  defp run(code, values, c), do: PredicateMachine.run(code, values, c.profile)

  defp tree(0, random), do: leaf(random)

  defp tree(depth, random) do
    case pick([:leaf, :not, "all", "any"], random) do
      {:leaf, random} ->
        leaf(random)

      {:not, random} ->
        {child, random} = tree(depth - 1, random)
        {{:not, child}, random}

      {operation, random} ->
        {count, random} = pick([1, 2, 3], random)
        {children, random} = Enum.map_reduce(1..count, random, fn _, r -> tree(depth - 1, r) end)
        {{operation, children}, random}
    end
  end

  defp leaf(random) do
    case pick(["literal", "eq", "gt", "lt"], random) do
      {"literal", random} ->
        {truth, random} = pick(@truths, random)
        {{:literal, truth}, random}

      {operation, random} ->
        {name, random} = pick(~w(a b), random)
        {expected, random} = pick([1, 2, 3], random)
        {{operation, name, expected}, random}
    end
  end

  defp values(random) do
    Enum.reduce(~w(a b), {%{}, random}, fn name, {values, random} ->
      {value, random} = pick([:missing, :unknown, 1, 2, 3], random)

      case value do
        :missing -> {values, random}
        :unknown -> {Map.put(values, name, :unknown), random}
        number -> {Map.put(values, name, {:known, number}), random}
      end
    end)
  end

  defp code({:literal, truth}), do: [["literal", truth]]
  defp code({:not, child}), do: Enum.concat(code(child), [["not"]])

  defp code({operation, children}),
    do: Enum.concat(Enum.flat_map(children, &code/1), [[operation, length(children)]])

  defp code({operation, name, expected}), do: [[operation, name, expected]]

  defp evaluate({:literal, truth}, _), do: truth

  defp evaluate({:not, child}, values) do
    case evaluate(child, values) do
      "unknown" -> "unknown"
      truth -> not truth
    end
  end

  # Ordered from false to true, "all" is the lowest value and "any" the highest.
  defp evaluate({operation, children}, values) do
    order = %{false => 0, "unknown" => 1, true => 2}
    truths = Enum.map(children, &evaluate(&1, values))

    if operation == "all",
      do: Enum.min_by(truths, &order[&1]),
      else: Enum.max_by(truths, &order[&1])
  end

  defp evaluate({operation, name, expected}, values) do
    case {operation, values[name]} do
      {_, unknown} when unknown in [nil, :unknown] -> "unknown"
      {"eq", {:known, value}} -> value == expected
      {"gt", {:known, value}} -> value > expected
      {"lt", {:known, value}} -> value < expected
    end
  end

  defp pick(choices, random) do
    {index, random} = :rand.uniform_s(length(choices), random)
    {Enum.at(choices, index - 1), random}
  end
end
