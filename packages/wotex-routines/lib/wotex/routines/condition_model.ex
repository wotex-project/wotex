defmodule Wotex.Routines.ConditionModel do
  @moduledoc false

  @fresh ["fresh", 0, "none"]
  @truths ~w(met unmet unknown)
  @live [
    ["proposed", 1, "met"],
    ["blocked", 0, "unmet"],
    ["blocked", 0, "unknown"],
    ["blocked", 1, "unmet"],
    ["blocked", 1, "unknown"]
  ]

  @doc false
  @spec supported?(map(), map(), String.t()) :: boolean()
  def supported?(%{"condition" => [[op, name, threshold]]}, context, output)
      when op in ~w(eq gt lt) and is_integer(threshold) and name != output do
    binding = context["bindings"][name]

    Enum.any?(context["bases"], fn basis ->
      unit = basis["value"]["unit"]

      binding["basis"] === Map.take(basis, ~w(id version semantic_digest)) and
        basis["affordance"]["operation"] == "readproperty" and
        basis["value"]["type"] == "integer" and
        is_map(unit) and unit["min"] < threshold and threshold < unit["max"]
    end)
  end

  def supported?(_, _, _), do: false

  @doc false
  @spec bytes(boolean()) :: binary()
  def bytes(value) do
    """
    mod ROUTINE-CONDITION-PREFIX is
      protecting NAT .
      protecting BOOL .
      sorts Phase Observation State .
      ops fresh proposed blocked cancelled : -> Phase [ctor] .
      ops none met unmet unknown : -> Observation [ctor] .
      op state : Phase Nat Observation -> State [ctor] .
      op requested : -> Bool .
      eq requested = #{value} .
    #{Enum.map_join(transitions(), "\n", &rule/1)}
    endm
    """
  end

  @doc false
  @spec relation() :: MapSet.t()
  def relation, do: MapSet.new(transitions())

  # Only the three classified observations enter Maude. The Program and
  # binding retain the exact operator, installed unit and comparison value.
  defp transitions do
    first = observations(@fresh, ["manual"])

    live =
      Enum.flat_map(@live, fn [_, count, _] = from ->
        [{"cancel", from, ["cancelled", count, "none"]} | observations(from, ~w(manual resume))]
      end)

    stopped =
      for count <- [0, 1], event <- ~w(manual resume cancel) do
        final = ["cancelled", count, "none"]
        {event, final, final}
      end

    first ++ live ++ stopped
  end

  defp observations([_, count, _] = from, kinds) do
    for kind <- kinds, truth <- @truths do
      to = if truth == "met", do: ["proposed", 1, "met"], else: ["blocked", count, truth]
      {kind <> "-" <> truth, from, to}
    end
  end

  defp rule({label, from, to}),
    do: "  rl [#{label}] : state(#{Enum.join(from, ",")}) => state(#{Enum.join(to, ",")}) ."
end
