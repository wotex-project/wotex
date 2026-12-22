defmodule Wotex.Routines.Limits do
  @moduledoc """
  Sets how large values may be.

  Every function of this package needs limits. There are no defaults, because the right size
  depends on your computer. Create them with `new/1`; all six are required.

  | Member | Limits | Highest |
  | --- | --- | ---: |
  | `"max_bytes"` | The JSON of a value | 67,108,864 |
  | `"max_depth"` | How deep it is nested | 64 |
  | `"max_nodes"` | Values, including nested ones | 2,000,000 |
  | `"max_string_bytes"` | One text | 65,536 |
  | `"max_collection_size"` | Members of one map or list | 8,192 |
  | `"max_integer"` | A number, positive or negative | 9,223,372,036,854,775,807 |

  If one is missing or too high, the error is `:invalid_limits`.

  Results contain copies of their inputs, and every copy counts. If you get a limit error for
  a result, the inputs may be small enough on their own. Nothing is ever cut off to make it
  fit.

  How many steps, runs and waiting Actions there can be is set in `Wotex.Routines.Profile`.
  """

  alias Wotex.Routines.Error

  @ceilings %{
    "max_bytes" => 67_108_864,
    "max_depth" => 64,
    "max_nodes" => 2_000_000,
    "max_string_bytes" => 65_536,
    "max_collection_size" => 8192,
    "max_integer" => 9_223_372_036_854_775_807
  }
  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: %{String.t() => pos_integer()}}

  @doc "Validates every selected limit against the closed profile ceiling."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(%__MODULE__{data: data} = value) when map_size(value) == 2, do: new(data)

  def new(data) when is_map(data) and not is_struct(data) and map_size(data) == 6 do
    if Enum.sort(Map.keys(data)) == Enum.sort(Map.keys(@ceilings)) and
         Enum.all?(@ceilings, fn {key, ceiling} ->
           is_integer(data[key]) and data[key] > 0 and data[key] <= ceiling
         end) do
      {:ok, %__MODULE__{data: data}}
    else
      Error.refusal(:invalid_limits)
    end
  end

  def new(_), do: Error.refusal(:invalid_limits)

  @doc "Revalidates the selected limits and returns their data."
  @spec to_map(term()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(value) do
    with {:ok, value} <- new(value), do: {:ok, value.data}
  end
end
