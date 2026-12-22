defmodule Wotex.Zigbee.Bench.LoopbackSerial do
  @moduledoc false

  @behaviour Wotex.Zigbee.SerialPort

  alias Wotex.Zigbee.Frame

  @impl Wotex.Zigbee.SerialPort
  def open("bench-coordinator", _, owner), do: {:ok, {:bench, owner}}

  @impl Wotex.Zigbee.SerialPort
  def write({:bench, owner} = port, <<0xFE, _, cmd0, id, _::binary>>) do
    payload = if {cmd0, id} == {0x21, 2}, do: <<2, 0, 3, 2, 0>>, else: <<0>>

    {:ok, bytes} =
      Frame.encode(%Frame{type: :srsp, subsystem: rem(cmd0, 32), id: id, payload: payload})

    send(owner, {:zigbee_serial, port, bytes})
    :ok
  end

  @impl Wotex.Zigbee.SerialPort
  def close(_), do: :ok
end
