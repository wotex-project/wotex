defmodule WotexLabWorkbench.ThingProperties do
  @moduledoc "Admitted Property controls for the room's reference Things."

  alias Wotex.Form

  @primary %{"thermostat" => "temperature", "meter" => "power", "actuator" => "target"}

  @doc "Returns the Property represented on a reference Thing's canvas node."
  @spec primary(map()) :: String.t() | nil
  def primary(thing), do: @primary[thing.key]

  @doc "Returns bounded Property rows; inert entries never receive operation controls."
  @spec rows(map()) :: [map()]
  def rows(thing) do
    Enum.map(properties(thing), fn {name, property} ->
      row(name, property, Map.get(thing, :consumable))
    end)
  end

  @doc "Returns visible declarations matching a host predicate and admitting a Property read."
  @spec readable(map(), (String.t(), map() -> boolean())) :: [{String.t(), map()}]
  def readable(%{consumable: true} = thing, matches?) do
    for {name, property} <- properties(thing),
        matches?.(name, property),
        readable?(operations(property)),
        do: {name, property}
  end

  def readable(_, _), do: []

  @doc "Looks up a Property within the same ordered limit as the inspector."
  @spec find(map(), String.t() | nil) :: map() | nil
  def find(thing, name) when is_binary(name) do
    case List.keyfind(properties(thing), name, 0) do
      {^name, property} -> row(name, property, Map.get(thing, :consumable))
      _ -> nil
    end
  end

  def find(_, _), do: nil

  @doc "Returns only operations available for the node's represented Property."
  @spec operations_for_node(map()) :: [String.t()]
  def operations_for_node(thing) do
    case find(thing, primary(thing)) do
      nil ->
        []

      row ->
        for {operation, true} <- [{"read", row.readable}, {"observe", row.observable}],
            do: operation
    end
  end

  defp properties(thing) do
    (get_in(thing, [:document, "properties"]) || %{})
    |> Enum.sort_by(&elem(&1, 0))
    |> Enum.take(32)
  end

  defp row(name, property, consumable) do
    operations = if consumable == true, do: operations(property), else: []

    %{
      name: name,
      unit: unit(property["unit"]),
      readable: readable?(operations),
      observable:
        property["observable"] == true and
          "observeproperty" in operations and "unobserveproperty" in operations
    }
  end

  defp readable?(operations), do: "readproperty" in operations

  defp operations(property) do
    property
    |> Map.get("forms", [])
    |> Enum.flat_map(fn form ->
      case Form.new(form, for: :property) do
        {:ok, form} ->
          Form.operations(form,
            for: :property,
            read_only: property["readOnly"] == true,
            write_only: property["writeOnly"] == true
          )

        _ ->
          []
      end
    end)
  end

  defp unit("Cel"), do: "°C"
  defp unit(value) when is_binary(value), do: value
  defp unit(_), do: ""
end
