defmodule Wotex.Runtime.Implementation.Descriptor do
  @moduledoc """
  Describes an implementation: what it is and what it needs.

  The description usually comes from the publisher, so reading it does not install, trust or
  start anything. All members are required. Only `extensions` may have members of your own, with
  a prefix.

  Its SHA-256 is calculated from the standard JSON form (RFC 8785, only whole numbers), so the
  order of the members does not matter.
  """
  alias Wotex.Runtime.Implementation.{Error, JSON, Record}
  @type t :: %__MODULE__{value: map(), sha256: String.t()}
  defstruct [:value, :sha256]

  @doc "Parses a closed descriptor, rejecting duplicates and over-bound allocation."
  @spec decode(term()) :: {:ok, t()} | {:error, Error.t()}
  def decode(input) do
    with {:ok, value} <- JSON.decode(input),
         :ok <- schema(value),
         {:ok, descriptor} <- Record.new(__MODULE__, value) do
      {:ok, descriptor}
    else
      {:error, %Error{} = error} -> {:error, %{error | phase: :parse}}
      {:error, code} -> {:error, Error.new(code, :parse, %{})}
    end
  end

  @doc "Returns the complete map after revalidating grammar and identity."
  @spec to_map(term()) :: map() | {:error, Error.t()}
  def to_map(descriptor) do
    case Record.validate(descriptor, __MODULE__) do
      {:ok, value} -> value
      {:error, _} = error -> error
    end
  end

  defp schema(%{"schema" => "wotex.implementation@1"}), do: :ok
  defp schema(%{"schema" => _}), do: {:error, :unsupported_schema}
  defp schema(_), do: {:error, :invalid_descriptor}
end
