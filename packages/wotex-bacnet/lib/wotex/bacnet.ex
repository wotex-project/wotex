defmodule Wotex.BACnet do
  @moduledoc """
  Reads, writes and follows values on BACnet/IP devices.

  Open a session with `connect/1` and close it with `disconnect/1`, or let
  `with_connection/2` do both. `Wotex.BACnet.IPv4` starts its own BACnet stack, and
  `Wotex.BACnet.BACstack` uses one that you already run.

  | To | Call |
  | --- | --- |
  | Read a Property | `read_property/4` |
  | Read several Properties | `read_properties/4` |
  | Write a Property | `write_property/5` |
  | Use a priority or array index | `send/2` |
  | Find devices | `who_is/3` |
  | Follow changes | `subscribe/2`, `unsubscribe/2` |
  | Check that a device answers | `health_check/2` |

  `Wotex.BACnet.Transport` reads, writes and observes Properties for a ConsumedThing.

  An accepted write does not prove that it had a physical effect. Writes are never
  repeated. If one fails with `effect: :unknown`, read the value before you try again.

  Each request emits `[:wotex, :bacnet, :request, :stop]` with its duration and status,
  without values or credentials. Loading the package starts nothing.
  """

  import Kernel, except: [send: 2]
  alias BACnet.Protocol.ApplicationTags.Encoding
  alias Wotex.BACnet.{Error, NativeCall, PortCall, Session, Subscription}
  @operations [:read_property, :write_property]

  @doc "Lists the operations and limits of this package."
  @spec capabilities() :: %{
          operations: [:read_property | :write_property, ...],
          transport: :explicit_client,
          bidirectional: true,
          reliable: false,
          ordered: false,
          multicast: false,
          qos_levels: [],
          max_payload_size: 65_536,
          connection_oriented: true,
          supports_streaming: false,
          discovery_capable: false
        }
  def capabilities,
    do: %{
      operations: @operations,
      transport: :explicit_client,
      bidirectional: true,
      reliable: false,
      ordered: false,
      multicast: false,
      qos_levels: [],
      max_payload_size: 65_536,
      connection_oriented: true,
      supports_streaming: false,
      discovery_capable: false
    }

  @doc "Returns the `:ip` Runtime profile: reading and writing Properties."
  @spec profile() :: Wotex.Runtime.BindingProfile.t()
  def profile do
    {:ok, profile} = profile(:ip)
    profile
  end

  @doc "Returns a Runtime profile. `:ip_cov` adds observing Properties to `:ip`."
  @spec profile(term()) :: {:ok, Wotex.Runtime.BindingProfile.t()} | {:error, Error.t()}
  def profile(mode) when mode in [:ip, :ip_cov] do
    operations = [:readproperty, :writeproperty]

    operations =
      if mode == :ip_cov, do: operations ++ [:observeproperty, :unobserveproperty], else: operations

    Wotex.Runtime.BindingProfile.new(
      id: if(mode == :ip, do: :bacnet, else: :bacnet_cov),
      schemes: ["bacnet"],
      operations: operations,
      media_types: []
    )
  end

  def profile(_), do: {:error, Error.new(:unsupported_profile)}

  @doc "Opens a session with the module in `:client`. The other options belong to that client."
  @spec connect(term()) :: {:ok, Session.t()} | {:error, Error.t()}
  def connect(opts) when is_list(opts) do
    if Keyword.keyword?(opts), do: open(opts), else: {:error, Error.new(:invalid_options)}
  end

  def connect(_), do: {:error, Error.new(:invalid_options)}

  @doc "Sends one request. It is never repeated."
  @spec send(Session.t(), map()) :: {:ok, term()} | {:error, Error.t()}
  def send(%Session{timeout: timeout} = session, message)
      when is_integer(timeout) and timeout in 1..60_000,
      do: send_deadline(session, message, System.monotonic_time(:millisecond) + timeout)

  def send(_, _), do: {:error, Error.new(:invalid_message)}

  @doc false
  @spec send_deadline(Session.t(), map(), integer()) :: {:ok, term()} | {:error, Error.t()}
  def send_deadline(%Session{} = session, %{type: type} = message, deadline)
      when type in @operations and is_integer(deadline) do
    with :ok <- validate(message) do
      started = System.monotonic_time()
      result = NativeCall.invoke(session, :request, message, deadline)

      :telemetry.execute(
        [:wotex, :bacnet, :request, :stop],
        %{duration: System.monotonic_time() - started},
        %{operation: type, result: if(match?({:ok, _}, result), do: :ok, else: :error)}
      )

      case result do
        {:not_started, error} ->
          {:error, error}

        {:error, error}
        when type in [:write, :write_property, :invoke, :call] and
               session.client not in [Wotex.BACnet.BACstack, Wotex.BACnet.IPv4] ->
          {:error, Error.with_effect(error, :unknown)}

        {:ok, _} = result ->
          result

        {:error, _} = error ->
          error
      end
    end
  end

  def send_deadline(_, _, _), do: {:error, Error.new(:invalid_message)}

  @doc "Closes the session."
  @spec disconnect(Session.t()) :: :ok | {:error, Error.t()}
  def disconnect(%Session{} = session) do
    case PortCall.invoke(session.client, :disconnect, [session.handle]) do
      :ok -> :ok
      {:error, _} = error -> error
      _ -> {:error, Error.new(:invalid_transport_return)}
    end
  end

  @doc "Opens a session, runs the function and closes the session, even if the function raises."
  @spec with_connection(keyword(), (Session.t() -> term())) :: term()
  def with_connection(opts, fun) when is_function(fun, 1) do
    with {:ok, session} <- connect(opts) do
      try do
        fun.(session)
      after
        disconnect(session)
      end
    end
  end

  @doc "Reads one Property."
  @spec read_property(Session.t(), atom() | 0..1023, 0..4_194_302, atom() | 0..4_194_303) ::
          {:ok, Encoding.t() | [Encoding.t()]} | {:error, Error.t()}
  def read_property(session, object, instance, property),
    do: Wotex.BACnet.NativeHelpers.read_property(session, object, instance, property)

  @doc "Writes one Property without a priority, and waits for the device to accept it."
  @spec write_property(
          Session.t(),
          atom() | 0..1023,
          0..4_194_302,
          atom() | 0..4_194_303,
          Encoding.t() | [Encoding.t()]
        ) :: :ok | {:error, Error.t()}
  def write_property(session, object, instance, property, value),
    do: Wotex.BACnet.NativeHelpers.write_property(session, object, instance, property, value)

  @doc "Reads 1 to 64 Properties, one after another within one timeout. All succeed, or it fails."
  @spec read_properties(Session.t(), atom() | 0..1023, 0..4_194_302, [atom() | 0..4_194_303]) ::
          {:ok, %{non_neg_integer() => Encoding.t() | [Encoding.t()]}} | {:error, Error.t()}
  def read_properties(session, object, instance, properties),
    do: Wotex.BACnet.NativeHelpers.read_properties(session, object, instance, properties)

  @doc "Finds devices, optionally with numbers from `low` to `high`. Needs the `:discovery` option."
  @spec who_is(Session.t(), non_neg_integer() | nil, non_neg_integer() | nil) ::
          {:ok, [Wotex.BACnet.Device.t()]} | {:error, Error.t()}
  def who_is(session, low_limit \\ nil, high_limit \\ nil),
    do: Wotex.BACnet.NativeDiscovery.who_is(session, low_limit, high_limit)

  @doc "Always returns an error. Use `subscribe/2` to receive changes."
  @spec receive(term(), term()) :: {:error, Error.t()}
  def receive(_, _), do: {:error, Error.new(:not_supported)}

  @doc "Always returns an error, because checking a device needs a Property. Use `health_check/2`."
  @spec health_check(term()) :: {:error, Error.t()}
  def health_check(_), do: {:error, Error.new(:probe_required)}

  @doc "Checks that a device answers by reading the Property you name."
  @spec health_check(term(), term()) :: {:ok, :healthy} | {:error, Error.t()}
  def health_check(%Session{timeout: timeout} = session, %{type: :read_property} = probe)
      when is_integer(timeout) and timeout in 1..60_000 do
    deadline = System.monotonic_time(:millisecond) + timeout

    with :ok <- validate(probe),
         {:ok, value} <- send_deadline(session, probe, deadline),
         :ok <- Wotex.BACnet.Value.validate_read(value),
         true <- System.monotonic_time(:millisecond) < deadline do
      {:ok, :healthy}
    else
      false -> {:error, Error.new(:deadline_exceeded)}
      {:error, _} = error -> error
    end
  end

  def health_check(_, _), do: {:error, Error.new(:invalid_health_probe)}

  @doc "Follows an object or Property for a limited time. See `Wotex.BACnet.COVRequest`."
  @spec subscribe(term(), term()) :: {:ok, Subscription.t()} | {:error, Error.t()}
  def subscribe(%Session{timeout: timeout} = session, request)
      when is_integer(timeout) and timeout in 1..60_000,
      do: subscribe_deadline(session, request, System.monotonic_time(:millisecond) + timeout)

  def subscribe(_, _), do: {:error, Error.new(:invalid_subscription)}

  @doc false
  @spec subscribe_deadline(term(), term(), term()) :: {:ok, Subscription.t()} | {:error, Error.t()}
  def subscribe_deadline(session, request, deadline),
    do: Wotex.BACnet.NativeSubscription.open(session, request, deadline)

  @doc "Ends a subscription. Use the session that created it."
  @spec unsubscribe(term(), term()) :: :ok | {:error, Error.t()}
  def unsubscribe(%Session{client: client, timeout: timeout} = session, subscription)
      when is_atom(client) and not is_nil(client) and is_integer(timeout) and
             timeout in 1..60_000 do
    if Subscription.valid?(subscription) do
      case PortCall.optional(client, :unsubscribe, [session.handle, subscription, timeout]) do
        :ok -> :ok
        {:error, _} = error -> error
        _ -> {:error, Error.new(:invalid_transport_return)}
      end
    else
      {:error, Error.new(:invalid_subscription)}
    end
  end

  def unsubscribe(_, _), do: {:error, Error.new(:invalid_subscription)}

  defp open(opts) do
    client = Keyword.get(opts, :client)
    timeout = Keyword.get(opts, :timeout, 5000)

    if is_atom(client) and not is_nil(client) and is_integer(timeout) and timeout in 1..60_000 do
      case PortCall.invoke(client, :connect, [Keyword.drop(opts, [:client])]) do
        {:ok, handle} -> {:ok, %Session{client: client, handle: handle, timeout: timeout}}
        {:error, _} = error -> error
      end
    else
      {:error, Error.new(:transport_required)}
    end
  end

  defp validate(message), do: Wotex.BACnet.Address.validate_message(message)
end
