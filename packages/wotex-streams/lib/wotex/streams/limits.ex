defmodule Wotex.Streams.Limits do
  @moduledoc """
  Limits for memory, size and time.

  All are required, because the right size depends on the stream. The highest values are in the JSON Schema of
  this package.
  """
  alias Wotex.Streams.Schema

  @doc "Validates all ceilings, guard intervals and original retention capacity."
  @spec new(term()) :: {:ok, map()} | {:error, map()}
  def new(value) do
    if Schema.valid_limits?(value), do: {:ok, value}, else: Schema.error("invalid_input")
  end
end
