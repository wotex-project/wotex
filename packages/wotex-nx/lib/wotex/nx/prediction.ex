defmodule Wotex.Nx.Prediction do
  @moduledoc """
  A value that a model expects for a Property or Event.

  `produced_at` is when it was made and `target_at` is the moment that it is about. Both are your
  own whole numbers, in the unit that you use everywhere.

  `Wotex.Nx.Decoder` creates it. It says what a model expects, not what a Thing reported. Do not
  store it as if it were measured.
  """

  @typedoc "A timestamped numerical prediction that has no canonical-state authority."
  @opaque t :: %__MODULE__{
            id: String.t(),
            thing_id: String.t(),
            affordance_type: :property | :event,
            affordance_name: String.t(),
            value: term(),
            produced_at: integer(),
            target_at: integer(),
            unit: String.t() | nil,
            metadata: map()
          }

  @enforce_keys [
    :id,
    :thing_id,
    :affordance_type,
    :affordance_name,
    :value,
    :produced_at,
    :target_at,
    :unit,
    :metadata
  ]
  defstruct @enforce_keys

  @doc "Returns the prediction fields as a plain map; a read-only view, not an admission boundary."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = value), do: Map.from_struct(value)
end
