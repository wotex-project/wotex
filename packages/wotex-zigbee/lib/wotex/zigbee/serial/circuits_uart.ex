defmodule Wotex.Zigbee.Serial.CircuitsUART do
  @moduledoc """
  Identity-checked serial adapter backed by `Circuits.UART`.

  Configure `Wotex.Zigbee.Config` with this module as `:serial`, the USB serial
  number as `:device_id`, and `vendor_id` and `product_id` in
  `:serial_options`. The adapter enumerates ports and requires exactly one
  match. On macOS, a single `/dev/cu.*` and `/dev/tty.*` pair for the same
  device selects the callout port; any other duplicate is ambiguous. It checks
  the identity again after opening, so a disappearing port cannot silently
  turn into a different coordinator during startup. Ports without a serial
  number are refused.

  Each open starts a private process and UART owner. `Circuits.UART` opens the
  selected port exclusively. Received bytes and disconnects are forwarded to
  the coordinator owner through the `Wotex.Zigbee.SerialPort` messages. The
  process monitors the local owner and closes the UART if that owner exits.
  A supplied UART module must start a private, linked, local worker. Failed
  driver calls never substitute diagnostics for a bounded result. Nothing
  is started when the package is loaded. USB reconnect requires a new explicit
  `Wotex.Zigbee.Owner` startup and a fresh version negotiation.

  `Circuits.UART` supports macOS and Linux, including supported Nerves targets.
  A target still needs the serial device, driver and permissions configured by
  its consumer. This adapter does not qualify any coordinator firmware.
  """

  @behaviour Wotex.Zigbee.SerialPort
  use GenServer

  @allowed ~w(baud_rate data_bits stop_bits parity flow_control vendor_id product_id uart_module)a

  @doc "Opens the unique USB device whose VID, PID and serial number match."
  @impl Wotex.Zigbee.SerialPort
  @spec open(binary(), keyword(), pid()) :: {:ok, pid()} | {:error, atom()}
  def open(device_id, options, owner)
      when is_binary(device_id) and byte_size(device_id) in 1..128 and is_pid(owner) and
             node(owner) == node() do
    if Process.alive?(owner) and valid_options?(options) do
      uart_module = Keyword.get(options, :uart_module, Circuits.UART)

      with {:ok, path} <- unique_path(uart_module, device_id, options) do
        case GenServer.start(__MODULE__, {device_id, path, options, owner}) do
          {:ok, port} -> {:ok, port}
          {:error, {:shutdown, reason}} when is_atom(reason) -> {:error, reason}
          _ -> {:error, :serial_open_failed}
        end
      end
    else
      {:error, :invalid_options}
    end
  end

  def open(_, _, _), do: {:error, :invalid_options}

  @doc "Writes one MT frame to the owned serial port."
  @impl Wotex.Zigbee.SerialPort
  @spec write(pid(), binary()) :: :ok | {:error, atom()}
  def write(port, bytes)
      when is_pid(port) and node(port) == node() and port != self() and is_binary(bytes) do
    GenServer.call(port, {:write, bytes}, 5_000)
  catch
    :exit, _ -> {:error, :closed}
  end

  def write(_, _), do: {:error, :invalid_data}

  @doc """
  Releases the private UART. A failed close or stop returns a serial error.

  Closing an already retired port is idempotent. It cannot certify the outcome
  of an earlier close.
  """
  @impl Wotex.Zigbee.SerialPort
  @spec close(pid()) :: :ok | {:error, atom()}
  def close(port) when is_pid(port) and node(port) == node() and port != self() do
    GenServer.call(port, :close, 5_000)
  catch
    :exit, {:noproc, _} -> :ok
    :exit, _ -> {:error, :serial_close_failed}
  end

  def close(_), do: {:error, :invalid_port}

  @impl GenServer
  def init({device_id, path, options, owner}) do
    Process.flag(:trap_exit, true)
    monitor = Process.monitor(owner)
    module = Keyword.get(options, :uart_module, Circuits.UART)

    with :ok <- verify_path(module, device_id, path, options),
         {:ok, uart} <- start_uart(module, owner) do
      with :ok <- open_uart(module, uart, path, options),
           :ok <- verify_path(module, device_id, path, options),
           true <- Process.alive?(owner) and Process.alive?(uart) do
        {:ok, %{owner: owner, owner_monitor: monitor, uart: uart, uart_module: module}}
      else
        failure ->
          stop_uart(module, uart)
          {:stop, {:shutdown, reason(failure, :serial_open_failed)}}
      end
    else
      {:error, reason} -> {:stop, {:shutdown, reason}}
    end
  end

  @impl GenServer
  def handle_call(:close, _, state) do
    result = stop_uart(state.uart_module, state.uart)
    {:stop, :normal, result, Map.delete(state, :uart)}
  end

  def handle_call({:write, bytes}, _, state) do
    case driver(state.uart_module, :write, [state.uart, bytes]) do
      :ok ->
        {:reply, :ok, state}

      failure ->
        down(state, reason(failure, :serial_write_failed))
        {:stop, :normal, {:error, :serial_write_failed}, state}
    end
  end

  @impl GenServer
  def handle_info({:circuits_uart, uart, bytes}, %{uart: uart} = state)
      when is_binary(bytes) do
    send(state.owner, {:zigbee_serial, self(), bytes})
    {:noreply, state}
  end

  def handle_info({:circuits_uart, uart, {:error, reason}}, %{uart: uart} = state) do
    down(state, reason)
    {:stop, :normal, state}
  end

  def handle_info(
        {:DOWN, monitor, :process, owner, _},
        %{owner_monitor: monitor, owner: owner} = state
      ),
      do: {:stop, :normal, state}

  def handle_info({:EXIT, uart, reason}, %{uart: uart} = state) do
    down(state, reason)
    {:stop, :normal, state}
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl GenServer
  def terminate(_, %{uart: _} = state) do
    stop_uart(state.uart_module, state.uart)
    :ok
  end

  def terminate(_, _), do: :ok

  defp valid_options?(options) do
    bounded_options?(options, length(@allowed)) and Keyword.keyword?(options) and
      Enum.all?(Keyword.keys(options), &(&1 in @allowed)) and
      length(options) == length(Enum.uniq(Keyword.keys(options))) and
      byte_option?(Keyword.get(options, :vendor_id)) and
      byte_option?(Keyword.get(options, :product_id)) and
      Keyword.get(options, :baud_rate) == 115_200 and
      Keyword.get(options, :data_bits) == 8 and
      Keyword.get(options, :stop_bits) == 1 and
      Keyword.get(options, :parity) == :none and
      Keyword.get(options, :flow_control) in [:none, :rts_cts] and
      uart_module?(Keyword.get(options, :uart_module, Circuits.UART))
  end

  defp bounded_options?([], _), do: true
  defp bounded_options?([_ | tail], n) when n > 0, do: bounded_options?(tail, n - 1)
  defp bounded_options?(_, _), do: false

  defp byte_option?(value), do: is_integer(value) and value >= 0 and value <= 65_535

  defp uart_module?(module) when is_atom(module) do
    Code.ensure_loaded?(module) and
      Enum.all?(
        [{:enumerate, 0}, {:start_link, 0}, {:open, 3}, {:write, 2}, {:close, 1}, {:stop, 1}],
        fn {function, arity} -> function_exported?(module, function, arity) end
      )
  end

  defp uart_module?(_), do: false

  defp unique_path(uart_module, device_id, options) do
    case driver(uart_module, :enumerate, []) do
      ports when is_map(ports) and not is_struct(ports) -> select_port(ports, device_id, options)
      _ -> {:error, :serial_enumeration_failed}
    end
  end

  defp select_port(ports, device_id, options) do
    matches =
      Enum.filter(ports, fn {_, info} ->
        is_map(info) and Map.get(info, :serial_number) == device_id and
          Map.get(info, :vendor_id) == options[:vendor_id] and
          Map.get(info, :product_id) == options[:product_id]
      end)

    case matches do
      [{path, _}] when is_binary(path) -> {:ok, path}
      [] -> {:error, :identity_not_found}
      [first, second] -> callout_pair(first, second)
      _ -> {:error, :ambiguous_identity}
    end
  end

  defp callout_pair({first, _}, {second, _}) when is_binary(first) and is_binary(second) do
    cond do
      String.starts_with?(first, "/dev/cu.") and
          second == String.replace_prefix(first, "/dev/cu.", "/dev/tty.") ->
        {:ok, first}

      String.starts_with?(second, "/dev/cu.") and
          first == String.replace_prefix(second, "/dev/cu.", "/dev/tty.") ->
        {:ok, second}

      true ->
        {:error, :ambiguous_identity}
    end
  end

  defp callout_pair(_, _), do: {:error, :ambiguous_identity}

  defp verify_path(module, device_id, path, options) do
    case unique_path(module, device_id, options) do
      {:ok, ^path} -> :ok
      {:ok, _} -> {:error, :identity_changed}
      error -> error
    end
  end

  defp start_uart(module, owner) do
    case driver(module, :start_link, []) do
      {:ok, uart} when is_pid(uart) and node(uart) == node() and uart != owner and uart != self() ->
        {:links, links} = Process.info(self(), :links)
        if uart in links, do: {:ok, uart}, else: {:error, :serial_open_failed}

      failure ->
        {:error, reason(failure, :serial_open_failed)}
    end
  end

  defp open_uart(module, uart, path, options) do
    flow_control = if options[:flow_control] == :rts_cts, do: :hardware, else: :none

    settings = [
      speed: 115_200,
      data_bits: 8,
      stop_bits: 1,
      parity: :none,
      flow_control: flow_control,
      active: true,
      id: :pid
    ]

    driver(module, :open, [uart, path, settings])
  end

  defp stop_uart(module, uart) do
    if Process.alive?(uart) do
      closed = driver(module, :close, [uart])
      stopped = driver(module, :stop, [uart])

      cond do
        Process.alive?(uart) ->
          retire_uart(uart)
          {:error, :serial_close_failed}

        closed == :ok and stopped == :ok ->
          :ok

        true ->
          {:error, :serial_close_failed}
      end
    else
      {:error, :serial_close_failed}
    end
  end

  # Only the private linked worker returned by start_uart/2 is eligible.
  # A normal adapter exit would leave a running UART behind if stop failed.
  defp retire_uart(uart) do
    monitor = Process.monitor(uart)
    Process.exit(uart, :kill)

    receive do
      {:DOWN, ^monitor, :process, ^uart, _} -> :ok
    after
      500 -> Process.demonitor(monitor, [:flush])
    end
  end

  defp driver(module, operation, args) do
    apply(module, operation, args)
  catch
    _, _ -> :driver_failure
  end

  defp reason({:error, reason}, _) when is_atom(reason), do: reason
  defp reason(_, fallback), do: fallback

  defp down(state, reason) do
    value = if is_atom(reason), do: reason, else: :serial_disconnected
    send(state.owner, {:zigbee_serial_down, self(), value})
  end
end
