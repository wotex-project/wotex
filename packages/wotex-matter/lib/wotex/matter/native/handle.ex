defmodule Wotex.Matter.Native.Handle do
  @moduledoc """
  Identifies the controller of an open connection.

  It is in the `Wotex.Matter.Session`. Do not save it: it works only while that is open. Inspecting it does not show its contents.
  """

  @derive {Inspect, only: [:fabric_id]}
  @enforce_keys [:pid, :generation, :fabric_id]
  defstruct [:pid, :generation, :fabric_id, :admission]

  @type t :: %__MODULE__{
          pid: pid(),
          generation: String.t(),
          fabric_id: pos_integer(),
          admission: :ets.tid() | nil
        }
end
