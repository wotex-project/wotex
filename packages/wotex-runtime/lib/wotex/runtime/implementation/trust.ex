defmodule Wotex.Runtime.Implementation.Trust do
  @moduledoc """
  Says why you trust an implementation: you chose this exact version, or a check of an update passed.

  You create this. Information from the publisher is no reason for trust by itself.
  """
  alias Wotex.Runtime.Implementation.{Error, Record}
  @type t :: %__MODULE__{value: map(), sha256: String.t()}
  defstruct [:value, :sha256]

  @doc "Checks the map and calculates its SHA-256."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(value), do: Record.new(__MODULE__, value)
end
