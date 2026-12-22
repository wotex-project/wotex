defmodule Wotex.Runtime.Implementation.Registration do
  @moduledoc """
  Says that an implementation is installed here, where it was tested and its limits.

  You create this. It never comes from the description of the publisher.
  """
  alias Wotex.Runtime.Implementation.{Error, Record}
  @type t :: %__MODULE__{value: map(), sha256: String.t()}
  defstruct [:value, :sha256]

  @doc "Checks the map and calculates its SHA-256."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(value), do: Record.new(__MODULE__, value)
end
