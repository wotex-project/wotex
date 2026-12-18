defmodule Wotex.Streams.Descriptor do
  @moduledoc "Checks inert stream identities, exact references and ordered track declarations."

  alias Wotex.Streams.Schema

  @doc "Returns a validated descriptor without opening or resolving its custody reference."
  @spec new(term(), term()) :: {:ok, map()} | {:error, Wotex.Streams.error()}
  def new(value, limits), do: Schema.validate("descriptor", value, limits)
end
