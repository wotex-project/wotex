defmodule Wotex.UDP.Datagram do
  @moduledoc """
  A received packet and the address that it came from.

  `data` has the bytes as they arrived. UDP does not prove who sent a packet, so check it before you trust it.
  """

  alias Wotex.UDP.Endpoint

  @enforce_keys [:data, :source]
  defstruct [:data, :source]

  @type t :: %__MODULE__{data: binary(), source: Endpoint.t()}
end
