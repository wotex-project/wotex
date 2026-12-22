defmodule Wotex.Zigbee.ReadmeSerial do
  @moduledoc false

  # A coordinator with one attached device at 0x1234. It answers every request
  # the README makes, so the examples run in order without a scripted dialogue.

  @behaviour Wotex.Zigbee.SerialPort

  import Bitwise

  @peer_ieee <<8, 7, 6, 5, 4, 3, 2, 1>>

  @spec peer_ieee() :: <<_::64>>
  def peer_ieee, do: @peer_ieee

  @impl Wotex.Zigbee.SerialPort
  def open(_, _, owner), do: {:ok, spawn_link(fn -> loop(owner) end)}

  @impl Wotex.Zigbee.SerialPort
  def write(port, bytes) do
    send(port, {:write, bytes})
    :ok
  end

  @impl Wotex.Zigbee.SerialPort
  def close(port) do
    send(port, :close)
    :ok
  end

  defp loop(owner) do
    receive do
      {:write, <<0xFE, length, command, id, payload::binary-size(length), _>>} ->
        for frame <- replies(command, id, payload),
            do: send(owner, {:zigbee_serial, self(), frame})

        loop(owner)

      :close ->
        :ok
    end
  end

  defp replies(0x21, 2, _), do: [wire(0x61, 2, <<2, 0, 3, 2, 0>>)]

  defp replies(0x25, 1, <<route::little-16, _::16>>),
    do: zdo(1, 0x81, <<0, @peer_ieee::binary, route::little-16, 0, 0>>)

  defp replies(0x25, 2, <<route::little-16, _::16>>) do
    node =
      <<route::little-16, 0, route::little-16, 2, 0x40, 0x80, 0x1234::little-16, 80, 128::little-16,
        0::16, 128::little-16, 0>>

    zdo(2, 0x82, node)
  end

  defp replies(0x25, 5, <<route::little-16, _::16>>),
    do: zdo(5, 0x85, <<route::little-16, 0, route::little-16, 1, 1>>)

  defp replies(0x25, 4, <<route::little-16, _::16, endpoint>>) do
    descriptor = <<endpoint, 0x0104::little-16, 0x0100::little-16, 0, 1, 0::little-16, 0>>
    zdo(4, 0x84, <<route::little-16, 0, route::little-16, byte_size(descriptor)>> <> descriptor)
  end

  defp replies(0x24, 1, request) do
    <<route::little-16, remote, local, cluster::little-16, transaction, _, _, size,
      data::binary-size(size)>> = request

    <<_, sequence, 0, ids::binary>> = data
    records = for <<id::little-16 <- ids>>, into: <<>>, do: record(id)
    answer = <<8, sequence, 1, records::binary>>

    incoming =
      <<0::16, cluster::little-16, route::little-16, remote, local, 0, 200, 1, 0::32, 0,
        byte_size(answer), answer::binary>>

    [
      wire(0x64, 1, <<0>>),
      wire(0x44, 0x80, <<0, local, transaction>>),
      wire(0x44, 0x81, incoming)
    ]
  end

  defp record(0x0000), do: <<0::little-16, 0, 0x20, 8>>
  defp record(0x0004), do: <<4::little-16, 0, 0x42, 4, "Acme">>
  defp record(0x0005), do: <<5::little-16, 0, 0x42, 6, "sensor">>
  defp record(0xFFFD), do: <<0xFFFD::little-16, 0, 0x21, 3::little-16>>

  defp zdo(id, response, payload), do: [wire(0x65, id, <<0>>), wire(0x45, response, payload)]

  defp wire(command, id, payload) do
    body = <<byte_size(payload), command, id, payload::binary>>
    checksum = Enum.reduce(:binary.bin_to_list(body), 0, &bxor/2)
    <<0xFE, body::binary, checksum>>
  end
end
