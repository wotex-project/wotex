defmodule Wotex.OPCUA.Session do
  @moduledoc """
  An open connection to an OPC UA server.

  You get it from `Wotex.OPCUA.connect/1` and give it to the other functions. `timeout` is the time for each request. Close it
  with `Wotex.OPCUA.disconnect/1`, or use `Wotex.OPCUA.with_connection/2`.

  Inspecting it does not show the handle of the client.
  """

  @derive {Inspect, only: [:client, :timeout]}
  @enforce_keys [:client, :handle, :timeout]
  defstruct [:client, :handle, :timeout]

  @type t :: %__MODULE__{client: module(), handle: term(), timeout: pos_integer()}
end
