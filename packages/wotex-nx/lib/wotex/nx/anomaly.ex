defmodule Wotex.Nx.Anomaly do
  @moduledoc """
  Says whether a model score is unusual.

  `Wotex.Nx.Decoder` compares the score with the threshold of the `Wotex.Nx.OutputSchema`. You
  choose whether the threshold is an upper or lower one and whether the value itself counts.
  The score, threshold and rule are kept next to `anomalous?`, so you can see why.

  This is the opinion of a model, not an Event of the Thing.
  """

  @typedoc "An auditable anomaly score and the explicit rule used to classify it."
  @opaque t :: %__MODULE__{
            id: String.t(),
            thing_id: String.t(),
            affordance_type: :property | :event,
            affordance_name: String.t(),
            score: number(),
            anomalous?: boolean(),
            threshold: number(),
            rule: :above | :at_or_above | :below | :at_or_below,
            produced_at: integer(),
            metadata: map()
          }

  @enforce_keys [
    :id,
    :thing_id,
    :affordance_type,
    :affordance_name,
    :score,
    :anomalous?,
    :threshold,
    :rule,
    :produced_at,
    :metadata
  ]
  defstruct @enforce_keys

  @doc "Returns the anomaly fields as a plain map; a read-only view, not an admission boundary."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = value), do: Map.from_struct(value)
end
