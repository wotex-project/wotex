Code.require_file("../test/support/continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.Check.Truth do
  @moduledoc false

  alias ExMaude.Verification.SearchRun
  alias Wotex.Routines.PredicateMachine
  alias Wotex.Routines.Test.ContinuationFixtures

  @values [true, false, "unknown"]
  @consistent MapSet.new([
                "state(yes,true,true)",
                "state(no,false,false)",
                "state(maybe,false,true)"
              ])

  def run(path) do
    %{profile: profile} = ContinuationFixtures.fixture()

    table = transitions(profile)
    states = search(path, table)
    unless states == @consistent, do: raise("Unexpected states #{inspect(states)}")

    for key <- [{"all", true, "unknown"}, {"any", false, "unknown"}, {"not", "unknown"}] do
      control = search(path, Map.replace!(table, key, false))

      unless MapSet.member?(control, "state(no,false,true)") do
        raise "No false-for-unknown witness for #{inspect(key)}"
      end
    end

    IO.puts("Exhausted three consistent states and detected all three invalid transitions")
  end

  defp transitions(profile) do
    binary =
      for op <- ["all", "any"], a <- @values, b <- @values, into: %{} do
        code = [["literal", a], ["literal", b], [op, 2]]
        {:ok, result} = PredicateMachine.run(code, %{}, profile)
        {{op, a, b}, result}
      end

    for a <- @values, into: binary do
      {:ok, result} = PredicateMachine.run([["literal", a], ["not"]], %{}, profile)
      {{"not", a}, result}
    end
  end

  defp search(path, table) do
    query = %{
      module: "TRUTH-COMPLETIONS",
      initial: "state(maybe, false, true)",
      pattern: "S:State",
      max_depth: :unbounded,
      max_solutions: 13
    }

    # There are only three answers and two independent Boolean answers (3 * 2 * 2).
    # Reject truncation even if the states returned so far look correct.
    {:ok, %{termination: :exhausted_search_space, solutions: solutions}} =
      SearchRun.run(model(table), query,
        maude_path: path,
        timeout: 5000,
        deadline_ms: System.monotonic_time(:millisecond) + 5000,
        max_response_bytes: 65_536
      )

    MapSet.new(solutions, &String.replace(&1.substitution["S:State"], ~r/\s+/, ""))
  end

  defp model(table) do
    equations =
      for {key, value} <- Enum.sort(table), into: "" do
        call =
          case key do
            {"not", a} -> "invert(#{name(a)})"
            {op, a, b} -> "#{op}Step(#{name(a)}, #{name(b)})"
          end

        "eq #{call} = #{name(value)} .\n"
      end

    # A subtree can only produce one of the three consistent triples.
    # Appending each possibility closes the table under arbitrary nesting.
    rules =
      for {op, operator} <- [{"all", "and"}, {"any", "or"}],
          {input, low, high} <- [
            {true, true, true},
            {false, false, false},
            {"unknown", false, true}
          ],
          into: "" do
        """
        rl [#{op}-#{name(input)}] : state(T, L, H) =>
          state(#{op}Step(T, #{name(input)}), L #{operator} #{low}, H #{operator} #{high}) .
        """
      end

    """
    mod TRUTH-COMPLETIONS is
      protecting BOOL .
      sorts Answer State .
      ops yes no maybe : -> Answer [ctor] .
      op state : Answer Bool Bool -> State [ctor] .
      ops allStep anyStep : Answer Answer -> Answer .
      op invert : Answer -> Answer .
      var T : Answer .
      vars L H : Bool .
      #{equations}
      rl [negate] : state(T, L, H) => state(invert(T), not H, not L) .
      #{rules}
    endm
    """
  end

  defp name(true), do: "yes"
  defp name(false), do: "no"
  defp name("unknown"), do: "maybe"
end

[path] = System.argv()
Wotex.Routines.Check.Truth.run(path)
