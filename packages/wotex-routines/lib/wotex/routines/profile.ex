defmodule Wotex.Routines.Profile do
  @moduledoc """
  Sets how large a routine may be and how long it may run.

  Give `new/1` a map with all twelve members. There are no defaults, so that you choose what your system can handle.

  | Member | Limits | Maximum |
  | --- | --- | ---: |
  | `"source_bytes"` | The text of the routine | 1 MiB |
  | `"source_depth"` | How deep it is nested | 32 |
  | `"expanded_nodes"` | Steps after all calls are filled in | 4,096 |
  | `"predicate_nodes"` | Parts of a condition | 4,096 |
  | `"invocation_depth"` | Calls inside calls | 16 |
  | `"parallel_width"` | Steps at the same time | 64 |
  | `"effects"` | Actions | 1,024 |
  | `"waits"` | Waits | 1,024 |
  | `"active_definitions"` | Active routines | 1,024 |
  | `"active_runs"` | Active runs | 1,024 |
  | `"pending_work"` | Waiting Actions | 1,024 |
  | `"run_ms"` | The time of a run | 7 days |

  All possible paths of a routine count, not only the one that is taken later. `Wotex.Routines.Limits` limits the JSON
  separately.

  The kernel looks at one routine at a time. Your application must check how many are active together.
  """

  alias Wotex.Routines.Error

  @ceilings %{
    "source_bytes" => 1_048_576,
    "source_depth" => 32,
    "expanded_nodes" => 4096,
    "predicate_nodes" => 4096,
    "invocation_depth" => 16,
    "parallel_width" => 64,
    "effects" => 1024,
    "waits" => 1024,
    "active_definitions" => 1024,
    "active_runs" => 1024,
    "pending_work" => 1024,
    "run_ms" => 604_800_000
  }
  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: %{String.t() => pos_integer()}}

  @doc "Validates all explicit selections against the executable profile's closed ceilings."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(%__MODULE__{data: data} = value) when map_size(value) == 2, do: new(data)

  def new(data) when is_map(data) and not is_struct(data) and map_size(data) == 12 do
    if Enum.sort(Map.keys(data)) == Enum.sort(Map.keys(@ceilings)) and
         Enum.all?(@ceilings, fn {key, ceiling} ->
           is_integer(data[key]) and data[key] > 0 and data[key] <= ceiling
         end) do
      {:ok, %__MODULE__{data: data}}
    else
      Error.refusal(:invalid_profile)
    end
  end

  def new(_), do: Error.refusal(:invalid_profile)

  @doc "Revalidates the profile before projecting its selected limits."
  @spec to_map(term()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(profile) do
    with {:ok, profile} <- new(profile), do: {:ok, profile.data}
  end
end
