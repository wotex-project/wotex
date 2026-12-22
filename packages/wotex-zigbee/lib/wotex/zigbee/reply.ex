defmodule Wotex.Zigbee.Reply do
  @moduledoc """
  The direct answer of the coordinator to a command.

  A `status` of 0 means only that the coordinator accepted it. Whether a device received the
  message, or did something, comes later as an event. Get those with
  `Wotex.Zigbee.drain_events/2`.
  """

  @enforce_keys [:subsystem, :id, :status, :payload]
  defstruct [:subsystem, :id, :status, :payload]

  @type t :: %__MODULE__{
          subsystem: 0..31,
          id: 0..255,
          status: 0..255,
          payload: binary()
        }
end
