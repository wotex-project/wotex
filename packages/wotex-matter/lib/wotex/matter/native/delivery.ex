defmodule Wotex.Matter.Native.Delivery do
  @moduledoc """
  One value on its way to the process that subscribed.

  The controller may send more only after that process has the value.
  """

  @derive {Inspect, only: [:sequence]}
  @enforce_keys [:connection, :generation, :reference, :sequence, :token, :value]
  defstruct [:connection, :generation, :reference, :sequence, :token, :value]

  @opaque t :: %__MODULE__{
            connection: pid(),
            generation: binary(),
            reference: reference(),
            sequence: pos_integer(),
            token: reference(),
            value: term()
          }
end
