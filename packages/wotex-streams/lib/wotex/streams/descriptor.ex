defmodule Wotex.Streams.Descriptor do
  @moduledoc """
  Describes a stream: its ID, the profile that it uses and its tracks in order.

  `new/2` checks the form. Nothing is opened.
  """

  alias Wotex.Streams.Schema

  @doc "Returns a validated descriptor without opening or resolving its custody reference."
  @spec new(term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, limits), do: Schema.validate("descriptor", value, limits)
end
