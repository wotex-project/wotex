defmodule Wotex.Nx.Row do
  @moduledoc """
  The observations that belong to one time step.

  For each feature name, there is an observation or `nil`. The encoder decides what to do with
  `nil`, following the `Wotex.Nx.Feature`. The row also keeps the IDs of its observations.

  `Wotex.Nx.Window` creates rows. Make them yourself only if you choose the observations in another
  way.
  """

  alias Wotex.Nx.{Error, Observation}

  @typedoc "A timestamp, feature-keyed observations, and their source identifiers."
  @opaque t :: %__MODULE__{
            timestamp: integer(),
            observations: %{String.t() => Observation.t() | nil},
            provenance: %{String.t() => String.t() | nil}
          }

  @enforce_keys [:timestamp, :observations, :provenance]
  defstruct @enforce_keys

  @doc """
  Builds a row from an integer timestamp and feature-name keyed observations.

  Values must be `Wotex.Nx.Observation` structs or `nil`. The constructor
  derives the provenance map from observation IDs and rejects all other values.
  """
  @spec new(integer(), map()) :: {:ok, t()} | {:error, Error.t()}
  def new(timestamp, observations)
      when is_integer(timestamp) and is_map(observations) and
             not is_map_key(observations, :__struct__) do
    if Enum.all?(observations, &valid_observation_entry?/1) do
      provenance =
        Map.new(observations, fn
          {name, %Observation{id: id}} -> {name, id}
          {name, nil} -> {name, nil}
        end)

      {:ok, %__MODULE__{timestamp: timestamp, observations: observations, provenance: provenance}}
    else
      {:error,
       Error.new(
         :invalid_row_observations,
         :construction,
         "row observations must map feature names to observations or nil"
       )}
    end
  end

  def new(_, _),
    do:
      {:error,
       Error.new(
         :invalid_row,
         :construction,
         "row requires an integer timestamp and observation map"
       )}

  @doc false
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{timestamp: time, observations: cells, provenance: ids} = row)
      when map_size(row) == length(@enforce_keys) + 1 and is_integer(time) and
             not is_map_key(cells, :__struct__) and map_size(cells) == map_size(ids) do
    Enum.all?(cells, fn {name, value} = entry ->
      valid_observation_entry?(entry) and Map.fetch(ids, name) == {:ok, value && value.id}
    end)
  end

  def valid?(_), do: false

  defp valid_observation_entry?({name, %Observation{} = observation}) when is_binary(name),
    do: Observation.valid?(observation)

  defp valid_observation_entry?({name, nil}) when is_binary(name), do: true
  defp valid_observation_entry?(_), do: false
end
