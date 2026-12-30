defmodule Wotex.Nx.Dtype do
  @moduledoc false

  @doc "Checks every integer against the exact range of a signed or unsigned dtype."
  @spec fits_integer?(term(), Nx.Type.t()) :: boolean()
  def fits_integer?(value, {class, bits}) when class in [:s, :u] do
    minimum = if class == :s, do: -Bitwise.bsl(1, bits - 1), else: 0
    maximum = minimum + Bitwise.bsl(1, bits) - 1
    within?(value, minimum, maximum)
  end

  defp within?(values, minimum, maximum) when is_list(values),
    do: Enum.all?(values, &within?(&1, minimum, maximum))

  defp within?(value, minimum, maximum),
    do: is_integer(value) and value >= minimum and value <= maximum

  # Nx 0.13.1 retains the exponent of binary16 for f8 and binary32 for
  # bf16. Check the rounded exponent before allocating any tensors.
  @doc "Checks that each scalar stays finite when converted to the given dtype."
  @spec finite?(term(), Nx.Type.t()) :: boolean()
  def finite?(values, dtype) when is_list(values),
    do: Enum.all?(values, &finite?(&1, dtype))

  def finite?(value, {class, _}) when class in [:s, :u], do: is_integer(value)

  def finite?(value, dtype) when is_integer(value) do
    finite?(value * 1.0, dtype)
  rescue
    ArithmeticError -> false
  end

  def finite?(value, {:f, 64}) when is_float(value), do: true

  def finite?(value, dtype) when is_float(value) and dtype in [{:f, 32}, {:bf, 16}],
    do: match?(<<_::float-32>>, <<value::float-32>>)

  def finite?(value, dtype) when is_float(value) and dtype in [{:f, 16}, {:f, 8}],
    do: match?(<<_::float-16>>, <<value::float-16>>)

  def finite?(_, _), do: false
end
