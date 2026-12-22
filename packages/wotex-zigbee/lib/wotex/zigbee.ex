defmodule Wotex.Zigbee do
  @moduledoc """
  Controls a Texas Instruments Zigbee coordinator over its serial port.

  Start with `open/1`, which checks the coordinator's identity and firmware
  version and returns a handle for the other functions:

      {:ok, handle} = Wotex.Zigbee.open(config)
      {:ok, result} = Wotex.Zigbee.interview(handle, interview, 5_000)
      :ok = Wotex.Zigbee.close(handle)

  ## Requests and answers

  A request returns `{:ok, reply}` once the coordinator accepts it. Delivery
  confirmations and device answers arrive later as `Wotex.Zigbee.Event` values;
  collect them with `drain_events/2`. Functions that return a result struct, such
  as `interview/3`, wait for those answers and collect them for you.

  ## Deadlines

  Each timeout is in milliseconds and cannot exceed the connection's
  `:timeout_ms`. If it expires after a request was sent, the connection closes,
  because the serial protocol cannot tell a late answer from the next one.

  ## What stays with your application

  This module never retries, reconnects, forms or resets a network, or decides
  whether an operation is allowed. It also cannot tell whether a device did what
  it reported.
  """

  alias Wotex.Zigbee.{
    Binding,
    ChannelMigration,
    Command,
    Config,
    Credentials,
    DataRequest,
    Downlinks,
    Error,
    Event,
    Firmware,
    Handle,
    Interview,
    KeyRotation,
    Network,
    Owner,
    PermitJoin,
    Reply,
    Routes
  }

  @type result(value) :: {:ok, value} | {:error, Error.t()}

  @doc """
  Opens the coordinator and links the connection to the calling process.

  The connection closes when the caller exits, for any reason, even if another
  process has a copy of the handle. To share a connection, supervise
  `child_spec/2` instead.
  """
  @spec open(Config.t()) :: result(Handle.t())
  def open(%Config{} = config), do: Owner.open(config)

  def open(_), do: {:error, %Error{kind: :invalid_config, operation: :open}}

  @doc """
  Returns a child specification for a supervised connection.

  The default restart policy is `:transient`; pass `:restart` to change it. Get the
  handle with `handle/1`.
  """
  @spec child_spec(Config.t(), keyword()) :: Supervisor.child_spec()
  def child_spec(%Config{} = config, options \\ []),
    do: Supervisor.child_spec({Owner, config}, Keyword.put_new(options, :restart, :transient))

  @doc "Returns the handle of a supervised connection."
  @spec handle(pid()) :: result(Handle.t())
  def handle(owner), do: Owner.handle(owner)

  @doc """
  Returns the firmware identity that was checked when the connection opened.

  A `nil` SHA-256 means that only the version was checked, not the installed image.
  See `Wotex.Zigbee.Firmware`.
  """
  @spec firmware(Handle.t()) :: result(Firmware.identity())
  def firmware(handle), do: Owner.call(handle, :firmware, [])

  @doc "Closes the connection. An error means that the serial adapter did not confirm cleanup."
  @spec close(Handle.t()) :: :ok | {:error, Error.t()}
  def close(handle), do: Owner.call(handle, :close, [])

  @doc """
  Identifies a device and reads its endpoints and basic attributes.

  The result is `:partial` if a step was rejected, timed out or returned something
  unexpected; `Wotex.Zigbee.Interview.Result` keeps what was learned and the issues
  found. Interviewing never joins or configures the device.

  Interview an address before sending it other requests. An address already queried
  on this connection is refused with `:correlation_exhausted`. Unrelated events stay
  in the queue for `drain_events/2`.
  """
  @spec interview(Handle.t(), Interview.t(), pos_integer()) :: result(Interview.Result.t())
  def interview(handle, request, timeout), do: Owner.call(handle, :interview, [request, timeout])

  @doc """
  Adds or removes a binding, so that a device sends a cluster to a new target.

  `Wotex.Zigbee.Binding.Result` holds the coordinator's reply and the device's
  status separately. A successful status means that the device accepted the change,
  not that it will send reports.

  The device's answer does not say which binding it refers to. Each combination of
  address and operation can therefore be used once per connection, with at most 256
  in total. The operation also ends when the route in `routes` expires.
  """
  @spec change_binding(Handle.t(), Routes.t(), Binding.t(), pos_integer()) ::
          result(Binding.Result.t())
  def change_binding(handle, routes, request, timeout),
    do: Owner.call(handle, :binding, [routes, request, timeout])

  @doc """
  Reads the coordinator's address, state, PAN, channel and associated devices.

  This takes two requests, so the readings are close together but not simultaneous.
  `Wotex.Zigbee.Network.Snapshot` says whether they agree. Nothing is changed, and
  no keys or counters are read.
  """
  @spec inspect_network(Handle.t(), pos_integer()) :: result(Network.Snapshot.t())
  def inspect_network(handle, timeout), do: Owner.call(handle, :network, [timeout])

  @doc """
  Opens the network to new devices for up to 254 seconds, or closes it with `0`.

  The network is read first and must match the request. `credentials` must then
  approve it for a limited time.

  The result says only that the coordinator accepted the request. Joining events
  report later changes but do not identify the request that caused them.
  """
  @spec permit_join(Handle.t(), Credentials.t(), PermitJoin.t(), pos_integer()) ::
          result(PermitJoin.Result.t())
  def permit_join(handle, credentials, request, timeout),
    do: Owner.call(handle, :permit_join, [credentials, request, timeout])

  @doc """
  Moves the network to another channel, then checks the listed devices.

  After the network is checked and `credentials` approves, the change is broadcast.
  Following the settling delay, each listed device is read once.
  `Wotex.Zigbee.ChannelMigration.Result` records what each one answered.

  Once the change is sent, the connection closes when the checks finish. Reconnect
  and interview your devices again. Devices that slept through the broadcast can
  remain on the old channel; nothing is rolled back or retried.

  Before using this, confirm that your firmware is the network manager and that the
  settling delay suits its broadcast timing.
  """
  @spec migrate_channel(
          Handle.t(),
          Credentials.t(),
          Routes.t(),
          ChannelMigration.t(),
          pos_integer()
        ) ::
          result(ChannelMigration.Result.t())
  def migrate_channel(handle, credentials, routes, request, timeout),
    do: Owner.call(handle, :channel_migration, [credentials, routes, request, timeout])

  @doc """
  Distributes a new network key, switches to it, then checks the listed devices.

  `credentials` approves the distribution and the switch separately, and writes the
  key through a one-use callback. The key never appears in a request, a result or
  stored state.

  `Wotex.Zigbee.KeyRotation.Result` always reports `activation: :unconfirmed`. The
  devices' answers do not show which key protected them.

  Once a key write is attempted, the connection closes when the checks finish. A
  failed send can still have changed the coordinator, and nothing is rolled back or
  retried.
  """
  @spec rotate_key(Handle.t(), Credentials.t(), Routes.t(), KeyRotation.t(), pos_integer()) ::
          result(KeyRotation.Result.t())
  def rotate_key(handle, credentials, routes, request, timeout),
    do: Owner.call(handle, :key_rotation, [credentials, routes, request, timeout])

  @doc "Asks for the IEEE address behind a network address. The answer arrives as an event."
  @spec ieee_address(Handle.t(), non_neg_integer(), pos_integer()) :: result(Reply.t())
  def ieee_address(handle, address, timeout) do
    with {:ok, frame} <- Command.ieee_address(address) do
      Owner.call(handle, :command, [frame, timeout])
    end
  end

  @doc "Asks for a device's node descriptor. The answer arrives as an event."
  @spec node_descriptor(Handle.t(), non_neg_integer(), pos_integer()) :: result(Reply.t())
  def node_descriptor(handle, address, timeout) do
    with {:ok, frame} <- Command.node_descriptor(address) do
      Owner.call(handle, :command, [frame, timeout])
    end
  end

  @doc "Asks for a device's active endpoints. The answer arrives as an event."
  @spec active_endpoints(Handle.t(), non_neg_integer(), pos_integer()) :: result(Reply.t())
  def active_endpoints(handle, address, timeout) do
    with {:ok, frame} <- Command.active_endpoints(address) do
      Owner.call(handle, :command, [frame, timeout])
    end
  end

  @doc "Asks for the descriptor of one endpoint. The answer arrives as an event."
  @spec simple_descriptor(Handle.t(), non_neg_integer(), pos_integer(), pos_integer()) ::
          result(Reply.t())
  def simple_descriptor(handle, address, endpoint, timeout) do
    with {:ok, frame} <- Command.simple_descriptor(address, endpoint) do
      Owner.call(handle, :command, [frame, timeout])
    end
  end

  @doc """
  Sends application data without checking the route.

  Prefer `send_routed_data/4`, which refuses an address that no longer belongs to
  the device. Choose a `transaction` that lets you recognize the later
  confirmation. `Wotex.Zigbee.ZCL` encodes the usual payloads.
  """
  @spec send_data(Handle.t(), DataRequest.t(), pos_integer()) :: result(Reply.t())
  def send_data(handle, %DataRequest{} = request, timeout) do
    if DataRequest.valid?(request) do
      with {:ok, frame} <-
             Command.data_request(
               request.route_address,
               request.destination_endpoint,
               request.source_endpoint,
               request.cluster,
               request.transaction,
               request.data,
               radius: request.radius,
               aps_ack: request.aps_ack,
               aps_security: request.aps_security
             ) do
        Owner.call(handle, :command, [frame, timeout])
      end
    else
      {:error, %Error{kind: :invalid_command, operation: :request}}
    end
  end

  def send_data(_, _, _),
    do: {:error, %Error{kind: :invalid_command, operation: :request}}

  @doc """
  Sends application data if the route table still maps the address to the device.

  The route is checked just before sending, and the operation ends when it expires.
  """
  @spec send_routed_data(Handle.t(), Routes.t(), DataRequest.t(), pos_integer()) ::
          result(Reply.t())
  def send_routed_data(handle, routes, request, timeout),
    do: Owner.call(handle, :routed, [routes, request, timeout])

  @doc """
  Sends a message that `Wotex.Zigbee.Downlinks.take/5` returned as ready.

  The message keeps its original expiry while it waits. If it expires before being
  sent, the connection stays open.
  """
  @spec send_queued_data(Handle.t(), Routes.t(), Downlinks.delivery(), pos_integer()) ::
          result(Reply.t())
  def send_queued_data(handle, routes, delivery, timeout),
    do: Owner.call(handle, :queued, [routes, delivery, timeout])

  @doc """
  Sends application data to a network address.

  Prefer `send_routed_data/4` with a `Wotex.Zigbee.DataRequest`, which records the
  device's IEEE address.
  """
  @spec send_data(
          Handle.t(),
          non_neg_integer(),
          pos_integer(),
          pos_integer(),
          non_neg_integer(),
          non_neg_integer(),
          binary(),
          pos_integer(),
          keyword()
        ) ::
          result(Reply.t())
  def send_data(
        handle,
        address,
        destination_endpoint,
        source_endpoint,
        cluster,
        transaction,
        data,
        timeout,
        options \\ []
      ) do
    with {:ok, frame} <-
           Command.data_request(
             address,
             destination_endpoint,
             source_endpoint,
             cluster,
             transaction,
             data,
             options
           ) do
      Owner.call(handle, :command, [frame, timeout])
    end
  end

  @doc """
  Removes and returns up to `count` queued events, oldest first.

  `dropped` counts events lost because the queue was full, and `framing_faults`
  counts serial data that could not be decoded. Both restart at zero on each call.
  """
  @spec drain_events(Handle.t(), pos_integer()) ::
          result(%{
            events: [Event.t()],
            dropped: non_neg_integer(),
            framing_faults: non_neg_integer()
          })
  def drain_events(handle, count), do: Owner.call(handle, :drain, [count])
end
