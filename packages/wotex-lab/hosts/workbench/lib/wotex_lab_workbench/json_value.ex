defmodule WotexLabWorkbench.JsonValue do
  @moduledoc """
  Turns the result of a query into values that JSON has.

      iex> WotexLabWorkbench.JsonValue.from(%{kind: :gauge, stale: false, value: nil})
      %{"kind" => "gauge", "stale" => false, "value" => nil}
  """

  @doc """
  Converts a value and everything in it.

  | Elixir | JSON |
  | --- | --- |
  | Map | Object, with text as keys |
  | List or tuple | Array |
  | `true`, `false` and `nil` | `true`, `false` and `null` |
  | Another atom | Text |
  | `DateTime` | Text in ISO 8601 |

  Everything else stays as it is.
  """
  @spec from(term()) :: term()
  def from(%DateTime{} = value), do: DateTime.to_iso8601(value)
  def from(value) when is_map(value), do: Map.new(value, fn {k, v} -> {key(k), from(v)} end)
  def from(value) when is_list(value), do: Enum.map(value, &from/1)
  def from(value) when is_tuple(value), do: from(Tuple.to_list(value))
  def from(value) when is_boolean(value) or is_nil(value), do: value
  def from(value) when is_atom(value), do: Atom.to_string(value)
  def from(value), do: value

  defp key(key) when is_atom(key), do: Atom.to_string(key)
  defp key(key) when is_binary(key), do: key
  defp key(key), do: inspect(key)
end
