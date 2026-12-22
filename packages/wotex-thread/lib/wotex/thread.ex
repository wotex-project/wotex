defmodule Wotex.Thread do
  @moduledoc """
  Inspects and manages Thread networks.

  Open a session with `connect/1` and close it with `disconnect/1`, or let
  `with_connection/2` do both. `Wotex.Thread.Daemon` reads from a running `ot-daemon`.
  `Wotex.Thread.OpenThread` runs its own Thread node on Linux and can change the network.

  | To | Call |
  | --- | --- |
  | Read one value from either client | `send/2` |
  | Read the complete state | `inspect_state/2` |
  | Create a network | `form_network/3` |
  | Update its settings | `management_active_set/3`, `management_pending_set/3` |
  | Let devices join | `commissioner_start/2`, `add_joiner/3` |
  | Join another network | `joiner_start/3` |
  | Follow the state | `subscribe/2`, `unsubscribe/2` |

  Everything except `send/2` needs `Wotex.Thread.OpenThread`.

  An accepted change is not always active yet, and an admitted device has not joined yet.
  Changes are never repeated. If one fails with `effect: :unknown`, check the state before
  you try again.

  Each request emits `[:wotex, :thread, :request, :stop]` with its duration and status,
  without values or credentials. Loading the package starts nothing.
  """

  import Kernel, except: [send: 2]
  alias Wotex.Thread.{Dataset, Error, OpenThread, PortCall, Session, State, Subscription}
  @operations [:state, :version, :network_name, :rloc16]

  @doc "Lists the operations and limits of this package."
  @spec capabilities() :: %{
          operations: [:state | :version | :network_name | :rloc16, ...],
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

  @doc "Returns the Runtime profile, which reads from `ot-daemon`."
  @spec profile() :: Wotex.Runtime.BindingProfile.t()
  def profile do
    {:ok, profile} = profile(:daemon)
    profile
  end

  @doc "Returns the named Runtime profile, or an error if there is none."
  @spec profile(term()) :: {:ok, Wotex.Runtime.BindingProfile.t()} | {:error, Error.t()}
  def profile(:daemon) do
    Wotex.Runtime.BindingProfile.new(
      id: :thread,
      schemes: ["thread+unix"],
      operations: [:readproperty],
      media_types: []
    )
  end

  def profile(_), do: {:error, Error.new(:unsupported_profile)}

  @doc "Opens a session with the module in `:client`. The other options belong to that client."
  @spec connect(term()) :: {:ok, Session.t()} | {:error, Error.t()}
  def connect(opts) when is_list(opts) do
    if unique_options?(opts, %{}, 0), do: open(opts), else: {:error, Error.new(:invalid_options)}
  end

  def connect(_), do: {:error, Error.new(:invalid_options)}

  @doc "Sends one request. It is never repeated."
  @spec send(Session.t(), map()) :: {:ok, term()} | {:error, Error.t()}
  def send(%Session{} = session, %{type: type} = message) when type in @operations do
    with :ok <- Session.validate(session), :ok <- validate(message) do
      started = System.monotonic_time()
      result = PortCall.invoke(session.client, :request, [session.handle, message, session.timeout])

      :telemetry.execute(
        [:wotex, :thread, :request, :stop],
        %{duration: System.monotonic_time() - started},
        %{operation: type, result: if(match?({:ok, _}, result), do: :ok, else: :error)}
      )

      case result do
        {:ok, _} = result -> result
        {:error, _} = error -> error
        _ -> {:error, Error.new(:invalid_transport_return)}
      end
    end
  end

  def send(_, _), do: {:error, Error.new(:invalid_message)}

  @doc "Closes the session."
  @spec disconnect(Session.t()) :: :ok | {:error, Error.t()}
  def disconnect(%Session{} = session) do
    with :ok <- Session.validate(session) do
      case PortCall.invoke(session.client, :disconnect, [session.handle]) do
        :ok -> :ok
        {:error, _} = error -> error
        _ -> {:error, Error.new(:invalid_transport_return)}
      end
    end
  end

  def disconnect(_), do: {:error, Error.new(:invalid_session)}

  @doc "Reads the complete state, without keys."
  @spec inspect_state(term(), term()) :: {:ok, State.t()} | {:error, Error.t()}
  def inspect_state(session, options) do
    entered = System.monotonic_time(:millisecond)

    with :ok <- Session.validate(session),
         {:ok, timeout} <- inspection_timeout(options, session.timeout),
         :ok <- native_client(session) do
      remaining = timeout - (System.monotonic_time(:millisecond) - entered)

      if remaining > 0,
        do: native_exchange(session, %{type: :inspect}, remaining),
        else: {:error, Error.new(:timeout)}
    end
  end

  @doc "Checks a dataset with OpenThread. Nothing is changed or stored."
  @spec validate_dataset(term(), term(), term(), term()) :: :ok | {:error, Error.t()}
  def validate_dataset(session, dataset, kind, timeout) do
    message = %{type: :validate_dataset, dataset: dataset, kind: kind}

    case native_request(session, message, timeout) do
      {:ok, nil} -> :ok
      {:error, _} = error -> error
    end
  end

  @doc "Returns the active or pending dataset, including the network keys."
  @spec get_dataset(term(), term(), term()) :: {:ok, Dataset.t()} | {:error, Error.t()}
  def get_dataset(session, kind, timeout),
    do: native_request(session, %{type: :get_dataset, kind: kind}, timeout)

  @doc "Turns IPv6 and Thread on or off."
  @spec set_enabled(term(), term(), term()) :: {:ok, State.t()} | {:error, Error.t()}
  def set_enabled(session, state, timeout),
    do: native_request(session, %{type: :set_enabled, state: state}, timeout)

  @doc "Creates a network and waits until this node leads it."
  @spec form_network(term(), term(), term()) :: {:ok, State.t()} | {:error, Error.t()}
  def form_network(session, dataset, timeout),
    do: native_request(session, %{type: :form_network, dataset: dataset}, timeout)

  @doc "Asks the network to change its active dataset. Accepted does not mean in use yet."
  @spec management_active_set(term(), term(), term()) ::
          {:ok, %{accepted: true, effective: :not_verified}} | {:error, Error.t()}
  def management_active_set(session, update, timeout),
    do: native_request(session, %{type: :management_active_set, update: update}, timeout)

  @doc "Asks the network to change its dataset later, after the delay in the dataset."
  @spec management_pending_set(term(), term(), term()) ::
          {:ok, %{accepted: true, effective: :not_verified}} | {:error, Error.t()}
  def management_pending_set(session, update, timeout),
    do: native_request(session, %{type: :management_pending_set, update: update}, timeout)

  @doc "Becomes the commissioner, which lets devices join."
  @spec commissioner_start(term(), term()) :: {:ok, %{state: :active}} | {:error, Error.t()}
  def commissioner_start(session, options),
    do: native_options_request(session, %{type: :commissioner_start}, options)

  @doc "Stops being the commissioner. Devices that were allowed to join no longer are."
  @spec commissioner_stop(term(), term()) :: {:ok, %{state: :disabled}} | {:error, Error.t()}
  def commissioner_stop(session, options),
    do: native_options_request(session, %{type: :commissioner_stop}, options)

  @doc "Allows one device to join for a limited time. It has not joined yet."
  @spec add_joiner(term(), term(), term()) ::
          {:ok, %{identity: map(), lifetime_s: 1..3600}} | {:error, Error.t()}
  def add_joiner(session, admission, timeout),
    do: native_request(session, %{type: :add_joiner, admission: admission}, timeout)

  @doc "No longer allows the device to join."
  @spec remove_joiner(term(), term(), term()) :: :ok | {:error, Error.t()}
  def remove_joiner(session, identity, timeout),
    do: native_ack(session, %{type: :remove_joiner, identity: identity}, timeout)

  @doc "Joins another network and waits for the result. Thread is not turned on."
  @spec joiner_start(term(), term(), term()) ::
          {:ok, %{joined: true}} | {:error, Error.t()}
  def joiner_start(session, config, timeout),
    do: native_request(session, %{type: :joiner_start, config: config}, timeout)

  @doc "Cancels joining."
  @spec joiner_stop(term(), term()) :: :ok | {:error, Error.t()}
  def joiner_stop(session, options),
    do: native_options_ack(session, %{type: :joiner_stop}, options)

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

  def with_connection(_, _), do: {:error, Error.new(:invalid_callback)}

  @doc "Always returns an error. Use `subscribe/2` to follow the state."
  @spec receive(term(), term()) :: {:error, Error.t()}
  def receive(_, _), do: {:error, Error.new(:not_supported)}

  @doc "Always returns an error. Read a value to check that the client works."
  @spec health_check(term()) :: {:error, Error.t()}
  def health_check(_), do: {:error, Error.new(:probe_required)}

  @doc """
  Subscribes a receiver to non-secret State reports of an owned OpenThread session.

  The request is `%{type: :state}` with optional `receiver` (default caller),
  `max_queue_length` (1..10000, default 1000) and `timeout` (default the Session
  limit). Success follows native listener registration; the receiver then gets
  one initial snapshot and later coalesced snapshots as
  `{:wotex_thread, reference, {:ok, %Wotex.Thread.State{}, %{changed_flags: flags}}}`,
  or one terminal `{:wotex_thread, reference, {:error, error}}`. Sessions of
  other clients return the `:not_supported` sentinel; State subscriptions are
  native control reports, not Runtime application streams.
  """
  @spec subscribe(term(), term()) ::
          {:ok, Subscription.t()} | {:error, Error.t()} | :not_supported
  def subscribe(%Session{client: OpenThread} = session, request) do
    with :ok <- Session.validate(session),
         {:ok, receiver, queue_limit, timeout} <- subscription_request(request, session.timeout) do
      OpenThread.subscribe(session.handle, receiver, queue_limit, timeout)
    end
  end

  def subscribe(_, _), do: :not_supported

  @doc """
  Cancels a native State subscription and waits for its retirement.

  Repeated cancellation of a closed handle and cancellation after the owning
  session ended return `:ok`. Sessions of other clients return `:not_supported`.
  """
  @spec unsubscribe(term(), term()) :: :ok | {:error, Error.t()} | :not_supported
  def unsubscribe(%Session{client: OpenThread} = session, subscription) do
    with :ok <- Session.validate(session),
         do: OpenThread.unsubscribe(session.handle, subscription, session.timeout)
  end

  def unsubscribe(_, _), do: :not_supported

  defp subscription_request(%{type: :state} = request, default_timeout) do
    receiver = Map.get(request, :receiver, self())
    queue_limit = Map.get(request, :max_queue_length, 1000)
    timeout = Map.get(request, :timeout, default_timeout)

    if Enum.all?(Map.keys(request), &(&1 in [:type, :receiver, :max_queue_length, :timeout])) and
         is_pid(receiver) and node(receiver) == node() and is_integer(queue_limit) and
         queue_limit in 1..10_000 and is_integer(timeout) and timeout in 1..60_000,
       do: {:ok, receiver, queue_limit, timeout},
       else: {:error, Error.new(:invalid_subscription)}
  end

  defp subscription_request(_, _), do: {:error, Error.new(:invalid_subscription)}

  defp open(opts) do
    client = Keyword.get(opts, :client)
    timeout = Keyword.get(opts, :timeout, 5000)

    if is_atom(client) and not is_nil(client) and is_integer(timeout) and timeout in 1..60_000 do
      case PortCall.invoke(client, :connect, [Keyword.drop(opts, [:client])]) do
        {:ok, handle} -> {:ok, %Session{client: client, handle: handle, timeout: timeout}}
        {:error, _} = error -> error
        _ -> {:error, Error.new(:invalid_transport_return)}
      end
    else
      {:error, Error.new(:transport_required)}
    end
  end

  defp native_options_request(session, message, options) do
    entered = System.monotonic_time(:millisecond)

    with :ok <- Session.validate(session),
         {:ok, timeout} <- inspection_timeout(options, session.timeout) do
      remaining = timeout - (System.monotonic_time(:millisecond) - entered)

      if remaining > 0,
        do: native_request(session, message, remaining),
        else: {:error, Error.new(:timeout)}
    end
  end

  defp native_options_ack(session, message, options) do
    case native_options_request(session, message, options) do
      {:ok, nil} -> :ok
      {:error, _} = error -> error
    end
  end

  defp native_ack(session, message, timeout) do
    case native_request(session, message, timeout) do
      {:ok, nil} -> :ok
      {:error, _} = error -> error
    end
  end

  defp native_request(session, message, timeout) do
    entered = System.monotonic_time(:millisecond)

    with :ok <- Session.validate(session),
         {:ok, timeout} <- inspection_timeout([timeout: timeout], session.timeout),
         {:ok, _} <- Wotex.Thread.OpenThread.Request.encode(message),
         :ok <- native_client(session) do
      remaining = timeout - (System.monotonic_time(:millisecond) - entered)

      if remaining > 0,
        do: native_exchange(session, message, remaining),
        else: {:error, Error.new(:timeout)}
    end
  end

  defp native_exchange(session, message, timeout) do
    started = System.monotonic_time()
    result = OpenThread.request(session.handle, message, timeout)

    :telemetry.execute(
      [:wotex, :thread, :request, :stop],
      %{duration: System.monotonic_time() - started},
      %{operation: message.type, result: if(match?({:ok, _}, result), do: :ok, else: :error)}
    )

    result
  end

  defp native_client(%Session{client: OpenThread}), do: :ok
  defp native_client(_), do: {:error, Error.new(:not_supported)}

  defp inspection_timeout([], timeout), do: {:ok, timeout}

  defp inspection_timeout([timeout: timeout], _) when is_integer(timeout) and timeout in 1..60_000,
    do: {:ok, timeout}

  defp inspection_timeout(_, _), do: {:error, Error.new(:invalid_options)}

  defp unique_options?([], _, _), do: true

  defp unique_options?([{key, _} | rest], seen, count)
       when is_atom(key) and not is_map_key(seen, key) and count < 64,
       do: unique_options?(rest, Map.put(seen, key, true), count + 1)

  defp unique_options?(_, _, _), do: false

  defp validate(message), do: Wotex.Thread.Address.validate_message(message)
end
