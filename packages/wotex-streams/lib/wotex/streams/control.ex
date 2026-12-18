defmodule Wotex.Streams.Control do
  @moduledoc """
  Validates originals before session admission. Protocol controls in this
  edition accept only an empty object. Only renew carries a lease length.
  """
  alias Wotex.Streams.Schema

  @doc "Checks request identity, deadline and operation parameters."
  @spec new(term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, limits), do: Schema.validate("control", value, limits)
end
