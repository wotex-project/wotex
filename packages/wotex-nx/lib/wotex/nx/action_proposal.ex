defmodule Wotex.Nx.ActionProposal do
  @moduledoc """
  A suggestion from a model to invoke an Action.

  `Wotex.Nx.Decoder` creates it from model output. It has your ID, the Thing and Action, the
  input and the time.

  A model can be wrong. Before you invoke the Action, check that the input is safe, the
  observations are still current and the Action is allowed. Record separately what you did and
  what happened.
  """

  @typedoc "A caller-identified, timestamped Action proposal and its inert input value."
  @opaque t :: %__MODULE__{
            id: String.t(),
            thing_id: String.t(),
            action_name: String.t(),
            input: term(),
            proposed_at: integer(),
            metadata: map()
          }

  @enforce_keys [:id, :thing_id, :action_name, :input, :proposed_at, :metadata]
  defstruct @enforce_keys

  @doc "Returns the action proposal fields as a plain map; a read-only view, not an admission boundary."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = value), do: Map.from_struct(value)
end
