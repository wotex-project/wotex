defmodule Wotex.Zigbee.Owner.Serial do
  @moduledoc false

  # The serial port and the deadlines of `Wotex.Zigbee.Owner`. All functions run in the owner
  # process. The adapter belongs to the consumer: whatever it raises becomes a plain error.

  alias Wotex.Zigbee.{Config, Frame}

  @doc false
  @spec write(map(), Frame.t(), integer() | nil) :: :ok | :timeout | :serial
  def write(state, frame, deadline) do
    if expired?(deadline) do
      :timeout
    else
      {:ok, bytes} = Frame.encode(frame)

      case put(state, bytes) do
        :ok -> if expired?(deadline), do: :timeout, else: :ok
        :error -> :serial
      end
    end
  end

  defp put(state, bytes) do
    if alive?(state) and
         callback(state.config.serial, :write, [state.port, bytes]) == :ok,
       do: :ok,
       else: :error
  end

  @doc false
  @spec close(map()) :: :ok | :error
  def close(state) do
    if state.serial_monitor, do: Process.demonitor(state.serial_monitor, [:flush])

    case callback(state.config.serial, :close, [state.port]) do
      :ok -> :ok
      _ -> :error
    end
  end

  @doc false
  # A port that is not a local process cannot be watched and counts as alive.
  @spec alive?(map()) :: boolean()
  def alive?(%{serial_monitor: nil}), do: true
  def alive?(state), do: Process.alive?(state.port)

  @doc false
  @spec open(Config.t()) :: {:ok, term()} | {:error, :serial}
  def open(config) do
    case callback(config.serial, :open, [config.device_id, options(config), self()]) do
      {:ok, port} -> {:ok, port}
      _ -> {:error, :serial}
    end
  end

  defp callback(module, function, args) do
    apply(module, function, args)
  rescue
    _ -> :error
  catch
    _, _ -> :error
  end

  defp options(config) do
    [
      baud_rate: 115_200,
      data_bits: 8,
      stop_bits: 1,
      parity: :none,
      flow_control: config.flow_control
    ] ++
      config.serial_options
  end

  @doc false
  # `:refused` means that nothing was sent. After `:failed`, the coordinator may have it.
  @spec write_once(map(), Frame.t(), integer() | nil) ::
          :ok | {:refused, :timeout} | {:failed, :timeout | :serial}
  def write_once(state, frame, deadline) do
    {:ok, bytes} = Frame.encode(frame)

    if expired?(deadline) do
      {:refused, :timeout}
    else
      case put(state, bytes) do
        :ok -> if expired?(deadline), do: {:failed, :timeout}, else: :ok
        :error -> {:failed, :serial}
      end
    end
  end

  @doc false
  @spec expired?(integer() | nil) :: boolean()
  def expired?(nil), do: true
  def expired?(deadline), do: deadline <= System.monotonic_time(:millisecond)

  @doc false
  @spec timer(term(), integer()) :: reference()
  def timer(message, deadline),
    do: Process.send_after(self(), message, max(0, deadline - System.monotonic_time(:millisecond)))
end
