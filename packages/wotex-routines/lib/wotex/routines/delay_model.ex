defmodule Wotex.Routines.DelayModel do
  @moduledoc false

  @fresh ["fresh", 0, 0]
  @module_name "ROUTINE-DELAY-PREFIX"

  @doc false
  @spec bytes(boolean(), pos_integer(), pos_integer()) :: binary()
  def bytes(value, delay, budget) do
    rules = transitions(delay, budget)

    """
    mod #{@module_name} is
      protecting NAT .
      protecting BOOL .
      sorts Phase State .
      ops fresh waiting proposed expired cancelled changed regressed : -> Phase [ctor] .
      op state : Phase Nat Nat -> State [ctor] .
      op requested : -> Bool .
      eq requested = #{value} .
    #{Enum.map_join(rules, "\n", &rule/1)}
    endm
    """
  end

  @doc false
  @spec profile(pos_integer(), pos_integer()) :: map()
  def profile(delay, budget) do
    # Declare the expected state set independently of the emitted transitions.
    clocks = [0, delay - 1, delay, budget - 1]

    active = [
      ["waiting", 0, 0],
      ["waiting", delay - 1, 0],
      ["proposed", delay, 1],
      ["proposed", budget - 1, 1]
    ]

    stops =
      for phase <- ~w(changed cancelled regressed),
          offset <- clocks,
          phase != "regressed" or offset > 0,
          do: [phase, offset, if(offset < delay, do: 0, else: 1)]

    expired = for at <- [budget, budget + 1], count <- [0, 1], do: ["expired", at, count]

    %{
      module: @module_name,
      initial: "state(fresh, 0, 0)",
      depth: 5,
      solutions: 21,
      transitions: 68,
      states: MapSet.new([@fresh | active ++ stops ++ expired], &state/1)
    }
  end

  @doc false
  @spec relation(pos_integer(), pos_integer()) :: MapSet.t()
  def relation(delay, budget), do: MapSet.new(transitions(delay, budget))

  defp transitions(delay, budget) do
    times = [
      {"start", 0},
      {"early", delay - 1},
      {"due", delay},
      {"last", budget - 1},
      {"deadline", budget},
      {"late", budget + 1}
    ]

    live =
      for {_, at} <- times, at < budget do
        current = sample(at, 0, delay, budget)
        moves(current, times, delay, budget)
      end
      |> List.flatten()

    stopped =
      live
      |> Enum.map(&elem(&1, 2))
      |> Enum.reject(fn [phase, _, _] -> phase in ~w(waiting proposed) end)
      |> Enum.uniq()
      |> Enum.flat_map(fn terminal ->
        [{"resume", terminal, terminal}, {"manual", terminal, terminal}]
      end)

    [{"manual", @fresh, ["waiting", 0, 0]} | live ++ stopped]
  end

  defp moves([_, at, count] = current, times, delay, budget) do
    samples =
      for {label, offset} <- times,
          offset >= at,
          do: {label, current, sample(offset, count, delay, budget)}

    stops = [
      {"manual", current, current},
      {"cancel", current, ["cancelled", at, count]},
      {"epoch", current, ["changed", at, count]},
      {"generation", current, ["changed", at, count]}
    ]

    if at > 0,
      do: [{"back", current, ["regressed", at, count]} | stops ++ samples],
      else: stops ++ samples
  end

  defp sample(at, count, _, budget) when at >= budget, do: ["expired", at, count]
  defp sample(at, _, delay, _) when at < delay, do: ["waiting", at, 0]
  defp sample(at, _, _, _), do: ["proposed", at, 1]

  defp rule({label, from, to}),
    do: "  rl [#{label}] : #{state(from)} => #{state(to)} ."

  defp state(values), do: "state(" <> Enum.join(values, ",") <> ")"
end
