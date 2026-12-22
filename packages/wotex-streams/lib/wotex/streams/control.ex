defmodule Wotex.Streams.Control do
  @moduledoc """
  Checks a control message, such as open, start or renew.

  Only `renew` has a value: the length of the new lease. All others have an empty object.
  """
  alias Wotex.Streams.Schema

  @doc "Checks request identity, deadline and operation parameters."
  @spec new(term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, limits), do: Schema.validate("control", value, limits)
end
