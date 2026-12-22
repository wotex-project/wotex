defmodule Wotex.Zigbee.Handle do
  @moduledoc """
  Refers to an open connection to a coordinator.

  Pass it to the functions of `Wotex.Zigbee`; do not look inside. When the connection has
  stopped, the handle stays invalid, also if the same device is opened again.
  """

  @enforce_keys [:owner, :epoch, :timeout_ms]
  defstruct [:owner, :epoch, :timeout_ms]

  @opaque t :: %__MODULE__{owner: pid(), epoch: reference(), timeout_ms: pos_integer()}
end
