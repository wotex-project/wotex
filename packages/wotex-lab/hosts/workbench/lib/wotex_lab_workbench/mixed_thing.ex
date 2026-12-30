defmodule WotexLabWorkbench.MixedThing do
  @moduledoc """
  One mixed-room Thing. A private capability binds its Runtime transport to
  the generation. The room reads, the subscription delivers and only the
  bound policy may invoke the actuator.
  """

  @behaviour Wotex.Runtime.Transport
  use GenServer

  alias Wotex.Binding.{HTTP, MQTT}
  alias Wotex.Lab.Adapters.HTTP.ReqClient
  alias Wotex.Lab.Adapters.MQTT.EmqttClient
  alias Wotex.Lab.Adapters.Runtime.{NoSec, StaticRef}
  alias Wotex.Lab.Error
  alias Wotex.Runtime.{ConsumedThing, Request}
  alias WotexLabWorkbench.MixedSamples

  @doc "Starts a passive ledger linked to the owning room's lifetime."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts)

  @doc "Creates a ConsumedThing with exactly one configured binding."
  @spec consume(map(), map()) :: {:ok, ConsumedThing.t()} | {:error, term()}
  def consume(thing, profile) do
    with {:ok, binding, transport, credentials} <- binding(thing.key, profile),
         {:ok, token} <- GenServer.call(thing.pid, :token) do
      ConsumedThing.new(thing.td,
        profiles: [binding],
        transports: %{binding.id => {__MODULE__, {thing.pid, token, transport}}},
        credentials: credentials
      )
    end
  end

  defp binding("thermostat", room) do
    with {:ok, profile} <- HTTP.profile(),
         {:ok, config} <-
           HTTP.config(
             client: {ReqClient, %{receive_timeout: 1_000, tls_ca_certfile: room.http_ca}},
             max_response_bytes: 1_024,
             max_event_bytes: 1_024
           ) do
      {:ok, profile, HTTP.transport(config), {NoSec, nil}}
    end
  end

  defp binding("meter", profile) do
    with {:ok, config} <-
           MQTT.TransportConfig.new(
             EmqttClient,
             %{connect_timeout: 1_000, tls_ca_certfile: profile.mqtt_ca},
             read_timeout: 1_000,
             max_payload_bytes: 1_024
           ) do
      credentials = {StaticRef, %{references: %{"broker" => profile.id}, lookup: profile.lookup}}
      {:ok, MQTT.profile(), {MQTT.Transport, config}, credentials}
    end
  end

  defp binding("actuator", _),
    do: {:ok, Wotex.Modbus.profile(), {Wotex.Modbus.Transport, [timeout: 1_000]}, {NoSec, nil}}

  @doc "Binds the policy once, before the room accepts requests."
  @spec bind_policy(pid(), pid()) :: :ok | {:error, Error.t()}
  def bind_policy(pid, policy), do: GenServer.call(pid, {:bind, policy})

  @doc "Returns bounded readings and counters without route or client configuration."
  @spec stats(pid()) :: map()
  def stats(pid), do: GenServer.call(pid, :stats)

  @impl Wotex.Runtime.Transport
  def request(%Request{operation: operation} = req, context, {pid, token, {module, config}}) do
    with :ok <- GenServer.call(pid, {token, :allow, operation}) do
      case module.request(req, context, config) do
        {:ok, result} when operation == :readproperty ->
          with {:ok, sample} <- GenServer.call(pid, {token, :read, result.payload}) do
            {:ok, %{result | payload: sample.value, metadata: %{sample: sample}}}
          end

        {:error, %Wotex.Modbus.Error{effect: effect}} = error when operation == :invokeaction ->
          GenServer.call(pid, {token, :effect, effect})
          error

        {:error, _} = error ->
          GenServer.call(pid, {token, :lost})
          error

        reply ->
          reply
      end
    end
  end

  @impl Wotex.Runtime.Transport
  def subscribe(req, receiver, context, {pid, token, {module, config}}) do
    with :ok <- GenServer.call(pid, {token, :subscribe, receiver}) do
      module.subscribe(req, receiver, context, config)
    end
  end

  @impl Wotex.Runtime.Transport
  def unsubscribe(handle, req, context, {_, _, {module, config}}),
    do: module.unsubscribe(handle, req, context, config)

  @impl Wotex.Runtime.Transport
  def decode_frame(frame, req, {pid, token, {module, config}}) do
    case module.decode_frame(frame, req, config) do
      {:ok, value, _} ->
        with {:ok, sample} <- GenServer.call(pid, {token, :stream, value}) do
          {:ok, sample.value, %{sample: sample}}
        end

      {:error, _} = error ->
        GenServer.call(pid, {token, :lost})
        error

      :ignore ->
        :ignore
    end
  end

  @impl GenServer
  def init(opts) do
    ledger = MixedSamples.new(opts[:generation], opts[:thing], opts[:key])

    {:ok,
     %{
       owner: opts[:owner],
       monitor: Process.monitor(opts[:owner]),
       policy: nil,
       token: make_ref(),
       ledger: ledger,
       subscriber: nil,
       calls: 0,
       write_effect: nil,
       rejected: 0
     }}
  end

  @impl GenServer
  def handle_call(:token, {owner, _}, %{owner: owner} = s), do: {:reply, {:ok, s.token}, s}

  def handle_call({:bind, policy}, {owner, _}, %{owner: owner, policy: nil} = s)
      when is_pid(policy),
      do: {:reply, :ok, %{s | policy: policy}}

  def handle_call(:stats, _, s) do
    view = MixedSamples.view(s.ledger, System.system_time(:millisecond))

    values =
      case view.samples do
        [point | _] -> %{point.property => point.value}
        [] -> %{}
      end

    {:reply,
     Map.merge(view, %{
       state: values,
       handler_calls: s.calls,
       write_effect: s.write_effect,
       rejected: s.rejected,
       subscriptions: if(s.subscriber, do: 1, else: 0)
     }), s}
  end

  def handle_call({t, :allow, op}, {caller, _}, %{token: t} = s)
      when (op == :readproperty and caller == s.owner) or
             (op == :invokeaction and caller == s.policy and s.ledger.transport == :modbus) do
    if Process.alive?(s.owner), do: {:reply, :ok, %{s | calls: s.calls + 1}}, else: refuse(s)
  end

  def handle_call({t, :subscribe, receiver}, _, %{token: t, subscriber: nil} = s),
    do: {:reply, :ok, %{s | subscriber: {receiver, Process.monitor(receiver)}}}

  def handle_call({t, :effect, effect}, {pid, _}, %{token: t, policy: pid} = s),
    do: {:reply, :ok, lost(%{s | write_effect: effect})}

  def handle_call({t, :lost}, _, %{token: t} = s),
    do: {:reply, :ok, lost(s)}

  def handle_call({t, mode, value}, {caller, _}, %{token: t} = s)
      when (mode == :read and caller == s.owner) or
             (mode == :stream and caller == elem(s.subscriber, 0)) do
    case MixedSamples.admit(s.ledger, value, mode, System.system_time(:millisecond)) do
      {:error, reason, ledger} ->
        {:reply, {:error, reason}, %{s | ledger: ledger, rejected: s.rejected + 1}}

      {:duplicate, _, ledger} when mode == :stream ->
        {:reply, :ignore, %{s | ledger: ledger}}

      {_, sample, ledger} ->
        {:reply, {:ok, sample}, %{s | ledger: ledger}}
    end
  end

  def handle_call(_, _, s), do: refuse(s)

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _, _}, %{monitor: ref} = s), do: {:stop, :normal, s}

  def handle_info({:DOWN, ref, :process, _, _}, %{subscriber: {_, ref}} = s),
    do: {:noreply, lost(%{s | subscriber: nil})}

  defp lost(s), do: put_in(s.ledger.gap, true)

  defp refuse(s),
    do: {:reply, {:error, Error.new(:invalid_transport_context, :room, "Operation refused")}, s}
end
