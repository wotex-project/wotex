defmodule Wotex.BLE.BlueZ.Connection do
  @moduledoc """
  Owns one explicitly started persistent BlueZ bridge and its D-Bus sender.

  `connect/1` waits for the selected bridge to resolve the peer before returning
  an opaque handle. A complete native executable/digest/guardian/digest cohort
  selects the first-party SDK host and is required. Both files are verified
  under the original startup deadline in a monitored worker before the guardian
  starts either process.
  The caller supplies a local `:bus_address` and peer identity. The local
  `:owner` defaults to the caller. Both must survive until handoff under
  the same startup deadline. `start_link/1` supports consumer supervision
  and `session/1` retrieves the session.

  The owner bounds ordinary pending work and concurrent subscriptions to 64
  each. Discovery, pairing and GATT procedures share serial data dispatch;
  bounded cancellation controls can overtake an active procedure. Wire IDs
  are assigned at dispatch, preserving monotonic order without lifetime
  tombstones. Each native subscription has its own monitored process. Native
  value reports consume a bounded Port credit until that process admits final
  receiver delivery; retirement consumes only that stream's remaining records
  before the connection returns the contiguous cumulative prefix.

  Calls wait for at most the remaining interaction budget, a second of local
  cleanup and a 100 ms scheduling allowance. A missing write reply leaves the
  effect unknown. Missing close confirmation returns `:cleanup_timeout`.

  Owner death, fatal bridge output, peer loss and expired active work close
  the connection generation. Cleanup has a one-second local grace and never
  reconnects or powers an adapter. Cooperative native close has 500 ms plus
  150 ms for its final reply to arrive; the process guardian then owns forced
  termination, killing the host group within 250 ms and reaping it. A stalled
  cancellation gets 500 ms before an immediate close and a 150 ms reply window. An owned link receives Disconnect; ordinary
  borrowed cleanup does not. BlueZ link teardown can complete after the local
  resources close, and pending Pair sender loss may disconnect a borrowed peer.
  """

  use GenServer

  alias Wotex.BLE.BlueZ.{
    Artifacts,
    Frame,
    Options,
    Pairing,
    ReportFlow,
    Response,
    Stream,
    SubscriptionOwner
  }

  alias Wotex.BLE.{Error, NativeOwnership, Procedure, Session}

  # One second for local cleanup plus the 100 ms owner scheduling allowance.
  @reply_grace 1_100

  @derive {Inspect, only: [:pid, :generation]}
  @enforce_keys [:pid, :reference, :generation]
  defstruct [:pid, :reference, :generation]
  @opaque t :: %__MODULE__{pid: pid(), reference: reference(), generation: pos_integer()}

  @doc "Opens the explicit peer, with no link to the caller during fallible startup."
  @spec connect(term()) :: {:ok, t()} | {:error, Error.t()}
  def connect(options) do
    started = now()

    with {:ok, options} <- Options.new(options),
         deadline = started + options.timeout,
         {:ok, pid} <- GenServer.start(__MODULE__, Map.put(options, :deadline, deadline)) do
      call(pid, :open, deadline)
    end
  end

  @doc "Links a successfully initialized connection for consumer supervision."
  @spec start_link(term()) :: {:ok, pid()} | {:error, Error.t()}
  def start_link(options) do
    with {:ok, handle} <- connect(options) do
      Process.link(handle.pid)
      {:ok, handle.pid}
    end
  end

  @doc "Retrieves the session from an explicitly supervised connection process."
  @spec session(term()) :: {:ok, Session.t()} | {:error, Error.t()}
  def session(pid) when is_pid(pid), do: call(pid, :session)
  def session(_), do: {:error, Error.new(:invalid_handle)}

  @doc "Returns a bounded page of the selected peer's verified GATT characteristics."
  @spec discover(term(), term(), term()) :: {:ok, map()} | {:error, Error.t()}
  def discover(%__MODULE__{pid: pid, reference: reference, generation: 1}, options, timeout)
      when is_pid(pid) and is_reference(reference) and is_integer(timeout) and
             timeout in 1..60_000 do
    deadline = now() + timeout

    with {:ok, parameters} <- Options.discovery(options) do
      call(pid, {reference, "discover", parameters, deadline})
    end
  end

  def discover(_, _, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Executes a validated read, write request or write command on this persistent sender."
  @spec request(term(), term(), term()) ::
          {:ok,
           binary() | :written | %{write_mode: :without_response, evidence: :native_queue_accepted}}
          | {:error, Error.t()}
  def request(%__MODULE__{pid: pid, reference: reference, generation: 1}, message, timeout)
      when is_pid(pid) and is_reference(reference) and is_integer(timeout) and
             timeout >= 1 and timeout <= 60_000 do
    deadline = now() + timeout

    with {:ok, operation, parameters} <- Procedure.parameters(message) do
      if NativeOwnership.local_alive?(pid),
        do: call(pid, {reference, operation, parameters, deadline}),
        else: {:error, Error.new(:disconnected)}
    end
  end

  def request(_, _, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Pairs only through an explicitly supplied consumer Agent policy."
  @spec pair(term(), term(), term()) :: {:ok, map()} | {:error, Error.t()}
  def pair(%__MODULE__{pid: pid, reference: reference, generation: 1}, request, timeout)
      when is_pid(pid) and is_reference(reference) do
    started = now()

    with {:ok, policy} <- Pairing.options(request, timeout) do
      call(pid, {reference, :pair, policy, started + policy.timeout})
    end
  end

  def pair(_, _, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Queries the bound peer's current Connected and ServicesResolved state."
  @spec health_check(term(), term()) :: {:ok, map()} | {:error, Error.t()}
  def health_check(handle, timeout) do
    if handle?(handle) and is_integer(timeout) and timeout in 1..60_000,
      do: call(handle.pid, {handle.reference, "health", %{}, now() + timeout}),
      else: {:error, Error.new(:invalid_handle)}
  end

  @doc "Starts a receiver-owned stream through this persistent sender."
  @spec subscribe(term(), term(), term()) :: {:ok, Wotex.BLE.Subscription.t()} | {:error, Error.t()}
  def subscribe(handle, request, timeout) do
    started = now()

    with true <- handle?(handle),
         {:ok, config} <- Stream.options(request, timeout, self()) do
      call(handle.pid, {handle.reference, :subscribe, config, started + config.timeout})
    else
      false -> {:error, Error.new(:invalid_handle)}
      error -> error
    end
  end

  @doc "Cancels a same-session subscription and waits for its native release."
  @spec unsubscribe(term(), term()) :: :ok | {:error, Error.t()}
  def unsubscribe(handle, subscription) do
    if handle?(handle) and Stream.handle?(subscription) and
         handle.reference == subscription.session_reference,
       do: SubscriptionOwner.cancel(subscription),
       else: {:error, Error.new(:invalid_subscription)}
  end

  defp handle?(%__MODULE__{pid: pid, reference: ref, generation: 1} = handle),
    do: map_size(handle) == 4 and is_pid(pid) and is_reference(ref)

  defp handle?(_), do: false

  @doc "Closes the generation and waits for bounded native cleanup; repeated close is safe."
  @spec disconnect(term()) :: :ok | {:error, Error.t()}
  def disconnect(%__MODULE__{pid: pid, reference: reference, generation: 1})
      when is_pid(pid) and is_reference(reference) do
    case call(pid, {reference, :close}) do
      {:error, %Error{code: :disconnected}} -> :ok
      result -> result
    end
  end

  def disconnect(_), do: {:error, Error.new(:invalid_handle)}

  @impl GenServer
  def init(options) do
    Process.flag(:trap_exit, true)

    {:ok,
     %{
       options: options,
       owner_ref: Process.monitor(options.owner),
       handle: %__MODULE__{pid: self(), reference: make_ref(), generation: 1},
       status: :new,
       port: nil,
       waiter: nil,
       start_ref: nil,
       startup_timer:
         Process.send_after(self(), :startup_timeout, max(options.deadline - now(), 0)),
       verifier_pid: nil,
       verifier_ref: nil,
       pending: %{},
       wires: %{},
       subscriptions: %{},
       cleanup_grace: 1000,
       active: nil,
       queue: :queue.new(),
       counter: 0,
       buffer: <<>>,
       session_generation: nil,
       report_flow: nil,
       discovery_generation: 1,
       policy: nil,
       policy_control: nil,
       close_from: [],
       close_result: {:error, Error.new(:disconnected)},
       close_id: nil
     }}
  end

  @impl GenServer
  def handle_call(:open, from, %{status: :new} = state) do
    state = %{state | waiter: from}

    case startup_budget(state, :native_artifacts) do
      {:ok, _} -> {:noreply, verify_native(state)}
      {:error, error} -> startup_failure(state, error)
    end
  end

  def handle_call(:session, _, %{status: :ready} = state) do
    if retained?(state) do
      {:reply,
       {:ok,
        %Session{client: Wotex.BLE.BlueZ, handle: state.handle, timeout: state.options.timeout}},
       state}
    else
      {:reply, {:error, Error.new(:disconnected)}, close(state, :disconnected)}
    end
  end

  def handle_call({reference, :close}, from, %{handle: %{reference: reference}} = state) do
    {:noreply, close(state, :disconnected, from)}
  end

  def handle_call(
        {reference, operation, parameters, deadline},
        from,
        %{handle: %{reference: reference}, status: :ready} = state
      )
      when operation in ["discover", "read", "write", "write_command", "health"] and
             is_map(parameters) and
             is_integer(deadline) do
    cond do
      deadline <= now() -> {:reply, {:error, Error.new(:timeout)}, state}
      map_size(state.pending) >= 64 -> {:reply, {:error, Error.new(:busy)}, state}
      true -> {:noreply, admit(state, from, parameters, deadline, operation)}
    end
  end

  def handle_call(
        {reference, :pair, policy, deadline},
        from,
        %{handle: %{reference: reference}, status: :ready} = state
      )
      when is_map(policy) and is_integer(deadline) do
    cond do
      deadline <= now() ->
        {:reply, {:error, Error.new(:timeout)}, state}

      map_size(state.pending) >= 64 ->
        {:reply, {:error, Error.new(:busy)}, state}

      true ->
        {:noreply,
         admit(state, from, %{"capability" => policy.capability}, deadline, "pair", policy)}
    end
  end

  def handle_call(
        {reference, :subscribe, config, deadline},
        from,
        %{handle: %{reference: reference}, status: :ready} = state
      ) do
    cond do
      deadline <= now() ->
        {:reply, {:error, Error.new(:timeout)}, state}

      map_size(state.pending) >= 64 or subscription_count(state) >= 64 ->
        {:reply, {:error, Error.new(:busy)}, state}

      true ->
        token = make_ref()

        case SubscriptionOwner.start(state.handle, config, from, token, deadline) do
          {:ok, pid} ->
            {:noreply, admit(state, {pid, token}, config.parameters, deadline, "subscribe")}

          _ ->
            {:reply, {:error, Error.new(:transport_error)}, state}
        end
    end
  end

  def handle_call(_, _, state), do: {:reply, {:error, Error.new(:invalid_handle)}, state}

  @impl GenServer
  def handle_cast(
        {reference, :unsubscribe, pid, from},
        %{handle: %{reference: reference}, status: :ready} = state
      ),
      do: {:noreply, cancel_subscription(state, pid, from)}

  def handle_cast({_, operation, _, from}, state) when operation == :unsubscribe do
    GenServer.reply(from, {:error, Error.new(:disconnected)})
    {:noreply, state}
  end

  def handle_cast(_, state), do: {:noreply, state}

  @impl GenServer
  def handle_info({port, {:data, {:eol, data}}}, %{port: port, buffer: buffer} = state) do
    decoded =
      if byte_size(buffer) + byte_size(data) < 131_072,
        do: Frame.decode(buffer <> data),
        else: :limit

    case decoded do
      :limit ->
        {:noreply, close(state, :response_limit)}

      {:ok, frame} ->
        if state.status == :ready and not retained?(state) do
          {:noreply, close(%{state | buffer: <<>>}, :disconnected)}
        else
          frame(frame, %{state | buffer: <<>>}, byte_size(buffer) + byte_size(data) + 1)
        end

      :error ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  def handle_info({port, {:data, {:noeol, data}}}, %{port: port} = state) do
    if byte_size(state.buffer) + byte_size(data) < 131_072,
      do: {:noreply, %{state | buffer: state.buffer <> data}},
      else: {:noreply, close(state, :response_limit)}
  end

  def handle_info({port, {:exit_status, _}}, %{port: port} = state) do
    state = if state.status == :closing, do: state, else: close(state, :disconnected)
    finish(state)
  end

  def handle_info(
        {:native_artifacts, pid, result},
        %{status: :verifying, verifier_pid: pid} = state
      ) do
    Process.demonitor(state.verifier_ref, [:flush])

    with {:ok, verified} <- result,
         {:ok, _} <- startup_budget(state, :native_artifacts) do
      open_bridge(state, verified)
    else
      {:error, %Error{} = error} -> startup_failure(state, error)
    end
  end

  def handle_info(
        {:DOWN, ref, :process, pid, _},
        %{status: :verifying, verifier_ref: ref, verifier_pid: pid} = state
      ),
      do: startup_failure(state, Error.new(:transport_unavailable, :native_artifacts))

  def handle_info(
        {:DOWN, ref, :process, _, _},
        %{status: status, owner_ref: owner_ref, start_ref: start_ref} = state
      )
      when status in [:new, :verifying] and is_reference(ref) and
             (ref == owner_ref or ref == start_ref) do
    startup_failure(state, Error.new(:disconnected))
  end

  def handle_info(:startup_timeout, %{status: status} = state)
      when status in [:new, :verifying],
      do: startup_failure(state, Error.new(:timeout, :native_artifacts))

  def handle_info(:startup_timeout, %{status: status} = state) when status in [:starting, :opening],
    do: {:noreply, close(state, :timeout)}

  def handle_info({:deadline, id}, state) do
    cond do
      Map.has_key?(state.pending, id) and state.pending[id].operation == "unsubscribe" ->
        {:noreply, close(%{state | cleanup_grace: 500}, :cleanup_timeout)}

      state.active == id ->
        {:noreply, close(state, expiry_code(state.pending[id].operation))}

      Map.has_key?(state.pending, id) ->
        {:noreply, complete(state, id, {:error, Error.new(:timeout)})}

      true ->
        {:noreply, state}
    end
  end

  def handle_info({:agent_decision, token, result}, %{policy: %{token: token}} = state),
    do: {:noreply, answer_policy(state, result)}

  def handle_info({:agent_timeout, token}, %{policy: %{token: token}} = state),
    do: {:noreply, answer_policy(state, {:ok, %{"action" => "reject"}})}

  def handle_info(
        {:ble_report_consumed, reference, owner, sequence, token},
        %{
          handle: %{reference: reference},
          status: :ready,
          report_flow: %ReportFlow{} = flow
        } = state
      ) do
    case ReportFlow.consume(flow, owner, sequence, token) do
      {:ok, acknowledgement, updated} ->
        acknowledge(%{state | report_flow: updated}, acknowledgement)

      :invalid ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  def handle_info({:DOWN, monitor, :process, _, _}, %{policy: %{monitor: monitor}} = state),
    do: {:noreply, answer_policy(state, {:ok, %{"action" => "reject"}})}

  def handle_info({:DOWN, ref, :process, _, _}, state) do
    if ref in [state.owner_ref, state.start_ref],
      do: {:noreply, close(state, :disconnected)},
      else: {:noreply, caller_down(state, ref)}
  end

  # After handover the guardian stops forwarding, kills the host group by its
  # 250 ms midpoint and reaps within 500 ms. Killing the guardian is only the
  # last resort for a guardian that itself failed that allowance.
  def handle_info(:terminate_bridge, %{status: :closing} = state) do
    signal_port(state.port, "-TERM")
    Process.send_after(self(), :kill_bridge, 500)

    if state.close_result == :ok,
      do: {:noreply, state},
      else: {:noreply, %{state | close_result: {:error, Error.new(:cleanup_timeout)}}}
  end

  def handle_info(:kill_bridge, %{status: :closing} = state) do
    signal_port(state.port, "-KILL")
    finish(state)
  end

  def handle_info({:EXIT, pid, _}, %{options: %{owner: pid}} = state),
    do: {:noreply, close(state, :disconnected)}

  def handle_info(_, state), do: {:noreply, state}

  @impl GenServer
  def format_status(status) do
    Map.new(status, fn
      {:state, state} -> {:state, %{status: state.status, pending: map_size(state.pending)}}
      {:message, _} -> {:message, :redacted}
      {:reason, _} -> {:reason, :redacted}
      {:log, _} -> {:log, []}
      entry -> entry
    end)
  end

  @impl GenServer
  def terminate(_, state) do
    drop_policy(state)

    if state.verifier_pid && Process.alive?(state.verifier_pid),
      do: Process.exit(state.verifier_pid, :kill)

    if state.port && Port.info(state.port), do: Port.close(state.port)
    :ok
  end

  defp call(pid, {_, _, _, deadline} = request), do: call(pid, request, deadline)
  defp call(pid, request), do: call(pid, request, now())

  defp call(pid, _, _) when node(pid) != node(), do: {:error, Error.new(:invalid_handle)}

  defp call(pid, request, deadline) do
    GenServer.call(pid, request, max(deadline - now(), 0) + @reply_grace)
  catch
    :exit, {:timeout, _} -> {:error, lost_call(request, :timeout)}
    :exit, _ -> {:error, lost_call(request, :disconnected)}
  end

  defp lost_call({_, :close}, :timeout), do: Error.new(:cleanup_timeout)

  defp lost_call({_, operation, _, _}, code) when operation in ["write", "write_command"],
    do: Error.unknown_effect(Error.new(code))

  defp lost_call(_, code), do: Error.new(code)

  defp retained?(state) do
    NativeOwnership.retained?(state.options.owner, state.pending[state.active])
  end

  defp startup_budget(state, field \\ nil) do
    NativeOwnership.remaining(state.options.owner, state.waiter, state.options.deadline, field)
  end

  defp open_bridge(state, verified) do
    case open_port(state.options, verified) do
      {:ok, port} ->
        {:noreply,
         %{
           state
           | port: port,
             verifier_pid: nil,
             verifier_ref: nil,
             status: :starting
         }}

      :error ->
        startup_failure(state, Error.new(:transport_unavailable))
    end
  end

  defp open_port(%{backend: :bluez_native}, %{executable: executable, guardian: guardian}) do
    {:ok,
     Port.open({:spawn_executable, guardian.path}, [
       :binary,
       :exit_status,
       {:line, 131_071},
       args: [
         "500",
         "131072",
         "65536",
         Path.dirname(executable.path),
         executable.path
       ],
       env: Enum.map(System.get_env(), fn {key, _} -> {String.to_charlist(key), false} end)
     ])}
  rescue
    _ -> :error
  end

  defp verify_native(state) do
    parent = self()

    {pid, ref} =
      spawn_monitor(fn ->
        send(
          parent,
          {:native_artifacts, self(),
           Artifacts.verify(state.options.artifacts, state.options.deadline)}
        )
      end)

    %{
      state
      | status: :verifying,
        start_ref: Process.monitor(elem(state.waiter, 0)),
        verifier_pid: pid,
        verifier_ref: ref
    }
  end

  defp startup_failure(state, error) do
    if state.verifier_pid && Process.alive?(state.verifier_pid),
      do: Process.exit(state.verifier_pid, :kill)

    if state.startup_timer, do: Process.cancel_timer(state.startup_timer)
    if state.start_ref, do: Process.demonitor(state.start_ref, [:flush])
    if state.verifier_ref, do: Process.demonitor(state.verifier_ref, [:flush])
    if state.waiter, do: GenServer.reply(state.waiter, {:error, error})

    {:stop, :normal,
     %{
       state
       | waiter: nil,
         start_ref: nil,
         startup_timer: nil,
         verifier_pid: nil,
         verifier_ref: nil
     }}
  end

  defp frame(
         %{"session_generation" => _, "report_sequence" => _, "subscription_id" => id} = frame,
         %{status: :ready, report_flow: %ReportFlow{} = flow} = state,
         encoded_bytes
       ) do
    case state.subscriptions[id] do
      %{pid: owner, binding: binding, retired: false} ->
        case ReportFlow.report(flow, frame, binding, encoded_bytes, owner) do
          {:ok, event, token, updated} ->
            send(owner, {:ble_stream, id, {frame["report_sequence"], token}, event})
            {:noreply, %{state | report_flow: updated}}

          :invalid ->
            {:noreply, close(state, :invalid_response)}
        end

      _ ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  defp frame(
         %{"session_generation" => _, "event" => "error", "subscription_id" => id} = frame,
         %{status: :ready, report_flow: %ReportFlow{} = flow} = state,
         _
       ) do
    case state.subscriptions[id] do
      %{pid: owner, binding: binding, retired: false} ->
        case ReportFlow.terminal(flow, frame, binding, owner) do
          {:ok, event} ->
            send(owner, {:ble_stream, id, event})
            {:noreply, state}

          :invalid ->
            {:noreply, close(state, :invalid_response)}
        end

      _ ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  defp frame(
         %{"session_generation" => _, "event" => "stream_retired"} = frame,
         %{status: :ready, report_flow: %ReportFlow{} = flow} = state,
         _
       ) do
    case ReportFlow.retire(flow, frame) do
      {:ok, id, owner, acknowledgement, updated} ->
        case state.subscriptions[id] do
          %{pid: ^owner, retired: false} ->
            state =
              state
              |> put_in([:subscriptions, id, :retired], true)
              |> Map.put(:report_flow, updated)

            acknowledge(state, acknowledgement)

          _ ->
            {:noreply, close(state, :invalid_response)}
        end

      :invalid ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  defp frame(%{"session_generation" => _}, state, _),
    do: {:noreply, close(state, :invalid_response)}

  defp frame(frame, state, _), do: frame(frame, state)

  defp frame(
         %{
           "version" => 1,
           "event" => "ready",
           "backend" => "bluez-native",
           "revision" => "2123ab772fbe97d1369fc9e179ea87c3469cf98f"
         } = frame,
         %{status: :starting, options: %{backend: :bluez_native}} = state
       )
       when map_size(frame) == 4 do
    with {:ok, _} <- startup_budget(state),
         generation = Base.encode16(:crypto.strong_rand_bytes(16), case: :lower),
         report_flow = ReportFlow.new(generation),
         true <-
           event(state.port, %{
             "version" => 1,
             "event" => "flow_open",
             "session_generation" => generation
           }),
         {:ok, remaining} <- startup_budget(state),
         true <- request(state.port, "open", "open", state.options.parameters, remaining) do
      {:noreply,
       %{
         state
         | status: :opening,
           session_generation: generation,
           report_flow: report_flow
       }}
    else
      {:error, %Error{code: code}} -> {:noreply, close(state, code)}
      false -> {:noreply, close(state, :transport_error)}
    end
  rescue
    _ -> {:noreply, close(state, :transport_error)}
  end

  defp frame(%{"id" => "open"} = frame, %{status: :opening} = state) do
    with {:ok, %{"generation" => generation}} <- timed_parse(frame, "open", state.options.deadline),
         {:ok, _} <- startup_budget(state) do
      Process.cancel_timer(state.startup_timer)
      Process.demonitor(state.start_ref, [:flush])
      GenServer.reply(state.waiter, {:ok, state.handle})

      {:noreply,
       %{state | status: :ready, waiter: nil, start_ref: nil, discovery_generation: generation}}
    else
      :expired -> {:noreply, close(state, :timeout)}
      {:error, %Error{code: code}} -> {:noreply, close(state, code)}
      :invalid -> {:noreply, close(state, :invalid_response)}
    end
  end

  defp frame(%{"id" => id} = frame, %{status: :ready, policy_control: id} = state)
       when is_binary(id) do
    case Response.parse(frame, "agent_reply") do
      {:ok, nil} -> {:noreply, %{state | policy_control: nil}}
      _ -> {:noreply, close(state, :pairing_rejected)}
    end
  end

  defp frame(%{"id" => wire} = frame, %{status: :ready} = state) when is_binary(wire) do
    case Map.fetch(state.wires, wire) do
      {:ok, id} when id == state.active ->
        active_frame(frame, id, state)

      {:ok, id} ->
        if state.pending[id].operation == "unsubscribe",
          do: accept_unsubscribe(state, id, frame),
          else: {:noreply, close(state, :invalid_response)}

      :error ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  defp frame(%{"id" => id} = frame, %{status: :closing, close_id: id} = state)
       when is_binary(id) do
    case Response.parse(frame, "close") do
      {:ok, nil} -> {:noreply, %{state | close_result: :ok}}
      {:error, _} = error -> {:noreply, %{state | close_result: error}}
      _ -> {:noreply, %{state | close_result: {:error, Error.new(:invalid_response)}}}
    end
  end

  defp frame(_, %{status: :closing} = state), do: {:noreply, state}
  defp frame(_, state), do: {:noreply, close(state, :invalid_response)}

  defp active_frame(
         %{"version" => 1, "id" => _, "event" => "write_submitted"} = frame,
         id,
         %{status: :ready, active: id} = state
       )
       when map_size(frame) == 3 and is_reference(id) do
    case state.pending[id] do
      %{operation: operation, submitted: false, deadline: deadline}
      when operation in ["write", "write_command"] and is_integer(deadline) ->
        if now() < deadline do
          {:noreply, put_in(state.pending[id].submitted, true)}
        else
          {:noreply, close(state, :timeout)}
        end

      _ ->
        {:noreply, close(state, :invalid_response)}
    end
  end

  defp active_frame(
         %{"version" => 1, "id" => _, "event" => "agent_challenge", "challenge" => challenge} =
           frame,
         id,
         %{status: :ready, active: id, policy: nil, policy_control: nil} = state
       )
       when map_size(frame) == 4 and is_reference(id) do
    pending = state.pending[id]

    with "pair" <- pending.operation,
         {:ok, challenge} <-
           Pairing.challenge(challenge, state.options.parameters["peer"], pending.deadline, now()) do
      {:noreply, start_policy(state, id, pending.policy, challenge)}
    else
      _ -> {:noreply, close(state, :invalid_response)}
    end
  end

  defp active_frame(frame, id, state) do
    pending = state.pending[id]

    case timed_parse(frame, pending.operation, pending.deadline) do
      :expired ->
        {:noreply, close(state, expiry_code(pending.operation))}

      :invalid ->
        {:noreply, close(state, :invalid_response)}

      {:error, %Error{code: code} = error}
      when code in [
             :timeout,
             :disconnected,
             :owner_changed,
             :peer_changed,
             :invalid_response,
             :transport_error
           ] ->
        error = mark_unknown_write_effect(error, pending)
        {:noreply, close(complete(state, id, {:error, error}), code)}

      {:ok, %{subscription_id: _} = binding} ->
        accept_subscription(state, id, binding)

      {:ok, %{paired: true}} ->
        accept_pair(state, id)

      {:ok, %{connected: true, services_resolved: true} = health} ->
        {:noreply, advance(complete(state, id, {:ok, health}))}

      {:ok, %{write_mode: :without_response, evidence: :native_queue_accepted} = value} ->
        accept_write(state, id, value)

      {:ok, page} when is_map(page) ->
        accept_page(state, id, page)

      {:ok, :written} ->
        accept_write(state, id)

      {:ok, value} when is_binary(value) ->
        {:noreply, advance(complete(state, id, {:ok, value}))}

      {:error, error} ->
        error = mark_unknown_submitted_effect(error, pending)
        {:noreply, advance(complete(state, id, {:error, error}))}
    end
  end

  defp mark_unknown_write_effect(error, %{operation: operation})
       when operation in ["write", "write_command"],
       do: Error.unknown_effect(error)

  defp mark_unknown_write_effect(error, _), do: error

  defp mark_unknown_submitted_effect(error, %{submitted: true}), do: Error.unknown_effect(error)
  defp mark_unknown_submitted_effect(error, _), do: error

  defp accept_unsubscribe(state, id, frame) do
    native_id = state.pending[id].parameters["subscription_id"]

    case timed_parse(frame, "unsubscribe", state.pending[id].deadline) do
      {:ok, nil} ->
        if native_stream_retired?(state, native_id) do
          {:noreply, complete(retire_subscription(state, native_id), id, :ok)}
        else
          {:noreply, close(state, :invalid_response)}
        end

      {:error, %Error{code: :invalid_subscription} = error} ->
        # Native overload may retire the stream while its owner's cancellation
        # is in flight. Only the validated retirement barrier proves release.
        if native_stream_retired?(state, native_id) do
          {:noreply, complete(retire_subscription(state, native_id), id, :ok)}
        else
          {:noreply, close(complete(state, id, {:error, error}), error.code)}
        end

      {:error, error} ->
        {:noreply, close(complete(state, id, {:error, error}), error.code)}

      _ ->
        {:noreply, close(%{state | cleanup_grace: 500}, :cleanup_timeout)}
    end
  end

  defp accept_subscription(state, id, binding) do
    pending = state.pending[id]

    if Stream.matches?(binding, pending.wire_id, pending.parameters) do
      pid = elem(pending.from, 0)

      case open_report_flow(state, pending.wire_id, pid, pending.parameters["queue_limit"]) do
        {:ok, state} ->
          record = %{
            pid: pid,
            monitor: Process.monitor(pid),
            binding: binding,
            closing: false,
            retired: false
          }

          state = %{state | subscriptions: Map.put(state.subscriptions, pending.wire_id, record)}
          {:noreply, advance(complete(state, id, {:ok, binding}))}

        :invalid ->
          {:noreply, close(state, :invalid_response)}
      end
    else
      {:noreply, close(state, :invalid_response)}
    end
  end

  defp subscription_count(state),
    do:
      map_size(state.subscriptions) +
        Enum.count(state.pending, fn {_, item} -> item.operation == "subscribe" end)

  defp cancel_subscription(state, pid, from) do
    case Enum.find(state.subscriptions, fn {_, item} -> item.pid == pid end) do
      {id, %{retired: true}} ->
        GenServer.reply(from, :ok)
        retire_subscription(state, id)

      {id, %{closing: false}} ->
        if map_size(state.pending) < 64 do
          state = put_in(state.subscriptions[id].closing, true)
          admit(state, from, %{"subscription_id" => id}, now() + 500, "unsubscribe")
        else
          close(state, :busy)
        end

      {_, _} ->
        state

      nil ->
        cancel_starting(state, pid, from)
    end
  end

  defp cancel_starting(state, pid, from) do
    case Enum.find(state.pending, fn {_, item} ->
           item.operation == "subscribe" and elem(item.from, 0) == pid
         end) do
      {id, _} when id == state.active ->
        close(state, :disconnected)

      {id, _} ->
        state = complete(state, id, {:error, Error.new(:disconnected)})
        GenServer.reply(from, :ok)
        advance(state)

      nil ->
        GenServer.reply(from, :ok)
        state
    end
  end

  defp retire_subscription(state, id) do
    case Map.pop(state.subscriptions, id) do
      {nil, _} ->
        state

      {item, remaining} ->
        Process.demonitor(item.monitor, [:flush])
        %{state | subscriptions: remaining}
    end
  end

  defp accept_pair(state, id) do
    if is_nil(state.policy) and is_nil(state.policy_control),
      do: {:noreply, advance(complete(state, id, {:ok, %{paired: true}}))},
      else: {:noreply, close(state, :invalid_response)}
  end

  defp accept_write(state, id, value \\ :written) do
    if state.pending[id].submitted,
      do: {:noreply, advance(complete(state, id, {:ok, value}))},
      else: {:noreply, close(state, :invalid_response)}
  end

  defp timed_parse(frame, operation, deadline) do
    if now() < deadline,
      do: Response.parse(frame, operation),
      else: :expired
  end

  defp accept_page(state, id, page) do
    current = state.discovery_generation
    continuation? = not is_nil(state.pending[id].parameters["cursor"])

    if page.generation < current or (continuation? and page.generation != current) do
      {:noreply, close(state, :invalid_response)}
    else
      updated = complete(%{state | discovery_generation: page.generation}, id, {:ok, page})
      {:noreply, advance(updated)}
    end
  end

  defp admit(state, from, parameters, deadline, operation, policy \\ nil) do
    id = make_ref()

    pending = %{
      from: from,
      operation: operation,
      policy: policy,
      submitted: false,
      wire_id: nil,
      parameters: parameters,
      deadline: deadline,
      monitor: Process.monitor(elem(from, 0)),
      timer: Process.send_after(self(), {:deadline, id}, max(deadline - now(), 0))
    }

    state = %{state | pending: Map.put(state.pending, id, pending)}

    if operation == "unsubscribe" do
      issue(state, id, pending)
    else
      advance(%{state | queue: :queue.in(id, state.queue)})
    end
  end

  defp advance(%{active: nil} = state) do
    case :queue.out(state.queue) do
      {{:value, id}, queue} ->
        state = %{state | queue: queue}

        case Map.fetch(state.pending, id) do
          :error -> advance(state)
          {:ok, pending} -> dispatch(state, id, pending)
        end

      {:empty, _} ->
        state
    end
  end

  defp advance(state), do: state

  defp dispatch(state, id, pending) do
    cond do
      not NativeOwnership.local_alive?(state.options.owner) ->
        close(state, :disconnected)

      not NativeOwnership.local_alive?(elem(pending.from, 0)) ->
        advance(complete(state, id, {:error, Error.new(:disconnected)}))

      pending.deadline <= now() ->
        advance(complete(state, id, {:error, Error.new(:timeout)}))

      true ->
        state = issue(state, id, pending)
        if state.status == :ready, do: %{state | active: id}, else: state
    end
  end

  defp issue(%{counter: counter} = state, _, _) when counter == 0xFFFF_FFFF_FFFF_FFFF,
    do: close(state, :request_id_exhausted)

  defp issue(state, id, pending) do
    wire = Integer.to_string(state.counter + 1)

    request(
      state.port,
      wire,
      pending.operation,
      pending.parameters,
      max(pending.deadline - now(), 1)
    )

    %{
      state
      | counter: state.counter + 1,
        wires: Map.put(state.wires, wire, id),
        pending: Map.put(state.pending, id, %{pending | wire_id: wire})
    }
  end

  defp complete(state, id, result) do
    state = if state.active == id, do: drop_policy(state), else: state
    {pending, remaining} = Map.pop(state.pending, id)
    Process.cancel_timer(pending.timer)
    Process.demonitor(pending.monitor, [:flush])
    GenServer.reply(pending.from, result)

    %{
      state
      | pending: remaining,
        wires: Map.delete(state.wires, pending.wire_id),
        queue: :queue.filter(&(&1 != id), state.queue),
        active: if(state.active == id, do: nil, else: state.active)
    }
  end

  defp caller_down(state, monitor) do
    case Enum.find(state.pending, fn {_, pending} -> pending.monitor == monitor end) do
      {_, %{operation: "unsubscribe"}} ->
        close(%{state | cleanup_grace: 500}, :disconnected)

      {id, _} when id == state.active ->
        close(state, :disconnected)

      {id, _} ->
        complete(state, id, {:error, Error.new(:disconnected)})

      nil ->
        case Enum.find(state.subscriptions, fn {_, item} -> item.monitor == monitor end) do
          {_, item} -> cancel_subscription(state, item.pid, {self(), make_ref()})
          nil -> state
        end
    end
  end

  defp close(state, code, from \\ nil)

  defp close(%{status: :closing} = state, _, nil), do: state

  defp close(%{status: :closing, close_from: waiters} = state, _, from) do
    if length(waiters) < 64 do
      %{state | close_from: [from | waiters]}
    else
      GenServer.reply(from, {:error, Error.new(:busy)})
      state
    end
  end

  defp close(state, code, from) do
    Enum.each(state.subscriptions, fn {id, item} ->
      send(item.pid, {:ble_stream, id, {:error, Error.new(code)}})
    end)

    state = drop_policy(state)
    if state.waiter, do: GenServer.reply(state.waiter, {:error, Error.new(code)})

    state =
      Enum.reduce(Map.keys(state.pending), state, fn id, acc ->
        error = Error.new(code)

        error =
          if acc.active == id and acc.pending[id].operation in ["write", "write_command"],
            do: Error.unknown_effect(error),
            else: error

        complete(acc, id, {:error, error})
      end)

    request(state.port, "close", "close", %{}, max(state.cleanup_grace - 500, 1))
    # A host using its full cooperative allowance still needs time to deliver its reply.
    Process.send_after(self(), :terminate_bridge, max(state.cleanup_grace - 350, 0))

    %{
      state
      | status: :closing,
        waiter: nil,
        pending: %{},
        queue: :queue.new(),
        active: nil,
        close_id: "close",
        close_from: if(from, do: [from], else: [])
    }
  end

  defp finish(state) do
    Enum.each(state.close_from, &GenServer.reply(&1, state.close_result))
    {:stop, :normal, %{state | close_from: []}}
  end

  defp request(port, id, operation, parameters, timeout) do
    Port.command(
      port,
      Jason.encode!(%{
        version: 1,
        id: id,
        operation: operation,
        parameters: parameters,
        timeout_ms: min(timeout, 60_000)
      }) <> "\n"
    )
  rescue
    _ -> false
  end

  defp event(port, frame) do
    Port.command(port, Jason.encode!(frame) <> "\n")
  rescue
    _ -> false
  end

  defp signal_port(port, signal) do
    case port && Port.info(port, :os_pid) do
      {:os_pid, pid} ->
        System.cmd("/bin/kill", [signal, Integer.to_string(pid)],
          stderr_to_stdout: true,
          env: Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
        )

      _ ->
        :ok
    end
  rescue
    _ -> :ok
  end

  defp start_policy(state, id, policy, challenge) do
    owner = self()
    token = make_ref()

    {pid, monitor} =
      spawn_monitor(fn ->
        result = Pairing.invoke(policy, challenge)
        send(owner, {:agent_decision, token, result})
      end)

    timer =
      Process.send_after(self(), {:agent_timeout, token}, max(challenge.deadline_ms - now(), 0))

    %{
      state
      | policy: %{
          id: id,
          pid: pid,
          monitor: monitor,
          token: token,
          timer: timer,
          challenge_id: challenge.id,
          deadline: challenge.deadline_ms
        }
    }
  end

  defp answer_policy(%{counter: counter} = state, _) when counter == 0xFFFF_FFFF_FFFF_FFFF,
    do: close(state, :request_id_exhausted)

  defp answer_policy(state, result) do
    decision =
      case result do
        {:ok, decision} ->
          if now() < state.policy.deadline, do: decision, else: %{"action" => "reject"}

        _ ->
          %{"action" => "reject"}
      end

    id = "agent-" <> Integer.to_string(state.counter + 1)
    parameters = %{"challenge_id" => state.policy.challenge_id, "decision" => decision}

    request(
      state.port,
      id,
      "agent_reply",
      parameters,
      max(state.pending[state.active].deadline - now(), 1)
    )

    updated = drop_policy(state)
    %{updated | counter: state.counter + 1, policy_control: id}
  end

  defp drop_policy(%{policy: nil} = state), do: state

  defp drop_policy(state) do
    Process.cancel_timer(state.policy.timer)
    Process.demonitor(state.policy.monitor, [:flush])
    Process.exit(state.policy.pid, :kill)
    %{state | policy: nil}
  end

  defp expiry_code("pair"), do: :pairing_rejected
  defp expiry_code(_), do: :timeout

  defp acknowledge(state, nil), do: {:noreply, state}

  defp acknowledge(state, frame) do
    if event(state.port, frame),
      do: {:noreply, state},
      else: {:noreply, close(state, :transport_error)}
  end

  defp open_report_flow(%{report_flow: flow} = state, id, owner, queue_limit) do
    case ReportFlow.open(flow, id, owner, queue_limit) do
      {:ok, updated} -> {:ok, %{state | report_flow: updated}}
      :invalid -> :invalid
    end
  end

  defp native_stream_retired?(%{report_flow: flow}, id), do: not ReportFlow.active?(flow, id)

  defp now, do: System.monotonic_time(:millisecond)
end
