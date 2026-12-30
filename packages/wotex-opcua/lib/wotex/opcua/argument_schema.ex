defmodule Wotex.OPCUA.ArgumentSchema do
  @moduledoc false

  @doc "Checks a named Method argument object after the wire types and TD have been validated."
  @spec matches?(term(), map() | nil) :: boolean()
  def matches?(value, nil), do: is_nil(value)

  def matches?(value, schema) do
    type?(value, schema["type"]) and
      Map.get(schema, "const", value) == value and
      member?(value, schema["enum"]) and
      constraints?(value, schema) and
      alternative?(value, schema["oneOf"])
  end

  defp type?(_, nil), do: true
  defp type?(value, "object"), do: is_map(value)
  defp type?(value, "boolean"), do: is_boolean(value)
  defp type?(value, "integer"), do: is_integer(value)
  defp type?(value, "number"), do: is_number(value)
  defp type?(_, _), do: false

  defp member?(_, nil), do: true
  defp member?(value, allowed), do: Enum.any?(allowed, &(&1 == value))

  defp alternative?(_, nil), do: true
  defp alternative?(value, choices), do: Enum.count_until(choices, &matches?(value, &1), 2) == 1

  defp constraints?(object, schema) when is_map(object) do
    properties = Map.get(schema, "properties", %{})

    Enum.all?(Map.get(schema, "required", []), &Map.has_key?(object, &1)) and
      Enum.all?(object, fn {name, field} ->
        case Map.fetch(properties, name) do
          {:ok, property} -> matches?(field, property)
          :error -> true
        end
      end)
  end

  defp constraints?(number, schema) when is_number(number) do
    number >= Map.get(schema, "minimum", number) and
      number <= Map.get(schema, "maximum", number) and
      (is_nil(schema["exclusiveMinimum"]) or number > schema["exclusiveMinimum"]) and
      (is_nil(schema["exclusiveMaximum"]) or number < schema["exclusiveMaximum"]) and
      multiple?(number, schema["multipleOf"])
  end

  defp constraints?(value, _), do: is_boolean(value)

  defp multiple?(_, nil), do: true
  defp multiple?(_, step) when step <= 0, do: false
  defp multiple?(value, step) when is_integer(value) and is_integer(step), do: rem(value, step) == 0

  defp multiple?(value, step) do
    {v, x} = decimal(value)
    {s, y} = decimal(step)
    rem(v * Integer.pow(10, max(x - y, 0)), s * Integer.pow(10, max(y - x, 0))) == 0
  end

  # The shortest decimal that round-trips to the Variant avoids binary
  # remainder error. Its exponent is bounded by the binary64 representation.
  defp decimal(integer) when is_integer(integer), do: {integer, 0}

  defp decimal(float) do
    [significand | exponent] = :binary.split(Float.to_string(float), "e")
    [whole, fraction] = :binary.split(significand, ".")
    power = if exponent == [], do: 0, else: String.to_integer(hd(exponent))
    {String.to_integer(whole <> fraction), power - byte_size(fraction)}
  end
end
