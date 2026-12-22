defmodule Wotex.Nx.ActionProposal do
  @moduledoc """
  A suggestion from a model to invoke an Action.

  `Wotex.Nx.Decoder` creates it from model output. It has your ID, the Thing and Action, the
  input and the time.

  A model can be wrong. Before you invoke the Action, check that the input is safe, the
  observations are still current and the Action is allowed. Record separately what you did and
  what happened.
  """

  @typedoc "A proposed Action with an ID, a time and its input. Nothing is done with it."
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

  @doc "Returns the fields as a map. They are not checked again."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = value), do: Map.from_struct(value)
end
