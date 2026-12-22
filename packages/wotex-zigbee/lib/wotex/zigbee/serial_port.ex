defmodule Wotex.Zigbee.SerialPort do
  @moduledoc """
  Sends and receives bytes on a serial port.

  `Wotex.Zigbee.Serial.CircuitsUART` implements this for macOS, Linux and Nerves. Write your
  own adapter for other hardware or for tests.

  ## Rules for an adapter

  - `open/3` must check that the device is really the one with `device_id`. After a USB device
    is plugged in again, the path can belong to another device.
  - Send received bytes to `owner` as `{:zigbee_serial, port, bytes}`. They may contain a part
    of a message or several messages.
  - Send `{:zigbee_serial_down, port, reason}` when the connection is lost.
  - Return quickly. The owner process waits for you and cannot interrupt you.
  - If `open/3` fails, close everything that you opened. The owner has no port to close.

  If `open/3` returns a pid, the owner monitors it, and its end counts as a lost connection.
  The pid must therefore live as long as the connection.

  The owner calls `close` once. Anything other than `:ok`, or a crash, is reported as a serial
  error. The text of your errors is never shown to callers.

  After a timeout of a write it is not known whether the coordinator got the bytes.
  """

  @type port_ref :: term()

  @callback open(binary(), keyword(), pid()) :: {:ok, port_ref()} | {:error, atom()}
  @callback write(port_ref(), binary()) :: :ok | {:error, atom()}
  @callback close(port_ref()) :: :ok | {:error, atom()}
end
