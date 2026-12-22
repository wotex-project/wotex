Code.require_file("../../support/continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.EdgeWalkTest do
  @moduledoc false

  # The engine decides whether a report triggers a routine, and Transition checks
  # that decision with separate code. Random report sequences compare the two:
  # the checker must accept every engine result and refuse every altered one.

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Transition}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  @walks 12
  @steps 40

  @profiles [
    rising: {"rising", %{"enter" => 2500, "exit" => 1500}, [1000, 1500, 2000, 2500, 3000]},
    falling: {"falling", %{"enter" => 1500, "exit" => 2500}, [1000, 1500, 2000, 2500, 3000]},
    boolean_rising: {"rising", nil, [true, false]},
    boolean_falling: {"falling", nil, [true, false]}
  ]

  for {name, _} <- @profiles do
    test "#{name}: the checker accepts each engine result and refuses each altered edge" do
      {direction, hysteresis, values} = @profiles[unquote(name)]
      base = program(direction, hysteresis)

      seen =
        for seed <- 1..@walks, reduce: MapSet.new() do
          seen -> MapSet.union(seen, walk(base, values, seed))
        end

      # A walk that never fires or never starts debouncing would prove little.
      assert MapSet.subset?(MapSet.new([:fired, :candidate, :cooldown, :lost, :refused]), seen)
    end
  end

  test "a report at the exact end of the cooldown starts debouncing again" do
    base = program("rising", %{"enter" => 2500, "exit" => 1500})
    reports = [{1_000, 1000}, {1_100, 3000}, {1_200, 3000}, {1_300, 1000}, {1_400, 3000}]

    edges =
      reports
      |> Enum.with_index(1)
      |> Enum.scan(nil, fn {{elapsed, value}, sequence}, edge ->
        c = F.sample(base, sequence, elapsed, value)
        {:ok, result} = F.advance(c, nil, edge)
        assert :ok == verify(c, edge, result)
        result["edge"]
      end)

    assert Enum.at(edges, 2)["cooldown_until_ms"] == 1_400
    assert %{"baseline" => false, "candidate_since_ms" => 1_400} = List.last(edges)
  end

  test "the checker refuses a report that reuses an accepted id with different content" do
    base = program("rising", %{"enter" => 2500, "exit" => 1500})
    accepted = F.sample(base, 1, 1_000, 1000)
    {:ok, %{"edge" => edge}} = F.advance(accepted, nil, nil)

    repeated = F.sample(base, 1, 1_000, 1000)
    {:ok, result} = F.advance(repeated, nil, edge)
    assert :ok == verify(repeated, edge, result)

    conflicting = F.sample(base, 1, 1_000, 3000)
    assert {:error, %Error{}} = F.advance(conflicting, nil, edge)
    claimed = put_in(result, ["basis", "snapshot"], conflicting.snapshot)

    assert {:error, %Error{code: :invalid_transition, path: "/edge/last_fact_digest"}} =
             verify(conflicting, edge, claimed)
  end

  defp walk(base, values, seed) do
    random = :rand.seed_s(:exsss, {seed, 17, 29})
    start = %{edge: nil, sequence: 1, elapsed: 1_000, random: random, seen: MapSet.new()}

    Enum.reduce(1..@steps, start, fn step, state ->
      {state, c} = next(state, base, values)

      case F.advance(c, nil, state.edge) do
        {:ok, result} ->
          context = "seed #{seed}, step #{step}"
          assert :ok == verify(c, state.edge, result), context
          random = refuses_alteration(c, state.edge, result, context, state.random)
          %{state | edge: result["edge"], seen: observe(state.seen, result), random: random}

        {:error, %Error{}} ->
          %{state | seen: MapSet.put(state.seen, :refused)}
      end
    end).seen
  end

  defp next(state, base, values) do
    {elapsed, random} = pick([-50, 0, 50, 50, 100, 100, 150, 200], state.random)
    {advance, random} = pick([1, 1, 1, 1, 1, 1, 0, -1], random)
    {value, random} = pick(values, random)
    {disturbance, random} = pick([:none, :none, :none, :none, :none, :late, :lost, :clock], random)

    state = %{
      state
      | elapsed: max(state.elapsed + elapsed, 1),
        sequence: max(state.sequence + advance, 1),
        random: random
    }

    {state, disturb(F.sample(base, state.sequence, state.elapsed, value), disturbance)}
  end

  defp disturb(c, :none), do: c

  # A newer report whose receipt time is older than the previous one.
  defp disturb(c, :late),
    do: update_in(c, [:snapshot, "facts", "sensor", "receipt_ms"], &max(&1 - 120, 0))

  defp disturb(c, :lost),
    do: put_in(c, [:snapshot, "facts", "sensor", "continuity"], "lost")

  defp disturb(c, :clock), do: %{c | time: %{c.time | "clock_generation" => "clock:replaced"}}

  defp observe(seen, %{"edge" => edge, "run" => run}) do
    [
      {:fired, run != nil},
      {:candidate, edge["candidate_since_ms"] != nil},
      {:cooldown, edge["cooldown_until_ms"] > 0},
      {:lost, edge["baseline"] == nil}
    ]
    |> Enum.filter(&elem(&1, 1))
    |> MapSet.new(&elem(&1, 0))
    |> MapSet.union(seen)
  end

  # One field per step keeps the walk fast; across the walks every field is altered.
  defp refuses_alteration(c, edge, result, context, random) do
    {field, random} = pick(Map.keys(result["edge"]), random)
    forged = update_in(result, ["edge", field], &alter/1)

    assert {:error, %Error{}} = verify(c, edge, forged), "#{context}: accepted a changed #{field}"
    random
  end

  defp alter(value) when is_integer(value), do: value + 1
  defp alter(value) when is_binary(value), do: value <> "x"
  defp alter(value) when is_boolean(value), do: not value
  defp alter(value) when is_map(value), do: Map.put(value, "source_id", "forged")
  defp alter(nil), do: 1

  defp verify(c, edge, result) do
    prior = %{"original" => nil, "busy" => nil, "edge" => edge}
    Transition.verify(c.program, c.event, c.snapshot, c.time, prior, result, c.profile, c.limits)
  end

  defp program(direction, hysteresis) do
    c = F.fixture(sensor: true)
    c = if hysteresis, do: c, else: boolean_sensor(c)

    F.compile(c, %{
      "trigger" => %{
        "kind" => "edge",
        "binding" => "sensor",
        "direction" => direction,
        "debounce_ms" => 100,
        "cooldown_ms" => 200,
        "hysteresis" => hysteresis
      }
    })
  end

  defp boolean_sensor(c) do
    basis = Enum.at(c.corpus["bases"], 1)
    [actuator, _] = c.context["bases"]

    fact =
      Map.merge(c.corpus["fact"], %{
        "unit" => basis["value"]["unit"],
        "profile_digest" => basis["semantic_digest"],
        "affordance_type" => basis["affordance"]["type"],
        "affordance_name" => basis["affordance"]["name"]
      })

    context =
      c.context
      |> Map.merge(%{"registry" => c.corpus["registry"], "bases" => [actuator, basis]})
      |> put_in(["bindings", "sensor", "basis"], Map.take(basis, ~w(id version semantic_digest)))

    %{c | context: context, corpus: %{c.corpus | "fact" => fact}}
  end

  defp pick(options, random) do
    {index, random} = :rand.uniform_s(length(options), random)
    {Enum.at(options, index - 1), random}
  end
end
