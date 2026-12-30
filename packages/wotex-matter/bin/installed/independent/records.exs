defmodule InstalledBridge.Records do
  @moduledoc false

  @cases JSON.decode!(File.read!(Path.join(__DIR__, "cases.json")))
  @uint32 0xFFFF_FFFF

  @doc "Returns only the reviewed finite sequences."
  @spec plan!(String.t()) :: list()
  def plan!(name), do: Map.fetch!(@cases, name)

  @doc "One bounded, canonical record per command. Rejects duplicate keys and late replies."
  @spec accept!(binary(), map(), list(), map()) :: map()
  def accept!(line, ticket, [_, _, status, expected | _], versions)
      when byte_size(line) <= 4_096 do
    %{
      "case" => id,
      "controller" => who,
      "generation" => generation,
      "ordinal" => ordinal,
      "step" => step
    } = ticket

    true =
      id in Map.keys(@cases) and who in ["a", "b"] and generation in 1..@uint32 and
        ordinal in 1..256

    %{"observation" => observed, "outcome" => ^status} = record = JSON.decode!(line)
    true = record === Map.merge(ticket, %{"observation" => observed, "outcome" => status})
    true = line == JSON.encode!(record)
    true = is_list(observed) and length(observed) == length(expected)
    true = is_binary(step)
    [^who, ^step, ^status, ^expected | _] = Enum.fetch!(plan!(id), ordinal - 1)
    Enum.zip(expected, observed) |> Enum.reduce(versions, &compare!/2)
  end

  defp compare!({"boolean", value}, state) when is_boolean(value), do: state

  defp compare!({"=" <> key, version}, state) when version in 0..@uint32,
    do: Map.put(state, key, version)

  defp compare!({"!" <> key, version}, state) when version in 0..@uint32 do
    previous = Map.fetch!(state, key)
    true = previous != version
    Map.merge(state, %{"latest" => version, "previous" => previous})
  end

  defp compare!({key, value}, state) when is_binary(key) do
    ^value = Map.fetch!(state, key)
    state
  end

  defp compare!({value, value}, state), do: state
end
