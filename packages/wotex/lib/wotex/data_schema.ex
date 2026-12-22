defmodule Wotex.DataSchema do
  @moduledoc """
  A DataSchema: says what a value looks like, such as its type, unit and limits.

  Make it with `new/2` and get the map with `to_map/1`. Terms that are not known are kept.

  It does not check whether a value fits the schema.

  ## Examples

      iex> {:ok, schema} = Wotex.DataSchema.new(%{"type" => "number", "unit" => "celsius"})
      iex> Wotex.DataSchema.to_map(schema)
      %{"type" => "number", "unit" => "celsius"}
  """

  alias Wotex.Value

  @type t :: %__MODULE__{value: map()}
  @enforce_keys [:value]
  defstruct [:value]

  @doc "Builds a DataSchema value from a JSON-compatible map."
  @spec new(map(), keyword()) :: {:ok, t()} | {:error, Wotex.Error.t()}
  def new(map, opts \\ []), do: Value.build(__MODULE__, map, [], :data_schema, opts)

  @doc "Returns the complete preserved DataSchema map."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = schema), do: Value.to_map(schema)
end
