defmodule Wotex.Modbus do
  @moduledoc """
  Reads and controls equipment over Modbus TCP.

  Open a session with `connect/1`, use the read and write functions, then call
  `disconnect/1`. Addresses count from 0. For full control over a request, build a
  `Wotex.Modbus.Command` and pass it to `request/2`.

  A session belongs to the process that opened it and handles one request at a time.
  The host must be a numeric IP address.

  Writes are never repeated. Once a write has been sent, any failure has
  `effect: :unknown`, because the device may have carried it out.

  `profile/0` describes the same features to Wotex Runtime, which uses them through
  `Wotex.Modbus.Transport`. Serial connections, Modbus Security and polling are not
  supported. Loading the package opens no connection.
  """

  import Kernel, except: [send: 2]
  alias Wotex.Modbus.{Address, Command, Connection, Error, Session, Value}
  @writes [:write_coil, :write_coils, :write_holding_register, :write_holding_registers]

  @doc "Returns the Runtime profile for Modbus TCP."
  @spec profile() :: Wotex.Runtime.BindingProfile.t()
  def profile do
    {:ok, profile} =
      Wotex.Runtime.BindingProfile.new(
        id: :modbus,
        schemes: ["modbus+tcp"],
        operations: [:readproperty, :writeproperty, :invokeaction],
        media_types: []
      )

    profile
  end

  @doc "Selects an explicitly supported Runtime mode without opening a connection."
  @spec profile(term()) :: {:ok, Wotex.Runtime.BindingProfile.t()} | {:error, Error.t()}
  def profile(:tcp), do: {:ok, profile()}
  def profile(_), do: {:error, Error.new(:unsupported_profile)}

  @doc "Reports implemented capabilities, without a delivery or physical-effect guarantee."
  @spec capabilities() :: %{
          bidirectional: true,
          reliable: true,
          ordered: true,
          multicast: false,
          qos_levels: [:at_most_once, ...],
          max_payload_size: 253,
          max_adu_size: 260,
          connection_oriented: true,
          supports_streaming: false,
          discovery_capable: false,
          transport: [:tcp, ...],
          functions: [1 | 2 | 3 | 4 | 5 | 6 | 15 | 16, ...],
          security: [:none, ...]
        }
  def capabilities do
    %{
      bidirectional: true,
      reliable: true,
      ordered: true,
      multicast: false,
      qos_levels: [:at_most_once],
      max_payload_size: 253,
      max_adu_size: 260,
      connection_oriented: true,
      supports_streaming: false,
      discovery_capable: false,
      transport: [:tcp],
      functions: [1, 2, 3, 4, 5, 6, 15, 16],
      security: [:none]
    }
  end

  @doc "Opens a connection that belongs to the calling process."
  @spec connect(keyword()) :: {:ok, Session.t()} | {:error, term()}
  def connect(opts) do
    with {:ok, config} <- Connection.config(opts),
         {:ok, address} <- Address.new(0, 1, Keyword.get(opts, :unit_id, 1)),
         {:ok, pid} <- Connection.start_link(opts) do
      {:ok, %Session{pid: pid, unit_id: address.unit_id, timeout: config.timeout}}
    end
  end

  @doc "Sends a command and returns its result."
  @spec request(Session.t(), Command.t()) :: {:ok, term()} | {:error, Error.t()}
  def request(session, command) do
    with :ok <- Session.validate(session),
         :ok <- Command.validate(command),
         do: Connection.request(session.pid, command, session.timeout)
  end

  @doc "Sends a request described by a map with `:type`, `:address` and one input."
  @spec send(Session.t(), map()) :: {:ok, term()} | :ok | {:error, Error.t()}
  def send(session, %{type: operation, address: address} = message)
      when map_size(message) == 3 do
    with :ok <- Session.validate(session),
         {:ok, input} <- message_input(operation, message),
         {:ok, value} <- execute_helper(session, operation, address, input) do
      if operation in @writes, do: :ok, else: {:ok, value}
    end
  end

  def send(_, _), do: {:error, Error.new(:invalid_message)}

  @doc "Closes a session. Closing it again is not an error."
  @spec disconnect(Session.t()) :: :ok | {:error, Error.t()}
  def disconnect(session) do
    with :ok <- Session.validate(session), do: Connection.close(session.pid)
  end

  @doc "Checks that the device answers by reading holding register 0."
  @spec health_check(Session.t()) :: {:ok, :healthy} | {:error, Error.t()}
  def health_check(session) do
    with {:ok, [_]} <- read_holding_registers(session, 0, 1), do: {:ok, :healthy}
  end

  @doc "Checks that the device answers a read command that you choose."
  @spec health_check(Session.t(), Command.t()) :: {:ok, :healthy} | {:error, Error.t()}
  def health_check(session, command) do
    with :ok <- Session.validate(session),
         :ok <- Command.validate(command),
         false <- Command.write?(command),
         {:ok, _} <- request(session, command) do
      {:ok, :healthy}
    else
      true -> {:error, Error.new(:invalid_health_probe)}
      {:error, _} = error -> error
    end
  end

  @doc "Always returns `:not_supported`: Modbus devices only answer requests."
  @spec receive(term(), term()) :: {:error, Error.t()}
  def receive(_, _), do: {:error, Error.new(:not_supported)}

  @doc "Always returns `:not_supported`. Schedule polling in your application."
  @spec subscribe(term(), term()) :: :not_supported
  def subscribe(_, _), do: :not_supported

  @doc "Always returns `:not_supported`, because there are no subscriptions."
  @spec unsubscribe(term(), term()) :: :not_supported
  def unsubscribe(_, _), do: :not_supported

  @doc "Reads a 32-bit float from two holding registers, high word first."
  @spec read_float(Session.t(), term()) :: {:ok, float()} | {:error, Error.t()}
  def read_float(session, address) do
    with {:ok, registers} <- read_holding_registers(session, address, 2),
         do: Value.decode(registers, :float32)
  end

  @doc "Writes a 32-bit float to two holding registers, high word first."
  @spec write_float(Session.t(), term(), term()) :: :ok | {:error, Error.t()}
  def write_float(session, address, value) do
    with {:ok, registers} <- Value.encode(value, :float32),
         do: write_holding_registers(session, address, registers)
  end

  @doc "Reads `quantity` holding registers as 16-bit integers."
  @spec read_holding_registers(Session.t(), term(), term()) :: {:ok, term()} | {:error, Error.t()}
  def read_holding_registers(session, address, count),
    do: execute_helper(session, :read_holding_registers, address, count)

  @doc "Reads `quantity` input registers as 16-bit integers."
  @spec read_input_registers(Session.t(), term(), term()) :: {:ok, term()} | {:error, Error.t()}
  def read_input_registers(session, address, count),
    do: execute_helper(session, :read_input_registers, address, count)

  @doc "Reads `quantity` coils as booleans."
  @spec read_coils(Session.t(), term(), term()) :: {:ok, term()} | {:error, Error.t()}
  def read_coils(session, address, count),
    do: execute_helper(session, :read_coils, address, count)

  @doc "Reads `quantity` discrete inputs as booleans."
  @spec read_discrete_inputs(Session.t(), term(), term()) :: {:ok, term()} | {:error, Error.t()}
  def read_discrete_inputs(session, address, count),
    do: execute_helper(session, :read_discrete_inputs, address, count)

  @doc "Writes one holding register."
  @spec write_holding_register(Session.t(), term(), term()) :: :ok | {:error, Error.t()}
  def write_holding_register(session, address, value),
    do: write_helper(session, :write_holding_register, address, value)

  @doc "Writes a list of 16-bit integers to consecutive holding registers."
  @spec write_holding_registers(Session.t(), term(), term()) :: :ok | {:error, Error.t()}
  def write_holding_registers(session, address, values),
    do: write_helper(session, :write_holding_registers, address, values)

  @doc "Switches one coil on or off."
  @spec write_coil(Session.t(), term(), term()) :: :ok | {:error, Error.t()}
  def write_coil(session, address, value),
    do: write_helper(session, :write_coil, address, value)

  @doc "Switches consecutive coils on or off."
  @spec write_coils(Session.t(), term(), term()) :: :ok | {:error, Error.t()}
  def write_coils(session, address, values),
    do: write_helper(session, :write_coils, address, values)

  defp execute_helper(session, operation, address, input) do
    with :ok <- Session.validate(session),
         {:ok, command} <- Command.new(operation, address, input, session.unit_id),
         do: request(session, command)
  end

  defp write_helper(session, operation, address, input) do
    with {:ok, _} <- execute_helper(session, operation, address, input), do: :ok
  end

  defp message_input(operation, message) do
    key =
      cond do
        operation in [
          :read_coils,
          :read_discrete_inputs,
          :read_holding_registers,
          :read_input_registers
        ] ->
          :count

        operation in [:write_coil, :write_holding_register] ->
          :value

        operation in [:write_coils, :write_holding_registers] ->
          :values

        true ->
          nil
      end

    case Map.fetch(message, key) do
      {:ok, input} when key in [:count, :value, :values] -> {:ok, input}
      _ -> {:error, Error.new(:invalid_message)}
    end
  end
end
