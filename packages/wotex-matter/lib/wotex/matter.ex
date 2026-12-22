defmodule Wotex.Matter do
  @moduledoc """
  Controls Matter devices: add them, read and write attributes, send commands, follow changes.

  Open a session with `connect/1` and close it with `disconnect/1`, or let
  `with_connection/2` do both. A session uses a `Wotex.Matter.Client`. The included one,
  `Wotex.Matter.Native`, runs the Matter SDK in a separate program that you build.

  | To | Call |
  | --- | --- |
  | Add a device | `commission_on_network/2` |
  | Let another controller add it | `open_commissioning_window/2` |
  | List the parts of a device | `discover_endpoints/3` |
  | Read | `read_attribute/3`, `read_paths/3`, `read_events/3` |
  | Change something | `write_attribute/4`, `invoke_command/4` |
  | Follow changes | `subscribe/2`, `unsubscribe/2` |

  `Wotex.Matter.Transport` does the same for a ConsumedThing, and
  `Wotex.Matter.Bridge.Connection` offers your Things to other controllers.

  A successful result means that the device accepted the request, not that it had a
  physical effect. Writes and commands are never repeated. If one fails with
  `effect: :unknown`, read the current state before you try again.

  Each request emits `[:wotex, :matter, :request, :stop]` with its duration and status,
  without values or credentials. Loading the package starts nothing.
  """

  import Kernel, except: [send: 2]
  alias Wotex.Matter.{AttributeReport, EndpointCatalogue, Error, EventReport, OnboardingMaterial}
  alias Wotex.Matter.{PathResults, PortCall, ReadPath, Session, Standalone}

  @operations [
    :read,
    :write,
    :invoke,
    :read_paths,
    :read_events,
    :subscribe,
    :unsubscribe,
    :commission_on_network,
    :open_commissioning_window
  ]
  @send_operations [:read, :write, :invoke, :read_paths]

  @doc "Lists the operations and limits of this package."
  @spec capabilities() :: %{
          operations: [
            :read
            | :write
            | :invoke
            | :read_paths
            | :read_events
            | :subscribe
            | :unsubscribe
            | :commission_on_network
            | :open_commissioning_window,
            ...
          ],
          transport: :explicit_client,
          bidirectional: true,
          reliable: false,
          ordered: false,
          multicast: false,
          qos_levels: [],
          max_payload_size: 65_536,
          connection_oriented: true,
          supports_streaming: true,
          discovery_capable: true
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
      supports_streaming: true,
      discovery_capable: true
    }

  @doc "Returns the `:oneshot` Runtime profile: reading, writing and Actions."
  @spec profile() :: Wotex.Runtime.BindingProfile.t()
  def profile do
    {:ok, profile} = profile(:oneshot)
    profile
  end

  @doc "Returns a Runtime profile. `:controller` adds observing and Events to `:oneshot`."
  @spec profile(:oneshot | :controller) ::
          {:ok, Wotex.Runtime.BindingProfile.t()} | {:error, Error.t()}
  def profile(mode) when mode in [:oneshot, :controller] do
    options =
      case mode do
        :oneshot ->
          [
            id: :matter,
            schemes: ["matter"],
            operations: [:readproperty, :writeproperty, :invokeaction],
            media_types: []
          ]

        :controller ->
          [
            id: :matter_controller,
            schemes: ["matter"],
            operations: [
              :readproperty,
              :writeproperty,
              :invokeaction,
              :observeproperty,
              :unobserveproperty,
              :subscribeevent,
              :unsubscribeevent
            ],
            media_types: []
          ]
      end

    case Wotex.Runtime.BindingProfile.new(options) do
      {:ok, profile} -> {:ok, profile}
      {:error, _} -> {:error, Error.new(:unsupported_profile)}
    end
  end

  def profile(_), do: {:error, Error.new(:unsupported_profile)}

  @doc "Opens a session with the module in `:client`. The other options belong to that client."
  @spec connect(term()) :: {:ok, Session.t()} | {:error, Error.t()}
  def connect(opts) when is_list(opts) do
    if Keyword.keyword?(opts), do: open(opts), else: {:error, Error.new(:invalid_options)}
  end

  def connect(_), do: {:error, Error.new(:invalid_options)}

  @doc "Sends one request as a map. The named functions below are easier to use."
  @spec send(Session.t(), map()) :: {:ok, term()} | {:error, Error.t()}
  def send(%Session{} = session, %{type: type} = message) when type in @send_operations do
    with :ok <- validate(message) do
      started = System.monotonic_time()
      result = PortCall.invoke(session.client, :request, [session.handle, message, session.timeout])

      :telemetry.execute(
        [:wotex, :matter, :request, :stop],
        %{duration: System.monotonic_time() - started},
        %{operation: type, result: if(match?({:ok, _}, result), do: :ok, else: :error)}
      )

      case result do
        {:error, error} when type in [:write, :write_property, :invoke, :call] ->
          {:error, Error.with_effect(error, :unknown)}

        {:ok, _} = result ->
          result

        {:error, _} = error ->
          error
      end
    end
  end

  def send(_, _), do: {:error, Error.new(:invalid_message)}

  @doc "Reads several attributes. Each has its own result or error, in the order you asked."
  @spec read_paths(Session.t(), [ReadPath.t() | map()], keyword()) ::
          {:ok, [map()]} | {:error, Error.t()}
  def read_paths(session, paths, options \\ [])

  def read_paths(%Session{} = session, paths, options) do
    with {:ok, paths} <- read_path_list(paths),
         {:ok, timeout} <- read_options(options, session.timeout) do
      started = System.monotonic_time()
      message = %{type: :read_paths, paths: Enum.map(paths, &Map.from_struct/1)}

      result =
        case PortCall.invoke(session.client, :request, [session.handle, message, timeout]) do
          {:ok, results} -> PathResults.normalize(paths, results)
          {:error, _} = error -> error
        end

      :telemetry.execute(
        [:wotex, :matter, :request, :stop],
        %{duration: System.monotonic_time() - started},
        %{operation: :read_paths, result: if(match?({:ok, _}, result), do: :ok, else: :error)}
      )

      result
    end
  end

  def read_paths(_, _, _), do: {:error, Error.new(:invalid_message)}

  @doc "Reads one attribute."
  @spec read_attribute(Session.t(), term(), keyword()) ::
          {:ok, AttributeReport.t()} | {:error, Error.t()}
  def read_attribute(session, address, options \\ []),
    do: Standalone.read_attribute(session, address, options)

  @doc "Writes one attribute. It is not repeated or read back."
  @spec write_attribute(Session.t(), term(), term(), keyword()) ::
          {:ok, map()} | {:error, Error.t()}
  def write_attribute(session, address, value, options \\ []),
    do: Standalone.write_attribute(session, address, value, options)

  @doc "Sends one command. It is never repeated."
  @spec invoke_command(Session.t(), term(), term(), keyword()) ::
          {:ok, map()} | {:error, Error.t()}
  def invoke_command(session, address, value, options \\ []),
    do: Standalone.invoke_command(session, address, value, options)

  @doc "Reads stored events. Each path has its own result and each event keeps its number."
  @spec read_events(Session.t(), list(), keyword()) ::
          {:ok, [%{path: term(), result: {:ok, EventReport.t()} | {:error, Error.t()}}]}
          | {:error, Error.t()}
  def read_events(session, paths, options \\ []),
    do: Standalone.read_events(session, paths, options)

  @doc "Lists the endpoints of a device. It takes several reads, so a change in between can show."
  @spec discover_endpoints(Session.t(), term(), keyword()) ::
          {:ok, EndpointCatalogue.t()} | {:error, Error.t()}
  def discover_endpoints(session, node, options \\ []),
    do: Standalone.discover_endpoints(session, node, options)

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

  @doc "Always returns an error. Use `subscribe/2` to receive changes."
  @spec receive(term(), term()) :: {:error, Error.t()}
  def receive(_, _), do: {:error, Error.new(:not_supported)}

  @doc "Always returns an error, because checking a device needs an address. Use `health_check/2`."
  @spec health_check(term()) :: {:error, Error.t()}
  def health_check(_), do: {:error, Error.new(:probe_required)}

  @doc "Checks that a device answers by reading the attribute you name."
  @spec health_check(Session.t(), term()) ::
          {:ok, AttributeReport.t()} | {:error, Error.t()}
  def health_check(%Session{} = session, address), do: read_attribute(session, address)

  def health_check(_, _), do: {:error, Error.new(:invalid_message)}

  @doc "Follows attributes or events and sends each report to `:receiver`."
  @spec subscribe(Session.t(), map()) ::
          {:ok, Wotex.Matter.Subscription.t()} | {:error, Error.t()}
  def subscribe(session, request), do: Standalone.subscribe(session, request)

  @doc "Ends a subscription. Use the session that created it."
  @spec unsubscribe(Session.t(), Wotex.Matter.Subscription.t()) ::
          :ok | {:error, Error.t()}
  def unsubscribe(session, subscription), do: Standalone.unsubscribe(session, subscription)

  @doc "Adds a device on the network, after checking its certificate and connecting to it securely."
  @spec commission_on_network(Session.t(), map()) ::
          {:ok, %{node_id: pos_integer(), fabric_id: pos_integer(), case: :established}}
          | {:error, Error.t()}
  def commission_on_network(session, request),
    do: Standalone.commission_on_network(session, request)

  @doc "Lets another controller add the device for a while. The returned codes are secret."
  @spec open_commissioning_window(Session.t(), map()) ::
          {:ok, OnboardingMaterial.t()} | {:error, Error.t()}
  def open_commissioning_window(session, request),
    do: Standalone.open_commissioning_window(session, request)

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

  defp validate(message), do: Wotex.Matter.Address.validate_message(message)

  defp read_path_list(paths) when is_list(paths) and length(paths) in 1..64 do
    result =
      Enum.reduce_while(paths, {:ok, []}, fn path, {:ok, acc} ->
        case ReadPath.new(path) do
          {:ok, path} -> {:cont, {:ok, [path | acc]}}
          {:error, _} = error -> {:halt, error}
        end
      end)

    case result do
      {:ok, paths} -> {:ok, Enum.reverse(paths)}
      error -> error
    end
  end

  defp read_path_list(_), do: {:error, Error.new(:invalid_path_batch)}

  defp read_options(options, default) when is_list(options) do
    if Keyword.keyword?(options) and
         length(Keyword.keys(options)) == length(Enum.uniq(Keyword.keys(options))) and
         Keyword.keys(options) -- [:timeout] == [] do
      timeout = Keyword.get(options, :timeout, default)

      if is_integer(timeout) and timeout in 1..60_000,
        do: {:ok, timeout},
        else: {:error, Error.new(:invalid_options)}
    else
      {:error, Error.new(:invalid_options)}
    end
  end

  defp read_options(_, _), do: {:error, Error.new(:invalid_options)}
end
