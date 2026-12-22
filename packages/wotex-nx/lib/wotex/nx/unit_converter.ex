defmodule Wotex.Nx.UnitConverter do
  @moduledoc """
  Converts a value to the unit that a feature needs.

  This package does not convert units by itself. Implement this behaviour and give it to the
  encoder. It is called only if the units are different, with the value, both units, the
  DataSchema and your configuration.

  Return `{:ok, value}` or `{:error, reason}`. The new value is checked again. An error becomes
  `:unit_conversion_failed`. There is no time limit, and an exception is not caught.
  """

  alias Wotex.DataSchema

  @doc """
  Converts a value between two explicitly named units.

  Return `{:ok, value}` for a converted DataSchema-compatible value or
  `{:error, reason}` when the conversion is unavailable. Do not perform Thing
  Actions or mutate canonical state from this callback.
  """
  @callback convert(term(), String.t(), String.t(), DataSchema.t(), term()) ::
              {:ok, term()} | {:error, term()}
end
