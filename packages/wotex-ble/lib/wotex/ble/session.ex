defmodule Wotex.BLE.Session do
  @moduledoc """
  An open connection to a device.

  You get it from `Wotex.BLE.connect/1` and give it to the other functions. `timeout` is the time for each request. Close it
  with `Wotex.BLE.disconnect/1`, or use `Wotex.BLE.with_connection/2`.

  Inspecting it does not show the handle of the client.
  """

  @derive {Inspect, only: [:client, :timeout]}
  @enforce_keys [:client, :handle, :timeout]
  defstruct [:client, :handle, :timeout]

  @type t :: %__MODULE__{client: module(), handle: term(), timeout: pos_integer()}
end
