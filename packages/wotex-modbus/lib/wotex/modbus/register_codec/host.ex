defmodule Wotex.Modbus.RegisterCodec.Host do
  @moduledoc """
  Explicit, supervised register process-codec owner with one active request.

  Supply a process-codec Plan, startup Context, local consumer `owner`, trusted
  `{driver_module, driver_config}`, and zero-arity `current_inputs` and `now`
  callbacks. Start the driver's independently owned actor first. Callbacks must
  return promptly. There is no default launcher or automatic replacement.

  `start_link/1` begins asynchronous opening; `await_ready/1` waits for the exact
  handshake. Pass `{__MODULE__, pid}` to `Wotex.Runtime.Codec.decode/5`. Each
  exchange revalidates admission and its original deadline. Stop, protocol
  failure, caller loss and owner loss retire the generation with bounded cleanup.
  An occupied data slot rejects competing requests before any payload reaches
  the host mailbox. Readiness and stop reserve one separate slot each.
  Overlap of the same kind returns `:overloaded` even while paused.
  Opening and draining still return their own refusals.
  Each phase has one elapsed cutoff in addition to the supplied clock.
  Framing, callback time and output admission all consume that budget.
  A successful decimal must reconstruct the exact requested registers.
  The Host compares at most eight bytes and never invokes a fallback decoder.
  A cleanup error means custody was not confirmed. Scripted driver evidence
  establishes this owner contract, not native operating-system enforcement.
  """
  @behaviour Wotex.Runtime.Codec.Executor
  use GenServer

  alias Wotex.Modbus.RegisterCodec.Host.{Configuration, Control, Projection, Slot}
  alias Wotex.Runtime.Codec
  alias Wotex.Runtime.Codec.{Call, Result, Wire}
  alias Wotex.Runtime.Implementation.Error

  @safe 9_007_199_254_740_991
  @failures ~w(artifact_unverified enforcement_unavailable startup_failed codec_unavailable overloaded cleanup_unconfirmed)a

  @doc "Returns a temporary child specification with an inspection-safe start argument."
  @spec child_spec(term()) :: Supervisor.child_spec()
  def child_spec(value) do
    config =
      case Configuration.new(value) do
        {:ok, config} -> config
        _ -> %Configuration{value: value}
      end

    %{id: __MODULE__, start: {__MODULE__, :start_link, [config]}, restart: :temporary}
  end

  @doc "Validates explicit configuration and begins opening without waiting for ready."
  @spec start_link(term()) :: GenServer.on_start()
  def start_link(value) do
    with {:ok, config} <- Configuration.new(value),
         :ok <- handshake_limits(config) do
      GenServer.start_link(__MODULE__, config)
    end
  end

  @doc "Admits one startup waiter and returns only after ready or bounded terminal cleanup."
  @spec await_ready(term()) :: :ok | {:error, Error.t()}
  def await_ready(pid), do: control(pid, :await_ready)

  @doc "Drains the generation and waits for the driver's bounded cleanup result."
  @spec stop(term()) :: :ok | {:error, Error.t()}
  def stop(pid), do: control(pid, :stop)

  defp control(pid, op) do
    case Control.call(pid, op) do
      {:reply, result} -> result
      {:error, code} -> failure(code)
    end
  end

  @doc "Executes one admitted exchange on an already-started owner; configuration is its pid."
  @impl Wotex.Runtime.Codec.Executor
  @spec decode(term(), term(), term(), term()) :: {:ok, Result.t()} | {:error, Error.t()}
  def decode(input, metadata, call, pid) do
    with :ok <- Codec.validate_request(input, metadata, call),
         {:ok, ticket} <- Slot.reserve(pid) do
      request(pid, {ticket, input, metadata, call})
    else
      {:error, %Error{}} = error -> error
      {:error, code} -> failure(code)
    end
  end

  defp request(pid, message) when is_pid(pid) and node(pid) == node() do
    try do
      GenServer.call(pid, message, :infinity)
    catch
      :exit, _ -> failure(:codec_unavailable)
    end
  end

  defp request(_, _), do: failure(:invalid_configuration)

  @impl GenServer
  def init(config) do
    entered = System.monotonic_time(:microsecond)
    :ok = Slot.init()
    :ok = Control.init()

    {:ok, wire} =
      Wire.new(%{
        frame_bytes: config.limits["frame_bytes"],
        queue_bytes: config.limits["queue_bytes"]
      })

    state = %{
      config: config,
      phase: :opening,
      channel: make_ref(),
      wire: wire,
      owner_ref: Process.monitor(config.value.owner),
      driver_ref: Process.monitor(config.driver_pid),
      ready_waiter: nil,
      stop_waiter: nil,
      pending: nil,
      seq: 1,
      stderr: 0,
      timer: nil,
      start: nil,
      budget: nil,
      cutoff: nil,
      last_clock: nil,
      failure: nil,
      opened: false,
      claimed: false
    }

    {:ok, state, {:continue, {:open, entered}}}
  end

  @impl GenServer
  def handle_continue({:open, entered}, state) do
    config = state.config
    context = config.value.context

    with :ok <- active(state),
         {:ok, start, budget} <- Configuration.budget(config, context, "startup_ms"),
         timed = admission_window(state, start, budget, entered, "startup_ms"),
         :ok <- unexpired(timed),
         :ok <- Configuration.admit(config),
         {:ok, timed} <- checked_window(timed, context),
         :ok <- active(timed) do
      state = %{timed | claimed: true}

      case Configuration.driver(config, :open, [
             self(),
             config.value.owner,
             state.channel,
             config.value.plan,
             config.limits
           ]) do
        :ok -> {:noreply, arm(state)}
        error -> close(state, error)
      end
    else
      {:error, %Error{}} = error -> close(state, error)
    end
  end

  @impl GenServer
  def handle_call(
        {{:decode, pid, ref, entered} = ticket, input, metadata, call},
        {pid, _} = from,
        %{phase: :ready} = state
      )
      when is_reference(ref) and is_integer(entered) do
    if Slot.current?(ticket) do
      case dispatch(input, metadata, call, from, entered, state) do
        {:reply, _, _} = immediate ->
          :ok = Slot.release()
          immediate

        other ->
          other
      end
    else
      {:reply, failure(:overloaded), state}
    end
  end

  def handle_call({{:decode, _, _, _}, _, _, _}, _, %{phase: :closing} = state),
    do: {:reply, failure(:instance_draining), state}

  def handle_call(_, _, state), do: {:reply, failure(:invalid_input), state}

  defp dispatch(input, metadata, call, from, entered, state) do
    with :ok <- same_call(call, state.config.value.plan),
         true <- is_binary(input) and byte_size(input) <= 65_536,
         true <- state.seq <= @safe,
         {:ok, start, budget} <-
           Configuration.budget(state.config, call.context, "request_ms", state.last_clock),
         timed = admission_window(state, start, budget, entered, "request_ms"),
         :ok <- unexpired(timed),
         :ok <- Configuration.admit(state.config),
         {:ok, timed} <- checked_window(timed, call.context) do
      submit(input, metadata, call, from, timed)
    else
      {:error, %Error{code: code}} = error
      when code in [:invalid_configuration, :stale_generation, :correlation_failed] ->
        {:reply, error, state}

      {:error, %Error{}} = error ->
        close(%{state | pending: pending_waiter(from)}, error)

      false when state.seq > @safe ->
        close(%{state | pending: pending_waiter(from)}, failure(:codec_unavailable))

      _ ->
        {:reply, failure(:invalid_input), state}
    end
  end

  defp submit(input, metadata, call, from, timed) do
    with {:ok, bytes} <-
           Wire.encode_request(input, metadata, call, timed.seq, max(1, remaining_ms(timed))),
         projection = Projection.capture(input, metadata, call.plan.configuration),
         :ok <- unexpired(timed),
         :ok <- active(timed, elem(from, 0)) do
      pending = %{
        from: from,
        call: call,
        seq: timed.seq,
        monitor: Process.monitor(elem(from, 0)),
        projection: projection
      }

      state = %{timed | pending: pending, phase: :pending, seq: timed.seq + 1}

      case Configuration.driver(state.config, :write, [state.channel, bytes]) do
        :ok -> {:noreply, arm(state)}
        error -> close(state, error)
      end
    else
      {:error, %Error{code: code}} = error when code in [:invalid_input, :invalid_metadata] ->
        # A local rejection consumes no sequence, but the latest clock
        # reading must still fence subsequent requests.
        {:reply, error, timed}

      {:error, %Error{}} = error ->
        close(%{timed | pending: pending_waiter(from)}, error)
    end
  end

  defp pending_waiter(from), do: %{from: from, monitor: Process.monitor(elem(from, 0))}

  defp same_call(%Call{plan: candidate, context: context} = call, plan) do
    with true <- map_size(call) == 3,
         {:ok, ^call} <- Call.new(candidate, context) do
      cond do
        call.plan.instance_key.instance_id == plan.instance_key.instance_id and
          call.plan.instance_key.consumer_scope == plan.instance_key.consumer_scope and
            call.plan.instance_key.generation != plan.instance_key.generation ->
          failure(:stale_generation)

        call.plan != plan ->
          failure(:correlation_failed)

        true ->
          :ok
      end
    else
      _ -> failure(:invalid_configuration)
    end
  end

  defp same_call(_, _), do: failure(:invalid_configuration)

  defp accept_control(:await_ready, from, %{phase: phase} = state)
       when phase in [:ready, :pending] do
    Control.ready(from)
    {:noreply, state}
  end

  defp accept_control(:await_ready, from, %{phase: :closing} = state) do
    reply(from, failure(:instance_draining))
    {:noreply, state}
  end

  defp accept_control(:await_ready, from, state), do: {:noreply, %{state | ready_waiter: from}}

  defp accept_control(:stop, from, state),
    do: close(%{state | stop_waiter: from}, failure(:instance_draining))

  @impl GenServer
  def handle_info({Control, op, wake}, state)
      when op in [:await_ready, :stop] and is_reference(wake) do
    case Control.take(op, wake) do
      {:ok, from} -> accept_control(op, from, state)
      :stale -> {:noreply, state}
    end
  end

  def handle_info({Slot, {:decode, holder, _, _} = ticket}, state) do
    if Slot.current?(ticket) and not Process.alive?(holder),
      do: close(state, failure(:owner_lost)),
      else: {:noreply, state}
  end

  def handle_info({:wotex_modbus_codec, channel, _}, %{channel: expected} = state)
      when channel != expected, do: {:noreply, state}

  def handle_info({:wotex_modbus_codec, _, {:closed, outcome}}, %{phase: :closing} = state),
    do: finish(state, outcome)

  def handle_info({:wotex_modbus_codec, _, _}, %{phase: :closing} = state), do: {:noreply, state}
  def handle_info({:wotex_modbus_codec, _, :opened}, %{phase: :opening} = state), do: opened(state)
  def handle_info({:wotex_modbus_codec, _, {:stdout, bytes}}, state), do: stdout(bytes, state)

  def handle_info({:wotex_modbus_codec, _, {:stderr, bytes}}, state) when is_binary(bytes) do
    total = state.stderr + byte_size(bytes)

    if total <= state.config.limits["stderr_bytes"],
      do: {:noreply, %{state | stderr: total}},
      else: close(state, failure(:protocol_fault))
  end

  def handle_info({:wotex_modbus_codec, _, :exited}, state),
    do:
      close(
        state,
        failure(
          if(state.phase in [:opening, :starting], do: :startup_failed, else: :codec_unavailable)
        )
      )

  def handle_info({:wotex_modbus_codec, _, {:failed, code}}, state) when code in @failures,
    do: close(state, failure(code))

  def handle_info({:wotex_modbus_codec, _, _}, state), do: close(state, failure(:protocol_fault))

  def handle_info({:timeout, token}, %{timer: {_, token}, phase: :closing} = state),
    do: finish(state, :unconfirmed)

  def handle_info({:timeout, token}, %{timer: {_, token}} = state),
    do: close(state, failure(:deadline_exceeded))

  def handle_info({:DOWN, ref, :process, pid, _}, %{driver_ref: ref} = state)
      when state.config.driver_pid == pid,
      do: finish(state, :unconfirmed)

  def handle_info({:DOWN, ref, :process, pid, _}, %{owner_ref: ref} = state)
      when state.config.value.owner == pid,
      do: close(state, failure(:owner_lost))

  def handle_info(
        {:DOWN, ref, :process, pid, _},
        %{pending: %{monitor: ref, from: {pid, _}}} = state
      ),
      do: close(state, failure(:owner_lost))

  def handle_info(_, state), do: {:noreply, state}

  defp opened(state) do
    with :ok <- Configuration.admit(state.config),
         {:ok, timed} <- checked_window(state, state.config.value.context),
         {:ok, bytes} <- Wire.encode(hello(state.config), state.config.limits["frame_bytes"]),
         :ok <- unexpired(timed),
         :ok <- active(timed),
         :ok <- Configuration.driver(timed.config, :write, [timed.channel, bytes]) do
      {:noreply, arm(%{cancel(timed) | phase: :starting, opened: true})}
    else
      {:error, %Error{}} = error -> close(%{state | opened: true}, error)
    end
  end

  defp handshake_limits(config) do
    frame = hello(config)
    frame_size = config.limits["frame_bytes"]
    reply_size = min(frame_size, config.limits["queue_bytes"])

    with {:ok, _} <- Wire.encode(frame, frame_size),
         {:ok, _} <- Wire.encode(ready(frame), reply_size) do
      :ok
    else
      _ -> {:error, Error.new(:enforcement_unavailable, :admission, %{})}
    end
  end

  defp ready(frame) do
    frame
    |> Map.delete("configuration")
    |> Map.put("type", "ready")
  end

  defp hello(config) do
    plan = config.value.plan
    contract = plan.admission.registration.value["codec_contract"]

    %{
      "v" => 1,
      "type" => "hello",
      "instance_id" => plan.instance_key.instance_id,
      "generation" => plan.instance_key.generation,
      "descriptor_sha256" => plan.admission.descriptor.sha256,
      "contract_id" => contract["id"],
      "contract_sha256" => contract["sha256"],
      "configuration_sha256" => plan.configuration_sha256,
      "configuration" => plan.configuration,
      "decode_ms" => config.limits["request_ms"]
    }
  end

  defp stdout(<<>>, state), do: {:noreply, state}

  defp stdout(bytes, %{phase: phase} = state) when phase in [:starting, :pending] do
    case Wire.feed_one(state.wire, bytes) do
      {:ok, [], wire} -> {:noreply, %{state | wire: wire}}
      {:ok, [frame], %{buffer: <<>>} = wire} -> reply_frame(frame, %{state | wire: wire})
      _ -> close(state, failure(:protocol_fault))
    end
  end

  defp stdout(_, state), do: close(state, failure(:protocol_fault))

  defp reply_frame(frame, %{phase: :starting} = state) do
    with true <- frame == ready(hello(state.config)),
         :ok <- Configuration.admit(state.config),
         {:ok, now} <- timely(state, state.config.value.context),
         :ok <- active(state) do
      :ok = Slot.ready()
      Control.ready(state.ready_waiter)
      {:noreply, %{cancel(state) | phase: :ready, ready_waiter: nil, last_clock: now}}
    else
      {:error, %Error{}} = error -> close(state, error)
      _ -> close(state, failure(:protocol_fault))
    end
  end

  defp reply_frame(frame, %{phase: :pending} = state) do
    pending = state.pending

    with true <-
           frame["type"] in ["result", "refusal"] and frame["seq"] == pending.seq and
             frame["request_id"] == pending.call.context.request_id,
         true <- consistent?(frame, pending),
         result = output(frame, pending.call),
         :ok <- Configuration.admit(state.config),
         {:ok, now} <- timely(state, pending.call.context),
         :ok <- active(state, elem(pending.from, 0)) do
      :ok = Slot.release()
      reply(pending.from, result)
      Process.demonitor(pending.monitor, [:flush])
      {:noreply, %{cancel(state) | phase: :ready, pending: nil, last_clock: now}}
    else
      {:error, %Error{}} = error -> close(state, error)
      _ -> close(state, failure(:protocol_fault))
    end
  end

  defp consistent?(%{"type" => "refusal"}, _), do: true

  defp consistent?(%{"type" => "result", "value" => value}, pending),
    do: Projection.matches?(pending.projection, value, pending.call.plan.configuration)

  defp output(%{"type" => "result", "value" => value}, call), do: Result.new(value, call)
  defp output(%{"code" => "invalid_input"}, _), do: failure(:invalid_input)
  defp output(%{"code" => "unsupported_format"}, _), do: failure(:unsupported_format)
  defp output(%{"code" => "unsupported_value"}, _), do: failure(:unsupported_value)
  defp output(%{"code" => "output_limit"}, _), do: failure(:output_limit)

  defp close(%{phase: :closing} = state, _), do: {:noreply, state}

  defp close(%{claimed: false} = state, error) do
    :ok = Control.closing()
    :ok = Slot.close()
    finish(%{state | phase: :closing, failure: error}, :confirmed_local)
  end

  defp close(state, error) do
    :ok = Control.closing()
    :ok = Slot.close()
    state = %{cancel(state) | phase: :closing, failure: error}

    state = window(state, nil, state.config.limits["shutdown_ms"])

    start =
      case Configuration.clock(state.config) do
        {:ok, now} -> now
        _ -> nil
      end

    state = %{state | start: start, last_clock: start}
    :ok = stop_frame(state)
    # Even an expired stop must request cleanup. The smallest driver budget
    # is one millisecond and cannot extend the host's acceptance cutoff.
    ms = max(1, remaining_ms(state))

    case Configuration.driver(state.config, :close, [state.channel, ms]) do
      :ok -> {:noreply, arm(state)}
      _ -> finish(state, :unconfirmed)
    end
  end

  defp stop_frame(%{opened: false}), do: :ok

  defp stop_frame(state) do
    {:ok, bytes} = Wire.encode(%{"v" => 1, "type" => "stop"}, state.config.limits["frame_bytes"])
    # A failed stop submission does not suppress custody cleanup.
    Configuration.driver(state.config, :write, [state.channel, bytes])
    :ok
  end

  defp finish(state, outcome) do
    confirmed =
      state.phase == :closing and outcome == :confirmed_local and
        (not state.claimed or match?({:ok, _}, timely(state, nil)))

    error = if confirmed, do: state.failure, else: failure(:cleanup_unconfirmed)

    if state.pending do
      Process.demonitor(state.pending.monitor, [:flush])
      reply(state.pending.from, error)
    end

    reply(state.ready_waiter, error)
    reply(state.stop_waiter, if(confirmed, do: :ok, else: error))
    {:stop, :normal, cancel(state)}
  end

  defp reply(nil, _), do: :ok
  defp reply(from, result), do: GenServer.reply(from, result)

  # A valid frame can already be ahead of the timer message when the host
  # resumes. Keep the original elapsed cutoff through framing and admission.
  # The consumer clock can already include time spent waiting for the first sample.
  # Charge that time to the phase ceiling once, then intersect the cutoffs.
  defp admission_window(state, start, budget, entered, kind) do
    timed = window(state, start, budget)
    ceiling = entered + state.config.limits[kind] * 1000
    %{timed | cutoff: min(ceiling, timed.cutoff)}
  end

  defp window(state, start, budget) do
    cutoff = System.monotonic_time(:microsecond) + budget * 1000
    %{state | start: start, last_clock: start, budget: budget, cutoff: cutoff}
  end

  defp timely(state, context) do
    with {:ok, timed} <- checked_window(state, context), do: {:ok, timed.last_clock}
  end

  # Intersect the two clocks. A callback can advance either clock or both.
  defp checked_window(state, context) do
    with {:ok, now, remaining_ms} <-
           Configuration.timely(state.config, context, state.start, state.budget, state.last_clock),
         :ok <- unexpired(state) do
      cutoff = min(state.cutoff, System.monotonic_time(:microsecond) + remaining_ms * 1000)
      {:ok, %{state | last_clock: now, cutoff: cutoff}}
    end
  end

  # Monitors can be behind a valid reply in the mailbox. Recheck the
  # participants after consumer callbacks and before handoff or acceptance.
  defp active(state, caller \\ nil) do
    cond do
      not Process.alive?(state.config.value.owner) -> failure(:owner_lost)
      not Process.alive?(state.config.driver_pid) -> failure(:codec_unavailable)
      is_pid(caller) and not Process.alive?(caller) -> failure(:owner_lost)
      true -> :ok
    end
  end

  defp unexpired(state) do
    if remaining(state) > 0, do: :ok, else: failure(:deadline_exceeded)
  end

  defp remaining(state), do: state.cutoff - System.monotonic_time(:microsecond)

  defp remaining_ms(state), do: max(0, div(remaining(state) + 999, 1000))

  defp arm(state) do
    token = make_ref()
    timer = Process.send_after(self(), {:timeout, token}, remaining_ms(state))
    %{state | timer: {timer, token}}
  end

  defp cancel(%{timer: nil} = state), do: state

  defp cancel(%{timer: {ref, _}} = state) do
    Process.cancel_timer(ref)
    %{state | timer: nil}
  end

  @impl GenServer
  def format_status(status),
    do: Map.merge(status, %{state: :redacted, message: :redacted, reason: :redacted, log: []})

  defp failure(code), do: {:error, Error.new(code, :execution, %{})}
end
