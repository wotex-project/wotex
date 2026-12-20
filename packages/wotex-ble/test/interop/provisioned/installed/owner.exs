defmodule Wotex.BLE.Check.Provisioned.Owner do
  @moduledoc false

  alias Wotex.BLE
  alias Wotex.BLE.{Address, BlueZ, Peer}
  alias Wotex.BLE.Check.Provisioned.{Access, Processes, Witness}
  alias Wotex.Runtime.Implementation.Lifecycle

  @root "/opt/ble/"
  @host "output/bin/wotex-ble-host"
  @guardian "output/bin/wotex-ble-guardian"

  @spec open(map()) :: tuple()
  def open(%{key: %{generation: 1}, state: %{state: :admitted}} = context), do: acquire(context)
  def open(_), do: {:error, :stale_generation}

  defp acquire(%{state: %{state: phase}} = context) do
    with true <- self() == context.owner,
         :ok <- :atomics.compare_exchange(context.permission, 2, 0, 1) do
      start(context, phase)
    else
      false -> {:error, :invalid_owner}
      _ -> {:error, :stale_generation}
    end
  end

  defp start(context, phase) do
    start = Witness.now()
    deadline = start + limits(context)["startup_ms"]
    prior = Processes.running()
    initial = Witness.sample()

    case Access.reobserve(context) do
      {:ok, deployment} ->
        begin = if phase == :admitted, do: step!(context, :start), else: context
        connect(begin, deployment, prior, initial, start, deadline)

      {:error, %{code: error}} when phase == :admitted ->
        {:error, error, step!(context, :revalidation_failed, error)}

      {:error, error} when phase == :admitted and is_atom(error) ->
        {:error, error, step!(context, :revalidation_failed, error)}

      {:error, error} ->
        stopped(context, prior, initial, error)
    end
  end

  @spec replace(map(), map()) :: tuple()
  def replace(previous, candidate) do
    true = self() == previous.owner and self() == candidate.owner
    old = {previous.state, previous.plan}
    next = {candidate.state, candidate.plan}

    # A pure lifecycle value can be copied. Consume each confirmed release once.
    with {:ok, basis} <- Access.current(candidate),
         {:ok, _, starting} <- Lifecycle.replace(old, next, basis),
         0 <- :atomics.get(candidate.permission, 2),
         :ok <- :atomics.compare_exchange(previous.permission, 2, 3, 4) do
      acquire(%{candidate | state: starting})
    else
      {:error, _} = error -> error
      _ -> {:error, :stale_generation}
    end
  end

  defp connect(context, deployment, prior, initial, start, deadline) do
    opts = options!(context, deployment)

    case Access.check(context, deployment) do
      :ok ->
        remaining =
          min(deadline - Witness.now(), horizon(context) - System.system_time(:millisecond))

        timeout = min(limits(context)["request_ms"], remaining)

        if timeout > 0 do
          case BLE.connect([timeout: timeout] ++ opts) do
            {:ok, session} ->
              ready!(context, session, prior, initial, start, deadline)

            {:error, error} ->
              stopped(context, prior, initial, error)
          end
        else
          stopped(context, prior, initial, :deadline_exceeded)
        end

      {:error, error} ->
        stopped(context, prior, initial, error)
    end
  end

  defp options!(context, deployment) do
    config = context.plan.configuration
    %{"ownership" => "borrowed", "type" => "public"} = config

    {:ok, peer} =
      Peer.new(%{adapter: config["adapter"], address: config["address"], address_type: :public})

    [
      client: BlueZ,
      lifecycle: :persistent,
      connection: :borrowed,
      peer: peer,
      bus_address: config["bus"],
      executable: @root <> @host,
      executable_sha256: Map.fetch!(deployment.members, @host),
      guardian: @root <> @guardian,
      guardian_sha256: Map.fetch!(deployment.members, @guardian)
    ]
  end

  defp ready!(context, session, prior, initial, start, deadline) do
    elapsed = Witness.now() - start

    try do
      proof = Processes.observe!(prior)
      current = Witness.sample()
      [sender] = current.senders -- initial.senders
      true = Enum.any?(Witness.since!(initial, current), &(&1["sender"] == sender))
      :ok = Access.check(context, context.approval.deployment)
      true = Witness.now() < deadline
      :ok = :atomics.compare_exchange(context.permission, 2, 1, 2)

      route =
        context
        |> step!(:ready)
        |> Map.merge(%{
          session: session,
          proof: proof,
          sender: sender,
          opening_ms: elapsed,
          stream: nil,
          stream_epoch: 0,
          address: nil,
          characteristic: nil
        })

      {:ok, route}
    rescue
      error ->
        BLE.disconnect(session)
        reraise error, __STACKTRACE__
    end
  end

  defp stopped(context, prior, initial, error) do
    state =
      if context.state.state == :admitted do
        step!(context, :revalidation_failed, :artifact_unverified)
      else
        failed = step!(context, :failure, :startup_failed, :pending)

        Witness.await!(
          fn peer ->
            Processes.running() == prior and peer.senders == initial.senders and
              peer.subscriptions == initial.subscriptions
          end,
          Witness.now() + limits(context)["shutdown_ms"]
        )

        :ok = :atomics.compare_exchange(context.permission, 2, 1, 3)
        step!(failed, :cleanup_confirmed, nil, :confirmed_local)
      end

    {:error, error, state}
  end

  @spec discover!(map()) :: map()
  def discover!(route) do
    :ok = authorize(route, :discover)

    {:ok, %{characteristics: [item], generation: generation, cursor: nil}} =
      BLE.discover(route.session)

    config = route.plan.configuration
    true = item.generation == generation

    true =
      item.service_uuid == config["service"] and
        item.characteristic_uuid == config["characteristic"]

    true = item.handle == config["handle"] and item.object_path == config["path"]
    true = item.flags == ~w(read write write-without-response notify)

    {:ok, address} =
      Address.new(%{
        service: item.service_uuid,
        characteristic: item.characteristic_uuid,
        object_path: item.object_path,
        handle: item.handle,
        generation: generation
      })

    %{route | address: address, characteristic: item}
  end

  @spec health(map()) :: tuple()
  def health(route) do
    with :ok <- authorize(route, :health), do: BLE.health_check(route.session)
  end

  @spec read(map()) :: tuple()
  def read(route) do
    with :ok <- authorize(route, :read), do: BLE.read(route.session, route.address)
  end

  @spec write(map(), byte(), :request | :command) :: tuple()
  def write(route, value, mode) when mode in [:request, :command] and value in 0..255 do
    operation = if mode == :request, do: :write, else: :command
    option = if mode == :request, do: :with_response, else: :without_response

    with :ok <- authorize(route, operation) do
      BLE.write(route.session, route.address, <<value>>, write_mode: option)
    end
  end

  @spec subscribe!(map()) :: map()
  def subscribe!(route) do
    {:ok, subscribed} = subscribe(route)
    subscribed
  end

  @spec subscribe(map()) :: tuple()
  def subscribe(%{stream: nil} = route) do
    with :ok <- authorize(route, :subscribe), :ok <- advance_stream(route) do
      {:ok, subscription} =
        BLE.subscribe(
          route.session,
          %{address: route.address, value_type: :uint8, mode: :notify, max_queue_length: 4}
        )

      {:ok, %{route | stream: subscription, stream_epoch: route.stream_epoch + 1}}
    end
  end

  def subscribe(_), do: {:error, :stale_generation}

  @spec unsubscribe!(map()) :: map()
  def unsubscribe!(%{stream: %{reference: _}} = route) do
    :ok = authorize(route, :unsubscribe)
    :ok = advance_stream(route)
    :ok = BLE.unsubscribe(route.session, route.stream)
    %{route | stream: nil, stream_epoch: route.stream_epoch + 1}
  end

  defp advance_stream(%{permission: permission, stream_epoch: epoch}) do
    case :atomics.compare_exchange(permission, 3, epoch, epoch + 1) do
      :ok -> :ok
      _ -> {:error, :stale_generation}
    end
  end

  @spec deliver(map(), term(), term()) :: tuple()
  def deliver(
        %{key: key, stream: %{reference: ref}, characteristic: item} = route,
        {key, ref},
        {:wotex_ble, ref,
         {:ok, value,
          %{
            characteristic: item,
            source: :bluez_value_change,
            effective_mode: :notify,
            requested_mode: :notify
          }}}
      ) do
    report(route, {:ok, value})
  end

  def deliver(
        %{key: key, stream: %{reference: ref}} = route,
        {key, ref},
        {:wotex_ble, ref, {:error, %BLE.Error{}} = error}
      ),
      do: report(route, error)

  def deliver(_, _, _), do: {:error, :stale_generation}

  defp report(route, result) do
    if route.stream_epoch == :atomics.get(route.permission, 3) do
      with :ok <- authorize(route, :subscribe), do: result
    else
      {:error, :stale_generation}
    end
  end

  defp authorize(%{owner: owner, state: %{state: :ready}} = route, operation)
       when owner == self() do
    config = route.plan.configuration

    with true <- :atomics.get(route.permission, 2) == 2,
         true <- allowed_resource?(config, operation, route),
         true <- System.system_time(:millisecond) + route.session.timeout < horizon(route),
         true <- Atom.to_string(operation) in route.approval.workload["operations"] do
      Access.check(route, route.approval.deployment)
    else
      false -> {:error, :unavailable}
    end
  end

  defp authorize(_, _), do: {:error, :unavailable}

  defp allowed_resource?(_, operation, _) when operation in [:health, :discover], do: true

  defp allowed_resource?(config, _, %{
         address: %Address{generation: generation} = address,
         characteristic: %{generation: generation}
       }) do
    address.object_path == config["path"] and address.handle === config["handle"] and
      address.service == config["service"] and address.characteristic == config["characteristic"] and
      is_nil(address.native_route)
  end

  defp allowed_resource?(_, _, _), do: false

  @spec close!(map(), atom()) :: map()
  def close!(route, why \\ :drain) do
    deadline = Witness.now() + limits(route)["shutdown_ms"]
    true = if why == :owner_lost, do: not Process.alive?(route.owner), else: self() == route.owner
    :ok = :atomics.compare_exchange(route.permission, 2, 2, 3)

    draining =
      case why do
        :owner_lost ->
          step!(route, :owner_lost, :owner_lost, :pending)

        :effect_unknown ->
          step!(route, :transport_lost, :effect_unknown, :pending)

        type when type in [:drain, :revoke] ->
          step!(route, type)
      end

    if why != :owner_lost do
      :ok = BLE.disconnect(route.session)
    end

    Witness.await!(
      fn peer ->
        route.sender not in peer.senders and route.sender not in peer.subscriptions and
          Processes.retired?(route.proof)
      end,
      deadline
    )

    step!(draining, :cleanup_confirmed, nil, :confirmed_local)
  end

  defp step!(context, type, reason \\ nil, cleanup \\ nil) do
    {:ok, state} =
      Lifecycle.transition(
        context.state,
        %{type: type, instance_key: context.key, reason: reason, cleanup_outcome: cleanup}
      )

    %{context | state: state}
  end

  defp horizon(context),
    do: min(context.approval.expiry, context.plan.admission.value["valid_until_ms"])

  defp limits(context), do: context.plan.admission.value["limits"]
end
