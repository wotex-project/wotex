defmodule Wotex.Routines.Driver do
  @moduledoc """
  Wakes your application when routines may need evaluating again.

  Add the child from `specification/1` to your own supervisor. The driver calls the
  `Wotex.Routines.DriverHost` you supply. A wakeup only says that it is time to look:
  it carries no time to evaluate with and no permission to act.
  """

  use GenServer
  alias Wotex.Routines.{DriverHandle, DriverInbox, Error}

  @fields [:id, :host, :context, :capacity, :poll_ms, :work_timeout_ms]
  @causes [:manual, :basis_changed, :poll]
  @maximum 9_223_372_036_854_775_807

  @doc "Validates explicit options and returns an OTP child map without starting anything."
  @spec specification(term()) :: {:ok, map()} | {:error, Error.t()}
  def specification(options) do
    with :ok <- options(options) do
      {:ok,
       %{
         id: options.id,
         start: {__MODULE__, :start_link, [options]},
         type: :worker,
         restart: :transient,
         shutdown: 5000
       }}
    end
  end

  @doc "Starts the configured driver only when explicitly invoked by its consumer."
  @spec start_link(term()) :: GenServer.on_start() | {:error, Error.t()}
  def start_link(options) do
    with :ok <- options(options), do: GenServer.start_link(__MODULE__, options)
  end

  @doc "Retrieves the handle of a local driver within the selected call timeout."
  @spec handle(term(), term()) :: {:ok, DriverHandle.t()} | {:error, Error.t()}
  def handle(pid, timeout) do
    with {:ok, handle} <- DriverInbox.lookup(pid),
         :ok <- call_timeout(timeout) do
      call(handle, :handle, timeout)
    end
  end

  @doc "Atomically publishes a bounded wakeup. A refused wakeup never occupies a queue slot."
  @spec notify(term(), term()) :: :ok | {:error, Error.t()}
  def notify(handle, cause) do
    with :ok <- DriverInbox.validate(handle),
         true <- cause in @causes,
         {:ok, wake} <- DriverInbox.publish(handle, cause) do
      signal(wake)
    else
      false -> Error.refusal(:invalid_wakeup)
      error -> error
    end
  end

  @doc "Returns bounded operational counters, never private consumer context or semantic admission."
  @spec status(term(), term()) :: {:ok, map()} | {:error, Error.t()}
  def status(handle, timeout) do
    with :ok <- DriverInbox.validate(handle),
         :ok <- call_timeout(timeout) do
      call(handle, :status, timeout)
    end
  end

  @doc "Permanently closes admission and waits for worker and driver retirement. A timeout does not reopen admission."
  @spec retire(term(), term()) :: :ok | {:error, Error.t()}
  def retire(handle, timeout) do
    with :ok <- DriverInbox.validate(handle),
         :ok <- call_timeout(timeout) do
      monitor = Process.monitor(handle.pid)

      case DriverInbox.close(handle.counter) do
        {:ok, wake} -> signal(wake)
        {:error, _} -> :ok
      end

      receive do
        {:DOWN, ^monitor, :process, _, :normal} -> :ok
        {:DOWN, ^monitor, :process, _, _} -> Error.refusal(:retired_driver)
      after
        timeout ->
          Process.demonitor(monitor, [:flush])
          Error.refusal(:driver_call_timeout)
      end
    end
  end

  defp signal(wake) do
    send(wake, {:wake, wake})
    :ok
  end

  defp options(options)
       when is_map(options) and not is_struct(options) and map_size(options) == 6 do
    valid =
      Enum.sort(Map.keys(options)) == Enum.sort(@fields) and
        identity_options?(options) and
        work_options?(options) and
        polling?(options[:poll_ms])

    if valid, do: :ok, else: Error.refusal(:invalid_driver_options)
  end

  defp options(_), do: Error.refusal(:invalid_driver_options)

  defp identity_options?(options) do
    is_binary(options[:id]) and byte_size(options[:id]) in 1..256 and String.valid?(options[:id]) and
      is_atom(options[:host]) and Code.ensure_loaded?(options[:host]) and
      function_exported?(options[:host], :wakeup, 3)
  end

  defp work_options?(options) do
    is_integer(options[:capacity]) and options[:capacity] in 1..64 and
      is_integer(options[:work_timeout_ms]) and options[:work_timeout_ms] in 1..60_000
  end

  defp polling?(nil), do: true
  defp polling?(value), do: is_integer(value) and value in 1..604_800_000

  defp call(handle, request, timeout) do
    GenServer.call(handle.pid, {handle.token, request}, timeout)
  catch
    :exit, {:timeout, _} -> Error.refusal(:driver_call_timeout)
    :exit, _ -> Error.refusal(:retired_driver)
  end

  defp call_timeout(timeout) when is_integer(timeout) and timeout in 1..60_000, do: :ok
  defp call_timeout(_), do: Error.refusal(:invalid_call_timeout)

  @impl GenServer
  @doc false
  @spec init(map()) :: {:ok, map()}
  def init(options) do
    Process.flag(:trap_exit, true)
    {handle, wake} = DriverInbox.new(options.capacity)

    state = %{
      options: options,
      handle: handle,
      wake: wake,
      worker: nil,
      sweep: sweep(),
      poll: poll(options.poll_ms),
      stats: %{completed: 0, failed: 0, timed_out: 0, dropped: 0}
    }

    {:ok, state}
  end

  @impl GenServer
  @doc false
  @spec handle_call(term(), GenServer.from(), map()) :: tuple()
  def handle_call({token, :handle}, _, %{handle: %{token: token}} = state) do
    {:reply, {:ok, state.handle}, state}
  end

  def handle_call({token, :status}, _, %{handle: %{token: token}} = state) do
    status = Map.merge(state.stats, DriverInbox.status(state.handle.counter))
    {:reply, {:ok, status}, state}
  end

  def handle_call(_, _, state), do: {:reply, Error.refusal(:invalid_driver_request), state}

  @impl GenServer
  @doc false
  @spec handle_info(term(), map()) :: tuple()
  def handle_info({:wake, wake}, %{wake: wake} = state) do
    next(%{state | wake: DriverInbox.rearm(state.handle.counter)})
  end

  def handle_info({:timeout, timer, :sweep}, %{sweep: timer} = state) when is_reference(timer) do
    next(%{state | sweep: sweep()})
  end

  def handle_info({:timeout, timer, :poll}, %{poll: timer} = state) when is_reference(timer) do
    next(%{state | poll: poll(state.options.poll_ms)}, true)
  end

  def handle_info(
        {:timeout, timer, :work},
        %{worker: %{timeout: timer, phase: :running} = worker} = state
      ) do
    state = finish(state, :timed_out)
    Process.exit(worker.pid, :kill)
    {:noreply, %{state | worker: %{worker | phase: :timed_out}}}
  end

  def handle_info(
        {:DOWN, monitor, :process, pid, reason},
        %{worker: %{pid: pid, monitor: monitor} = worker} = state
      ) do
    cancel(worker.timeout)
    outcome = if reason == :normal and worker.phase == :running, do: :completed, else: :failed
    state = finish(%{state | worker: nil}, outcome)
    next(state)
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl GenServer
  @doc false
  @spec terminate(term(), map()) :: :ok
  def terminate(_, state) do
    DriverInbox.close(state.handle.counter)
    cancel(state.poll)
    cancel(state.sweep)
    if state.worker, do: Process.exit(state.worker.pid, :kill)
    :ok
  end

  @impl GenServer
  @doc false
  @spec format_status(map()) :: %{
          required(:state) => :private_consumer_state,
          optional(term()) => term()
        }
  def format_status(status), do: Map.put(status, :state, :private_consumer_state)

  defp next(state, poll? \\ false) do
    case DriverInbox.claim(state.handle.counter, poll?) do
      :closed -> stop(state)
      :idle -> {:noreply, state}
      {:start, cause} -> {:noreply, start(state, cause)}
    end
  end

  defp stop(%{worker: nil} = state), do: {:stop, :normal, state}
  defp stop(%{worker: %{phase: :retiring}} = state), do: {:noreply, state}

  defp stop(%{worker: worker} = state) do
    cancel(state.poll)
    cancel(state.sweep)
    cancel(worker.timeout)
    Process.exit(worker.pid, :kill)
    {:noreply, %{state | worker: %{worker | phase: :retiring}, poll: nil, sweep: nil}}
  end

  defp start(state, cause) do
    options = state.options
    timeout = :erlang.start_timer(options.work_timeout_ms, self(), :work)

    # A worker's monitor is the single completion signal. The next callback
    # cannot overlap a previous callback that already reported its result.
    {pid, monitor} =
      :erlang.spawn_opt(
        fn ->
          if invoke(options, cause) != :ok, do: exit(:driver_work_failed)
        end,
        [:link, :monitor]
      )

    %{state | worker: %{pid: pid, monitor: monitor, timeout: timeout, phase: :running}}
  end

  defp invoke(options, cause) do
    case options.host.wakeup(options.context, cause, %{work_timeout_ms: options.work_timeout_ms}) do
      :ok -> :ok
      _ -> :error
    end
  rescue
    _ -> :error
  catch
    _, _ -> :error
  end

  defp poll(nil), do: nil
  defp poll(ms), do: :erlang.start_timer(ms, self(), :poll)

  # A producer may exit after its atomic publication and before signaling.
  # This timer only recovers published work. It never issues a host poll.
  defp sweep, do: :erlang.start_timer(100, self(), :sweep)

  defp cancel(nil), do: :ok

  defp cancel(timer) do
    Process.cancel_timer(timer)
    :ok
  end

  defp finish(state, outcome) do
    dropped = DriverInbox.finish(state.handle.counter, outcome)

    stats =
      state.stats
      |> Map.update!(outcome, &min(@maximum, &1 + 1))
      |> Map.update!(:dropped, &min(@maximum, &1 + dropped))

    %{state | stats: stats}
  end
end
