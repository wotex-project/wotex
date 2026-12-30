defmodule Wotex.JSON.Limits do
  @moduledoc """
  The limits for reading JSON.

  Give them as options to functions such as `Wotex.ThingDescription.parse/2`.

  | Option | Default | Limits |
  | --- | --- | --- |
  | `:max_bytes` | 1 MiB | The size of the JSON. For a map: all texts together |
  | `:max_depth` | 64 | Objects and arrays inside each other. The outer one counts as one |
  | `:max_nodes` | 100,000 | All values together, with objects and arrays |
  | `:max_string_bytes` | 256 KiB | One text or key |
  | `:max_collection_size` | 10,000 | The items in one object or array |

  `:max_string_bytes` counts UTF-8 bytes between the quotation marks in source JSON,
  including the bytes used to spell escapes. In a native value it counts the
  actual UTF-8 bytes of each string and key.

  A limit must be a whole number above zero. Otherwise the error is `invalid_limit`, or `invalid_options` if the options are not
  a keyword list.
  """

  alias Wotex.Error

  @keys [:max_bytes, :max_depth, :max_nodes, :max_string_bytes, :max_collection_size]

  @type t :: %__MODULE__{
          max_bytes: pos_integer(),
          max_depth: pos_integer(),
          max_nodes: pos_integer(),
          max_string_bytes: pos_integer(),
          max_collection_size: pos_integer()
        }

  defstruct max_bytes: 1_048_576,
            max_depth: 64,
            max_nodes: 100_000,
            max_string_bytes: 262_144,
            max_collection_size: 10_000

  @doc "Builds limits from keyword options, rejecting any non-positive or non-integer value."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(opts) when is_list(opts) do
    if Keyword.keyword?(opts), do: build(opts), else: invalid_options()
  end

  def new(_), do: invalid_options()

  defp build(opts) do
    Enum.reduce_while(@keys, {:ok, %__MODULE__{}}, fn key, {:ok, limits} ->
      case Keyword.fetch(opts, key) do
        :error ->
          {:cont, {:ok, limits}}

        {:ok, value} when is_integer(value) and value > 0 ->
          {:cont, {:ok, Map.put(limits, key, value)}}

        {:ok, value} ->
          {:halt,
           {:error,
            Error.new(:invalid_limit, :value, "limit options must be positive integers", "/", %{
              option: key,
              value: inspect(value, limit: 10, printable_limit: 40)
            })}}
      end
    end)
  end

  defp invalid_options do
    {:error, Error.new(:invalid_options, :value, "options must be a keyword list")}
  end
end
