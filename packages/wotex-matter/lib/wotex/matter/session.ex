defmodule Wotex.Matter.Session do
  @moduledoc """
  An open connection to a Matter controller.

  You get it from `Wotex.Matter.connect/1` and give it to the other functions. `timeout` is the time for each request. Close it
  with `Wotex.Matter.disconnect/1`, or use `Wotex.Matter.with_connection/2`.

  Inspecting it does not show the handle of the client.
  """

  @derive {Inspect, only: [:client, :timeout]}
  @enforce_keys [:client, :handle, :timeout]
  defstruct [:client, :handle, :timeout]

  @type t :: %__MODULE__{client: module(), handle: term(), timeout: pos_integer()}
end
