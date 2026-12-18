defmodule Wotex.Streams.Limits do
  @moduledoc """
  Explicit, finite host and operation budgets. Every field is required.
  The packaged stream schema lists the maximum values for each field.
  """
  alias Wotex.Streams.Schema

  @doc "Validates all ceilings, guard intervals and original retention capacity."
  @spec new(term()) :: {:ok, map()} | {:error, map()}
  def new(value) do
    if Schema.valid_limits?(value), do: {:ok, value}, else: Schema.error("invalid_input")
  end
end
