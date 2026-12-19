defmodule Wotex.Zigbee.TestStartupSerial do
  @moduledoc false

  @behaviour Wotex.Zigbee.SerialPort

  alias Wotex.Zigbee.TestSerialPeer

  @impl Wotex.Zigbee.SerialPort
  def open("opaque", options, _), do: {:ok, {make_ref(), Keyword.fetch!(options, :test_pid)}}

  def open(identity, options, owner) do
    Process.put(:zigbee_startup_test, options)

    effect(:open, fn ->
      with {:ok, peer} <- TestSerialPeer.open(identity, options, owner) do
        if options[:unlink], do: Process.unlink(peer)
        {:ok, peer}
      end
    end)
  end

  @impl Wotex.Zigbee.SerialPort
  def write({ref, test} = port, <<0xFE, 0, 0x21, 2, 0x23>>) when is_reference(ref) do
    send(test, {:opaque, port})
    send(self(), {:zigbee_serial, port, <<0xFE, 5, 0x61, 2, 2, 0, 3, 2, 0, 0x65>>})
    :ok
  end

  def write(port, bytes), do: effect(:write, fn -> TestSerialPeer.write(port, bytes) end)

  @impl Wotex.Zigbee.SerialPort
  def close({ref, test} = port) when is_reference(ref) do
    send(test, {:closed, port})
    :ok
  end

  def close(port) do
    TestSerialPeer.close(port)
    effect(:close, fn -> :ok end)
  end

  defp effect(stage, success) do
    options = Process.get(:zigbee_startup_test)
    send(Keyword.fetch!(options, :test_pid), {:serial_callback, stage, self()})

    case Keyword.get(options, stage, :ok) do
      :ok -> success.()
      :raise -> raise ArgumentError, "credential-canary"
      :throw -> throw("credential-canary")
      :exit -> exit("credential-canary")
      :malformed -> {:unexpected, "credential-canary"}
      :error -> {:error, "credential-canary"}
      :hold -> hold(stage, success)
    end
  end

  defp hold(stage, success) do
    result = success.()

    receive do
      {:release_callback, ^stage} -> result
    after
      2_000 -> {:error, :test_release_timeout}
    end
  end
end
