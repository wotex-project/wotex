defmodule Wotex.Zigbee.TestPtyUART do
  @moduledoc false

  # Only discovery is synthetic. Limit the real driver to the current peer's slave.
  @spec enumerate() :: map()
  def enumerate do
    [{:device, path, _}] = :ets.lookup(__MODULE__, :device)
    %{path => %{serial_number: "pty-coordinator", vendor_id: 1, product_id: 2}}
  end

  @spec open(pid(), binary(), keyword()) :: :ok | {:error, atom()}
  def open(uart, path, options) do
    [{:device, ^path, test}] = :ets.lookup(__MODULE__, :device)
    send(test, {:opening, self(), uart})
    Circuits.UART.open(uart, path, options)
  end

  @spec start_link() :: GenServer.on_start()
  defdelegate start_link(), to: Circuits.UART

  @spec write(pid(), binary()) :: :ok | {:error, atom()}
  defdelegate write(uart, bytes), to: Circuits.UART

  @spec close(pid()) :: :ok | {:error, atom()}
  defdelegate close(uart), to: Circuits.UART

  @spec stop(pid()) :: :ok
  defdelegate stop(uart), to: Circuits.UART
end
