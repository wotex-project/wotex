defmodule Wotex.Runtime.Implementation.Verification do
  @moduledoc """
  The result of checking the installed files.

  Your own tool does the check. This module only checks that the result has the right form.
  """
  alias Wotex.Runtime.Implementation.{Error, Record}
  @type t :: %__MODULE__{value: map(), sha256: String.t()}
  defstruct [:value, :sha256]

  @doc "Checks the map and calculates its SHA-256."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(value), do: Record.new(__MODULE__, value)
end
