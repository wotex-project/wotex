defmodule Wotex.Zigbee.Owner.Administration do
  @moduledoc false

  # Channel and key changes inside `Wotex.Zigbee.Owner`. All functions run in the owner process
  # and take and return its state; `state.migration` holds the change that is under way.
  #
  #     channel: before -> move -> settle -> after -> peer
  #     key:     before -> move -> distribute -> before_switch -> switch -> settle -> after -> peer
  #
  # `before`, `before_switch` and `after` read the network, and `peer` asks each device. The
  # credentials are asked for permission just before each change is sent.

  alias Wotex.Zigbee.{
    ChannelMigration,
    Credentials,
    Error,
    Event,
    Frame,
    KeyRotation,
    Reply,
    Routes
  }

  alias Wotex.Zigbee.ChannelMigration.Flow, as: MigrationFlow
  alias Wotex.Zigbee.Credentials.{KeyCall, PortCall}
  alias Wotex.Zigbee.KeyRotation.Flow, as: RotationFlow
  alias Wotex.Zigbee.KeyRotation.Wire, as: RotationWire
  alias Wotex.Zigbee.Network.Flow, as: NetworkFlow
  alias Wotex.Zigbee.Owner.Serial
  alias Wotex.Zigbee.PeerProbe.Flow, as: ProbeFlow

  @type request :: ChannelMigration.t() | KeyRotation.t()

  # The owner's state while a change is under way, after a step, and after the last one.
  @typep running :: %{:epoch => reference(), :migration => map(), optional(atom()) => term()}
  @typep next :: %{:migration => map() | nil, :pending => map() | nil, optional(atom()) => term()}
  @typep finished :: %{:migration => nil, :pending => nil, optional(atom()) => term()}

  @doc false
  # The deadline, or the moment when the first route expires if that is earlier.
  @spec custody(Routes.t(), request(), reference(), integer()) ::
          {:ok, integer()} | {:error, Error.t()}
  def custody(routes, request, epoch, deadline) do
    now = System.monotonic_time(:millisecond)

    Enum.reduce_while(request.peers, {:ok, deadline}, fn peer, {:ok, bounded} ->
      case Routes.check_peer(routes, peer.peer_ieee, peer.route_address, epoch, now) do
        {:ok, expiry} -> {:cont, {:ok, min(bounded, expiry)}}
        error -> {:halt, error}
      end
    end)
  end

  @doc false
  @spec tokens(map(), request()) :: {:ok, [byte()]} | :correlation_exhausted
  def tokens(state, request) do
    tokens = Enum.reject(0..255, &MapSet.member?(state.used_tokens, &1))
    count = length(request.peers)

    if length(tokens) >= count,
      do: {:ok, Enum.take(tokens, count)},
      else: :correlation_exhausted
  end

  @doc false
  @spec start(map(), Credentials.t(), Routes.t(), request(), integer(), [byte()], GenServer.from()) ::
          {:noreply, map()} | {:stop, :normal, map()}
  def start(state, credentials, routes, request, deadline, tokens, from) do
    reference = make_ref()
    kind = if match?(%KeyRotation{}, request), do: :key_rotation, else: :channel_migration

    flow =
      if kind == :key_rotation,
        do: RotationFlow.new(request, state.epoch, tokens),
        else: MigrationFlow.new(request, state.epoch, tokens)

    migration = %{
      flow: flow,
      kind: kind,
      network_flow: NetworkFlow.new(state.epoch),
      phase: :before,
      credentials: credentials,
      routes: routes,
      dispatched: false,
      from: from,
      reference: reference,
      monitor: Process.monitor(elem(from, 0)),
      timer: Serial.timer({:migration_timeout, reference}, deadline),
      settle_timer: nil,
      peer_timer: nil,
      peer_reference: nil,
      peer_deadline: nil,
      dispatch_deadline: nil,
      deadline: deadline
    }

    next = write(%{state | migration: migration})
    if next.mode == :failed, do: {:stop, :normal, next}, else: {:noreply, next}
  end

  defp write(state) do
    cond do
      not Process.alive?(elem(state.migration.from, 0)) ->
        finish(state, :coordinator_lost, true)

      Serial.expired?(state.migration.deadline) ->
        finish(state, :timeout, state.pending != nil)

      true ->
        issue_frame(state)
    end
  end

  defp issue_frame(state) do
    if state.migration.kind == :key_rotation and state.migration.phase == :move,
      do: issue_key_update(state),
      else: issue_public_frame(state)
  end

  defp issue_public_frame(state) do
    {:ok, frame} = frame_for(state.migration)
    deadline = state.migration.peer_deadline || state.migration.deadline

    write_deadline =
      if state.migration.phase in [:move, :switch],
        do: state.migration.dispatch_deadline,
        else: deadline

    case Serial.write_once(state, frame, write_deadline) do
      :ok ->
        %{
          state
          | pending: %{subsystem: frame.subsystem, id: frame.id, deadline: deadline},
            migration: %{
              state.migration
              | dispatched: state.migration.dispatched or frame.id in [0x37, 0x4F]
            }
        }

      {:refused, kind} ->
        finish(state, kind, false)

      {:failed, kind} ->
        finish(state, kind, true)
    end
  end

  defp frame_for(%{phase: phase, network_flow: flow})
       when phase in [:before, :before_switch, :after],
       do: NetworkFlow.command(flow)

  defp frame_for(%{phase: :move, flow: flow}), do: ChannelMigration.frame(flow.request)
  defp frame_for(%{phase: :switch, flow: flow}), do: {:ok, RotationWire.switch(flow.request)}
  defp frame_for(%{phase: :peer, flow: flow}), do: ProbeFlow.command(flow.probes)

  @doc false
  @spec accept_reply(map(), Frame.t()) :: map()
  def accept_reply(%{migration: %{phase: phase}} = state, frame)
      when phase in [:before, :before_switch, :after] do
    case NetworkFlow.admit(
           state.migration.network_flow,
           frame.payload,
           System.monotonic_time(:millisecond)
         ) do
      {:ok, flow} ->
        migration = %{state.migration | network_flow: flow}
        progress_readings(%{state | migration: migration, pending: nil})

      {:error, _} ->
        finish(state, :invalid_frame, true)
    end
  end

  def accept_reply(state, %Frame{payload: <<status>>} = frame) do
    reply = %Reply{subsystem: frame.subsystem, id: frame.id, status: status, payload: frame.payload}
    state = %{state | pending: nil}

    case state.migration.phase do
      :move ->
        flow = %{state.migration.flow | admission: reply}
        progress_move(%{state | migration: %{state.migration | flow: flow}})

      :peer ->
        flow = %{state.migration.flow | probes: ProbeFlow.admit(state.migration.flow.probes, reply)}
        progress_peer(%{state | migration: %{state.migration | flow: flow}})

      :switch ->
        flow = %{state.migration.flow | switch: reply}
        progress_key_switch(%{state | migration: %{state.migration | flow: flow}})
    end
  end

  def accept_reply(state, _), do: finish(state, :invalid_frame, true)

  defp lifetime(state) do
    cond do
      not Process.alive?(elem(state.migration.from, 0)) -> :coordinator_lost
      Serial.expired?(state.migration.deadline) -> :timeout
      true -> :ok
    end
  end

  defp progress_readings(state) do
    case lifetime(state) do
      :ok -> advance_readings(state)
      kind -> finish(state, kind, true)
    end
  end

  defp advance_readings(state) do
    case NetworkFlow.advance(state.migration.network_flow) do
      {:next, _} ->
        write(state)

      {:done, snapshot} ->
        phase = state.migration.phase
        flow = Map.put(state.migration.flow, phase, snapshot)
        state = %{state | migration: %{state.migration | flow: flow}}

        if matches?(state.migration.kind, flow.request, snapshot, phase),
          do: complete_readings(state, phase),
          else: finish(state, snapshot.issue || :network_mismatch, false)
    end
  end

  defp complete_readings(state, :before), do: authorize(state)
  defp complete_readings(state, :before_switch), do: authorize(state)
  defp complete_readings(state, :after), do: start_peer(state)

  defp authorize(state) do
    now = System.monotonic_time(:millisecond)

    cond do
      not Process.alive?(elem(state.migration.from, 0)) ->
        finish(state, :coordinator_lost, true)

      now >= state.migration.deadline ->
        finish(state, :timeout, false)

      true ->
        call_authority(state, now)
    end
  end

  defp call_authority(state, now) do
    context = context(state, now)

    authorization =
      PortCall.authorize(state.migration.credentials, context, context.deadline_ms - now)

    case lifetime(state) do
      :ok -> dispatch(state, authorization)
      :timeout -> finish(state, :timeout, false)
      kind -> finish(state, kind, true)
    end
  end

  defp context(state, now) do
    context = %{
      operation: state.migration.kind,
      request: state.migration.flow.request,
      network: Map.get(state.migration.flow, state.migration.phase, state.migration.flow.before),
      owner_epoch: state.epoch,
      now_ms: now,
      deadline_ms: state.migration.deadline
    }

    if state.migration.kind == :key_rotation,
      do:
        Map.merge(context, %{
          phase: if(state.migration.phase == :before_switch, do: :switch, else: :update),
          update: state.migration.flow.admission
        }),
      else: context
  end

  defp dispatch(%{migration: %{kind: :key_rotation}} = state, result),
    do: dispatch_rotation(state, result)

  defp dispatch(state, result), do: dispatch_move(state, result)

  defp dispatch_move(state, {:error, kind}), do: finish(state, kind, false)

  defp dispatch_move(state, {:ok, horizon}) do
    request = state.migration.flow.request
    deadline = min(state.migration.deadline, horizon)

    case custody(state.migration.routes, request, state.epoch, deadline) do
      {:ok, bounded} ->
        dispatch_deadline = min(bounded, horizon - request.settle_ms)

        if Serial.expired?(dispatch_deadline),
          do: finish(state, :timeout, false),
          else: write_move(state, bounded, dispatch_deadline)

      {:error, error} ->
        finish(state, error.kind, false)
    end
  end

  defp write_move(state, deadline, dispatch_deadline) do
    Process.cancel_timer(state.migration.timer)
    tokens = Enum.map(state.migration.flow.probes.peers, & &1.token)
    used = Enum.reduce(tokens, state.used_tokens, &MapSet.put(&2, &1))

    migration = %{
      state.migration
      | phase: :move,
        credentials: nil,
        dispatch_deadline: dispatch_deadline,
        deadline: deadline,
        timer: Serial.timer({:migration_timeout, state.migration.reference}, deadline)
    }

    write(%{state | migration: migration, used_tokens: used})
  end

  defp progress_move(state) do
    case lifetime(state) do
      :ok ->
        if state.migration.flow.admission.status == 0,
          do: settle_change(state),
          else: finish(state, :status_failure, false)

      kind ->
        finish(state, kind, true)
    end
  end

  defp settle(state) do
    timer =
      Process.send_after(
        self(),
        {:migration_settled, state.migration.reference},
        state.migration.flow.request.settle_ms
      )

    %{state | migration: %{state.migration | phase: :settle, settle_timer: timer}}
  end

  @doc false
  @spec read_after(running()) :: next()
  def read_after(state) do
    migration = %{state.migration | phase: :after, network_flow: NetworkFlow.new(state.epoch)}
    write(%{state | migration: migration})
  end

  defp start_peer(state) do
    reference = make_ref()

    deadline =
      min(
        state.migration.deadline,
        System.monotonic_time(:millisecond) + state.migration.flow.request.peer_timeout_ms
      )

    migration = %{
      state.migration
      | phase: :peer,
        peer_reference: reference,
        peer_deadline: deadline,
        peer_timer: Serial.timer({:migration_peer_timeout, reference}, deadline)
    }

    write(%{state | migration: migration})
  end

  @doc false
  @spec known_source?(map(), Event.t()) :: boolean()
  def known_source?(state, %Event{kind: :af_incoming} = event),
    do:
      match?(
        {:ok, _},
        Routes.resolve(state.migration.routes, event, System.monotonic_time(:millisecond))
      )

  def known_source?(_, _), do: true

  @doc false
  @spec progress_peer(map()) :: map()
  def progress_peer(state) do
    case lifetime(state) do
      :ok ->
        if Serial.expired?(state.migration.peer_deadline),
          do: expire_peer(state),
          else: advance_probe(state)

      kind ->
        finish(state, kind, true)
    end
  end

  @doc false
  @spec expire_peer(map()) :: map()
  def expire_peer(state) do
    if state.pending != nil or Serial.expired?(state.migration.deadline) do
      finish(state, :timeout, true)
    else
      {phase, probes} = ProbeFlow.finish_peer(state.migration.flow.probes, :timeout)
      advance_peer(state, {phase, %{state.migration.flow | probes: probes}})
    end
  end

  defp advance_peer(state, {:waiting, _}), do: state

  defp advance_peer(state, {phase, flow}) do
    Process.cancel_timer(state.migration.peer_timer)
    state = %{state | migration: %{state.migration | flow: flow, peer_deadline: nil}}
    if phase == :done, do: finish(state, nil, false), else: start_peer(state)
  end

  defp advance_probe(state) do
    {phase, probes} = ProbeFlow.advance(state.migration.flow.probes)
    advance_peer(state, {phase, %{state.migration.flow | probes: probes}})
  end

  defp matches?(:key_rotation, request, snapshot, _),
    do: KeyRotation.matches_snapshot?(request, snapshot)

  defp matches?(:channel_migration, request, snapshot, phase),
    do: ChannelMigration.matches_snapshot?(request, snapshot, phase)

  defp issue_key_update(state) do
    now = System.monotonic_time(:millisecond)
    deadline = state.migration.dispatch_deadline

    if now >= deadline do
      finish(state, :timeout, false)
    else
      context = context(state, now)

      writer = fn key ->
        frame = RotationWire.update(state.migration.flow.request, key)
        Serial.write_once(state, frame, deadline)
      end

      result =
        KeyCall.dispatch(
          state.migration.credentials,
          context,
          deadline - now,
          deadline,
          elem(state.migration.from, 0),
          writer
        )

      if Process.alive?(elem(state.migration.from, 0)),
        do: finish_key_dispatch(state, result),
        else: finish(state, :coordinator_lost, true)
    end
  end

  defp finish_key_dispatch(state, result) do
    case result do
      :ok ->
        state = %{
          state
          | migration: %{state.migration | dispatched: true},
            pending: %{subsystem: 5, id: 0x4E, deadline: state.migration.deadline}
        }

        case lifetime(state) do
          :ok -> state
          kind -> finish(state, kind, true)
        end

      {:refused, kind} ->
        finish(state, kind, false)

      {:failed, kind} ->
        finish(state, kind, true)
    end
  end

  defp dispatch_rotation(state, {:error, kind}), do: finish(state, kind, false)

  defp dispatch_rotation(state, {:ok, horizon}) do
    request = state.migration.flow.request
    switching = state.migration.phase == :before_switch
    reserve = request.settle_ms + if(switching, do: 0, else: request.distribution_ms)
    deadline = min(state.migration.deadline, horizon)

    case custody(state.migration.routes, request, state.epoch, deadline) do
      {:ok, bounded} ->
        dispatch = bounded - reserve

        if Serial.expired?(dispatch),
          do: finish(state, :timeout, false),
          else: write_rotation(state, bounded, dispatch, switching)

      {:error, error} ->
        finish(state, error.kind, false)
    end
  end

  defp write_rotation(state, deadline, dispatch, switching) do
    Process.cancel_timer(state.migration.timer)
    tokens = Enum.map(state.migration.flow.probes.peers, & &1.token)
    used = Enum.reduce(tokens, state.used_tokens, &MapSet.put(&2, &1))

    migration = %{
      state.migration
      | phase: if(switching, do: :switch, else: :move),
        deadline: deadline,
        dispatch_deadline: dispatch,
        timer: Serial.timer({:migration_timeout, state.migration.reference}, deadline)
    }

    write(%{state | migration: migration, used_tokens: used})
  end

  defp settle_change(%{migration: %{kind: :key_rotation}} = state) do
    timer =
      Process.send_after(
        self(),
        {:migration_settled, state.migration.reference},
        state.migration.flow.request.distribution_ms
      )

    %{state | migration: %{state.migration | phase: :distribute, settle_timer: timer}}
  end

  defp settle_change(state), do: settle(state)

  @doc false
  @spec read_before_switch(running()) :: next()
  def read_before_switch(state) do
    migration = %{
      state.migration
      | phase: :before_switch,
        network_flow: NetworkFlow.new(state.epoch)
    }

    write(%{state | migration: migration})
  end

  defp progress_key_switch(state) do
    case lifetime(state) do
      :ok ->
        if state.migration.flow.switch.status == 0,
          do: settle(%{state | migration: %{state.migration | credentials: nil}}),
          else: finish(state, :status_failure, false)

      kind ->
        finish(state, kind, true)
    end
  end

  @doc false
  @spec result(map(), atom()) :: ChannelMigration.Result.t() | KeyRotation.Result.t()
  def result(state, kind) do
    migration = state.migration

    flow =
      if migration.phase in [:before, :before_switch, :after] and
           Map.get(migration.flow, migration.phase) == nil do
        Map.put(migration.flow, migration.phase, NetworkFlow.finish(migration.network_flow, kind))
      else
        migration.flow
      end

    if migration.kind == :key_rotation,
      do: RotationFlow.finish(flow, kind),
      else: MigrationFlow.finish(flow, kind)
  end

  @doc false
  # Answers the caller. Once the change was sent, the owner stops, also after a success.
  @spec finish(map(), atom(), boolean()) :: finished()
  def finish(state, kind, failed) do
    GenServer.reply(state.migration.from, {:ok, result(state, kind)})
    Process.demonitor(state.migration.monitor, [:flush])

    for timer <- [state.migration.timer, state.migration.settle_timer, state.migration.peer_timer],
        is_reference(timer),
        do: Process.cancel_timer(timer)

    mode = if failed or state.migration.dispatched, do: :failed, else: state.mode
    %{state | migration: nil, pending: nil, mode: mode}
  end

  @doc false
  @spec info(map()) :: {:noreply, map()} | {:stop, :normal, map()}
  def info(%{mode: :failed} = state), do: {:stop, :normal, state}
  def info(state), do: {:noreply, state}
end
