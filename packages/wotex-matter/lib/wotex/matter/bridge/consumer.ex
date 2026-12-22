defmodule Wotex.Matter.Bridge.Consumer do
  @moduledoc """
  Runs your handlers when a Matter controller reads, writes or invokes something.

  `Wotex.Matter.Bridge.Connection` starts this process and passes requests to it. For each
  request it asks your policy, converts the input, calls the handler of the
  `Wotex.Runtime.ExposedThing` and converts the result. It opens no network connection.

  ## Options

  | Option | Value |
  | --- | --- |
  | `:generation` | The 16-byte ID of the connection |
  | `:receiver` | The only process that may submit requests and collect results |
  | `:clock` | A function that returns monotonic milliseconds and never waits |
  | `:policy` | A function of the request and the `Wotex.Runtime.Context`. Only `:allow` continues |
  | `:routes` | Which handler belongs to which Matter path |

  A key in `:routes` is `{thing_bytes, endpoint, cluster, member, native_operation}`. The value
  is a map:

  | Member | Value |
  | --- | --- |
  | `:exposed` | The `Wotex.Runtime.ExposedThing` |
  | `:operation` | `:readproperty`, `:writeproperty` or `:invokeaction` |
  | `:name` | The Property or Action. It must have a handler |
  | `:input` | A function of the payload and context that returns `{:ok, input}`. Convert units here |
  | `:result` | A function of the handler's return value and context that returns `:completed`, `:denied`, `:failed` or `:unknown` |

  There can be 1,024 routes, for 16 combinations of Thing and endpoint.

  The context has the request, route and Matter fabric under `:matter_bridge`. That the
  controller is known to the fabric does not mean that it may do this. Decide that in your
  policy.

  ## What the controller hears

  | What happens | Answer |
  | --- | --- |
  | The policy returns `:deny` | Denied |
  | The policy crashes or returns something else | Failed; the handler is not called |
  | `:input` fails | Failed; the handler is not called |
  | The handler or `:result` crashes | Unknown, because something may have happened |
  | Time is up | Unknown, also if the handler was not called yet |

  Nothing is tried twice. If the value of a Property changed, send it yourself before
  `:result` returns `:completed`; this does not happen automatically.

  ## Limits

  At most 16 requests can run or wait to be collected. All steps of a request share its
  deadline. When a result is ready, the receiver gets
  `{:wotex_matter_bridge_ready, owner, generation, id}` and calls `take_result/2` once.

  Request IDs must increase. If the receiver stops, the clock fails or the process is closed,
  running handlers are killed. The receiver must monitor this process, and must not repeat a
  write or Action that was refused or lost.
  """

  use GenServer

  alias Wotex.Matter.Bridge.{ClockProjection, ConsumerConfiguration, Execution, Wire}
  alias Wotex.Matter.Error
  alias Wotex.Runtime.Context

  @limit 16
  @type route_key ::
          {binary(), 3..65_534, non_neg_integer(), non_neg_integer(), :read | :write | :invoke}
  @type outcome :: :completed | :denied | :failed | :unknown
  @type route :: %{
          exposed: Wotex.Runtime.ExposedThing.t(),
          operation: :readproperty | :writeproperty | :invokeaction,
          name: String.t(),
          input: (term(), Context.t() -> {:ok, term()} | {:error, term()}),
          result: (term(), Context.t() -> outcome())
        }

  @doc "Starts the process that handles requests."
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(options) do
    with {:ok, configuration} <- ConsumerConfiguration.build(options),
         true <- Process.alive?(configuration.receiver),
         {:ok, now} <- sample(configuration.clock, nil) do
      GenServer.start_link(__MODULE__, Map.put(configuration, :last_ms, now))
    else
      {:error, error} -> {:error, error}
      _ -> {:error, Error.new(:invalid_options)}
    end
  end

  @doc "Uses temporary supervision so a lost generation is never restarted implicitly."
  @spec child_spec(keyword()) :: Supervisor.child_spec()
  def child_spec(options),
    do: %{id: __MODULE__, start: {__MODULE__, :start_link, [options]}, restart: :temporary}

  @doc "Gives it one request, with the deadline of that request."
  @spec submit(pid(), binary(), ClockProjection.t()) ::
          {:ok, pos_integer()} | {:error, Error.t()}
  def submit(owner, frame, projection) when is_pid(owner),
    do: call(owner, {:submit, frame, projection})

  def submit(_, _, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Collects a staged result once, retaining credit until this call."
  @spec take_result(pid(), pos_integer()) :: {:ok, binary()} | {:error, Error.t()}
  def take_result(owner, id) when is_pid(owner), do: call(owner, {:take_result, id})
  def take_result(_, _), do: {:error, Error.new(:invalid_handle)}

  @doc "Closes execution and joins its owned tasks; no handler is retried."
  @spec close(pid()) :: :ok | {:error, Error.t()}
  def close(owner) when is_pid(owner) do
    GenServer.stop(owner, :normal)
  catch
    :exit, {:noproc, _} -> :ok
    :exit, _ -> {:error, Error.new(:owner_closed)}
  end

  def close(_), do: {:error, Error.new(:invalid_handle)}

  @impl GenServer
  def init(configuration) do
    Process.flag(:trap_exit, true)

    case Task.Supervisor.start_link(max_children: @limit) do
      {:ok, tasks} ->
        {:ok,
         Map.merge(configuration, %{
           tasks: tasks,
           receiver_monitor: Process.monitor(configuration.receiver),
           pending: %{},
           references: %{},
           last_id: 0
         })}

      _ ->
        {:stop, Error.new(:invalid_options)}
    end
  end

  @impl GenServer
  def handle_call({:submit, frame, projection}, {receiver, _}, %{receiver: receiver} = state) do
    started = System.monotonic_time(:millisecond)

    with {:ok, request} <- Wire.decode_request(frame, state.generation),
         true <- request.id > state.last_id,
         {:ok, now} <- sample(state.clock, state.last_ms) do
      state = %{state | last_id: request.id, last_ms: now}
      admit(request, projection, started, state)
    else
      :error -> {:stop, :normal, {:error, Error.new(:invalid_transport_context)}, state}
      _ -> {:stop, :normal, {:error, Error.new(:invalid_frame)}, state}
    end
  end

  def handle_call({:take_result, id}, {receiver, _}, %{receiver: receiver} = state) do
    case Map.get(state.pending, id) do
      %{frame: frame, task: nil} ->
        {:reply, {:ok, frame}, %{state | pending: Map.delete(state.pending, id)}}

      _ ->
        {:reply, {:error, Error.new(:invalid_request)}, state}
    end
  end

  def handle_call({:execution_clock, id, token}, {worker, _}, state) do
    case Map.get(state.pending, id) do
      %{token: ^token, task: %Task{pid: ^worker}} = entry ->
        case sample(state.clock, state.last_ms) do
          {:ok, now} ->
            reply = if timely?(entry, now), do: :ok, else: :elapsed
            {:reply, reply, %{state | last_ms: now}}

          _ ->
            {:stop, :normal, :elapsed, state}
        end

      _ ->
        {:reply, :elapsed, state}
    end
  end

  def handle_call(_, _, state), do: {:reply, {:error, Error.new(:invalid_request)}, state}

  @impl GenServer
  def handle_info({reference, outcome}, state) when is_reference(reference) do
    case Map.fetch(state.references, reference) do
      {:ok, id} ->
        entry = Map.fetch!(state.pending, id)
        {:noreply, %{state | pending: Map.put(state.pending, id, %{entry | outcome: outcome})}}

      _ ->
        {:noreply, state}
    end
  end

  def handle_info({:DOWN, monitor, :process, _, _}, %{receiver_monitor: monitor} = state),
    do: {:stop, :normal, state}

  def handle_info({:DOWN, reference, :process, _, _}, state) do
    case Map.fetch(state.references, reference) do
      {:ok, id} -> finish(id, Map.fetch!(state.pending, id).outcome || :unknown, state)
      _ -> {:noreply, state}
    end
  end

  def handle_info({:execution_expired, id, token}, state) do
    case Map.get(state.pending, id) do
      %{token: ^token, task: %Task{} = task} ->
        Task.shutdown(task, :brutal_kill)
        {:noreply, stage(id, :unknown, state)}

      _ ->
        {:noreply, state}
    end
  end

  def handle_info({:EXIT, tasks, _}, %{tasks: tasks} = state), do: {:stop, :normal, state}
  def handle_info(_, state), do: {:noreply, state}

  @impl GenServer
  def terminate(_, state) do
    for {_, entry} <- state.pending, entry.timer, do: Process.cancel_timer(entry.timer)
    for {_, entry} <- state.pending, entry.task, do: Task.shutdown(entry.task, :brutal_kill)
    if Process.alive?(state.tasks), do: Supervisor.stop(state.tasks, :normal)
    :ok
  end

  @impl GenServer
  def format_status(status) do
    Map.new(status, fn
      {:state, state} -> {:state, %{pending: map_size(state.pending), limit: @limit}}
      {:message, _} -> {:message, :redacted}
      {:reason, _} -> {:reason, :redacted}
      {:log, _} -> {:log, []}
      entry -> entry
    end)
  end

  defp admit(request, projection, started, state) do
    native_deadline = request.deadline_native_ms
    now = state.last_ms

    with true <- map_size(state.pending) < @limit,
         {:ok, deadline} <-
           ClockProjection.deadline(projection, state.generation, native_deadline, now) do
      path = request.path
      key = {request.thing, path.endpoint, path.cluster, path.member, request.operation}

      cutoff = started + (deadline - now)

      if cutoff > System.monotonic_time(:millisecond) do
        start_execution(request, Map.get(state.routes, key), deadline, cutoff, state)
      else
        {:reply, {:error, Error.new(:deadline_exceeded)}, state}
      end
    else
      false -> {:reply, {:error, Error.new(:busy)}, state}
      {:error, error} -> {:reply, {:error, error}, state}
    end
  end

  defp start_execution(request, nil, deadline, _, state) do
    entry = %{
      task: nil,
      timer: nil,
      deadline: deadline,
      token: make_ref(),
      frame: nil,
      outcome: nil
    }

    state = %{state | pending: Map.put(state.pending, request.id, entry)}
    {:reply, {:ok, request.id}, stage(request.id, :denied, state)}
  end

  defp start_execution(request, route, deadline, cutoff, state) do
    owner = self()
    token = make_ref()
    context = context(request, route, deadline)
    policy = state.policy

    task =
      Task.Supervisor.async_nolink(
        state.tasks,
        fn -> Execution.run(owner, request.id, token, request, route, context, policy) end,
        shutdown: :brutal_kill
      )

    timer = Process.send_after(owner, {:execution_expired, request.id, token}, cutoff, abs: true)
    entry = %{task: task, timer: timer, deadline: deadline, token: token, frame: nil, outcome: nil}

    {:reply, {:ok, request.id},
     %{
       state
       | pending: Map.put(state.pending, request.id, entry),
         references: Map.put(state.references, task.ref, request.id)
     }}
  rescue
    RuntimeError -> {:reply, {:error, Error.new(:busy)}, state}
  end

  defp context(request, route, deadline) do
    Context.new!(
      request_id:
        "matter-bridge:" <>
          Base.encode16(request.generation, case: :lower) <> ":" <> Integer.to_string(request.id),
      deadline: deadline,
      metadata: %{
        matter_bridge: %{
          request: request,
          operation: route.operation,
          affordance_name: route.name
        }
      }
    )
  end

  defp finish(id, outcome, state) do
    entry = Map.fetch!(state.pending, id)

    case sample(state.clock, state.last_ms) do
      {:ok, now} ->
        outcome =
          if timely?(entry, now) and outcome in [:completed, :denied, :failed, :unknown],
            do: outcome,
            else: :unknown

        {:noreply, stage(id, outcome, %{state | last_ms: now})}

      _ ->
        {:stop, :normal, state}
    end
  end

  defp timely?(entry, now) do
    now < entry.deadline and Process.read_timer(entry.timer) not in [false, 0]
  end

  defp stage(id, outcome, state) do
    entry = Map.fetch!(state.pending, id)
    if entry.timer, do: Process.cancel_timer(entry.timer)
    {:ok, frame} = Wire.encode_result(state.generation, id, outcome)
    ready = %{entry | task: nil, timer: nil, frame: frame}

    references =
      if entry.task, do: Map.delete(state.references, entry.task.ref), else: state.references

    send(state.receiver, {:wotex_matter_bridge_ready, self(), state.generation, id})
    %{state | pending: Map.put(state.pending, id, ready), references: references}
  end

  defp sample(clock, previous) do
    now = clock.()

    if is_integer(now) and now in -0x8000000000000000..0x7FFFFFFFFFFFFFFF and
         (is_nil(previous) or now >= previous),
       do: {:ok, now},
       else: :error
  rescue
    _ -> :error
  catch
    _, _ -> :error
  end

  defp call(owner, message) do
    GenServer.call(owner, message)
  catch
    :exit, {:noproc, _} -> {:error, Error.new(:owner_closed)}
    :exit, _ -> {:error, Error.with_effect(Error.new(:owner_closed), :unknown)}
  end
end
