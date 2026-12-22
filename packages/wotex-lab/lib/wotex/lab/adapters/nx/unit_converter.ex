defmodule Wotex.Lab.Adapters.Nx.UnitConverter do
  @moduledoc """
  Converts temperatures between kelvin (`K`) and degrees Celsius (`Cel`).

  Anything else gives `{:error, :unsupported_conversion}`. For other units, write your own `Wotex.Nx.UnitConverter`.
  """

  @behaviour Wotex.Nx.UnitConverter

  @doc "Converts a numeric temperature with empty reference configuration."
  @impl Wotex.Nx.UnitConverter
  @spec convert(term(), String.t(), String.t(), Wotex.DataSchema.t(), term()) ::
          {:ok, number()} | {:error, :unsupported_conversion}
  def convert(value, "K", "Cel", %Wotex.DataSchema{}, []) when is_number(value),
    do: {:ok, value - 273.15}

  def convert(value, "Cel", "K", %Wotex.DataSchema{}, []) when is_number(value),
    do: {:ok, value + 273.15}

  def convert(_, _, _, _, _),
    do: {:error, :unsupported_conversion}
end
