defmodule Wotex.CoAP.RuntimeNative do
  @moduledoc """
  Opens and closes the OSCORE connection of a subscription.

  A separate process does this, so that `Wotex.CoAP.RuntimeRelay` can stop it when the time is over. Closing first tells the
  device to stop, if there is time, and then always closes the connection.
  """

  alias Wotex.CoAP
  alias Wotex.CoAP.{Connection, Error, Subscription}
  alias Wotex.CoAP.Native.Connection, as: NativeConnection

  @doc false
  @spec start(pid(), reference(), map()) :: {pid(), reference()}
  def start(parent, generation, options) do
    {worker, monitor} =
      :erlang.spawn_opt(fn -> open(parent, generation, options) end, [:link, :monitor])

    {worker, monitor}
  end

  @doc false
  @spec close(CoAP.session() | nil, term(), integer()) :: :ok | {:error, Error.t()}
  def close(nil, _, _), do: :ok

  def close(session, subscription, deadline) do
    cancel(session, subscription, deadline - now())
  after
    abort(session)
  end

  defp cancel(session, nil, _), do: CoAP.disconnect(session)

  defp cancel(session, subscription, remaining) when remaining > 0,
    do: CoAP.unsubscribe(%{session | timeout: min(session.timeout, remaining)}, subscription)

  defp cancel(session, _, _) do
    CoAP.disconnect(session)
    {:error, Error.new(:deadline_exceeded)}
  end

  @doc false
  @spec abort(CoAP.session() | nil) :: :ok | {:error, Error.t()}
  def abort(nil), do: :ok

  def abort(%{pid: pid}) do
    case adapter(pid) do
      NativeConnection -> NativeConnection.abort(pid)
      Connection -> Connection.abort(pid)
      nil -> {:error, Error.new(:invalid_session)}
    end
  end

  def abort(_), do: {:error, Error.new(:invalid_session)}

  @doc false
  @spec valid_session?(term(), pid(), pid(), keyword()) :: boolean()
  def valid_session?(%{pid: pid, timeout: timeout} = value, worker, owner, options)
      when map_size(value) == 2 and is_pid(pid) and node(pid) == node() and timeout in 1..60_000 do
    with adapter when adapter in [Connection, NativeConnection] <- adapter(pid),
         {:ok, config} <- adapter_config(adapter, options),
         expected = %{owner: owner, creator: worker, host: config.host, port: config.port},
         {{:dictionary, :wotex_coap_route}, ^expected} <-
           :erlang.process_info(pid, {:dictionary, :wotex_coap_route}),
         do: true,
         else: (_ -> false)
  end

  def valid_session?(_, _, _, _), do: false

  @doc false
  @spec valid_subscription?(CoAP.session() | nil, term()) :: boolean()
  def valid_subscription?(%{pid: pid}, subscription) do
    with :ok <- Subscription.validate(subscription, pid),
         adapter when adapter in [Connection, NativeConnection] <- adapter(pid),
         do: subscription_marker?(pid, adapter, subscription.generation),
         else: (_ -> false)
  end

  def valid_subscription?(_, _), do: false

  defp adapter_config(Connection, options), do: Connection.config(options)

  defp adapter_config(NativeConnection, options) do
    case List.keytake(options, :scheme, 0) do
      {{:scheme, :coap}, rest} ->
        if Keyword.has_key?(rest, :scheme),
          do: {:error, Error.new(:invalid_options)},
          else: NativeConnection.config(rest)

      nil ->
        NativeConnection.config(options)

      _ ->
        {:error, Error.new(:invalid_options)}
    end
  end

  defp subscription_marker?(pid, Connection, generation),
    do:
      :erlang.process_info(pid, {:dictionary, :wotex_coap_owner}) ==
        {{:dictionary, :wotex_coap_owner}, {Connection, generation}}

  defp subscription_marker?(pid, NativeConnection, generation),
    do:
      :erlang.process_info(pid, {:dictionary, :wotex_coap_subscription}) ==
        {{:dictionary, :wotex_coap_subscription}, {NativeConnection, generation}}

  defp adapter(pid) do
    case :erlang.process_info(pid, {:dictionary, :wotex_coap_owner}) do
      {{:dictionary, :wotex_coap_owner}, {Connection, generation}}
      when is_reference(generation) ->
        Connection

      {{:dictionary, :wotex_coap_owner}, {NativeConnection, generation, admission}}
      when is_integer(generation) and is_reference(admission) ->
        NativeConnection

      _ ->
        nil
    end
  end

  defp open(parent, generation, options) do
    with remaining when remaining > 0 <- options.deadline - now(),
         config = Keyword.merge(options.connection_options, owner: parent, timeout: remaining),
         {:ok, session} <- CoAP.connect(config) do
      send(parent, {:runtime_session, generation, self(), session})

      receive do
        {:subscribe, ^generation} ->
          result = subscribe(session, options, parent)
          send(parent, {:runtime_subscribed, generation, self(), result})
          hold(generation)
      after
        max(options.deadline - now(), 0) ->
          send(
            parent,
            {:runtime_subscribed, generation, self(), {:error, Error.new(:deadline_exceeded)}}
          )

          hold(generation)
      end
    else
      {:error, _} = result ->
        send(parent, {:runtime_subscribed, generation, self(), result})
        hold(generation)

      _ ->
        send(
          parent,
          {:runtime_subscribed, generation, self(), {:error, Error.new(:deadline_exceeded)}}
        )

        hold(generation)
    end
  end

  defp subscribe(session, options, parent) do
    remaining = options.deadline - now()

    if remaining > 0,
      do:
        CoAP.subscribe(
          %{session | timeout: remaining},
          Map.merge(Map.get(options, :subscription_options, %{}), %{
            path: options.path,
            receiver: parent,
            renew: options.renew,
            max_queue_length: options.max_queue_length
          })
        ),
      else: {:error, Error.new(:deadline_exceeded)}
  end

  defp hold(generation) do
    receive do
      {:halt, ^generation} -> :ok
    end
  end

  defp now, do: System.monotonic_time(:millisecond)
end
