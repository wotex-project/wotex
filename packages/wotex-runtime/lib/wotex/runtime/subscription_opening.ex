defmodule Wotex.Runtime.SubscriptionOpening do
  @moduledoc """
  Connects a subscription in the background, so that it can still be stopped.

  This is an internal part of `Wotex.Runtime.Subscription`. Connecting can take long and runs in
  the code of a protocol package. If the subscription did that itself, it could not react to
  anything else.

  A guard process therefore runs the connecting code in a worker, and stops the worker if the
  subscription ends or cancels. If the connection was just made at that moment, it is returned,
  so that the subscription can close it.

  The worker stays alive afterwards, because the protocol package may have linked its connection
  to it. If that connection or the worker ends unexpectedly, the subscription is told. Inspecting
  the process does not show the callback or its result.
  """

  use GenServer

  @doc false
  @spec start(pid(), (-> term())) :: {:ok, map()} | {:error, term()}
  def start(owner, function) do
    reference = make_ref()

    case GenServer.start(__MODULE__, {owner, reference, function}) do
      {:ok, pid} -> {:ok, %{pid: pid, reference: reference, monitor: Process.monitor(pid)}}
      error -> {:error, error}
    end
  end

  @doc false
  @spec claim(map()) :: term()
  def claim(opening), do: call(opening, :claim)

  @doc false
  @spec cancel(map()) :: term()
  def cancel(opening), do: call(opening, :cancel)

  @impl GenServer
  def init({owner, reference, function}) do
    Process.flag(:trap_exit, true)
    monitor = Process.monitor(owner)
    guardian = self()

    {worker, worker_monitor} =
      :erlang.spawn_opt(fn -> run(guardian, reference, function) end, [:link, :monitor])

    {:ok,
     %{
       owner: owner,
       reference: reference,
       monitor: monitor,
       worker: worker,
       worker_monitor: worker_monitor,
       result: :pending,
       claimed?: false
     }}
  end

  @impl GenServer
  def handle_call(
        {reference, :claim},
        {owner, _},
        %{reference: reference, owner: owner, claimed?: false, result: result} = state
      )
      when result != :pending do
    {:reply, result, %{state | result: nil, claimed?: true}}
  end

  def handle_call({reference, :cancel}, {owner, _}, %{reference: reference, owner: owner} = state) do
    state = stop_worker(state)
    result = if state.claimed? or state.result == :pending, do: :none, else: state.result
    {:reply, result, %{state | result: nil, claimed?: true}}
  end

  def handle_call(_, _, state), do: {:reply, :none, state}

  @impl GenServer
  def handle_info(
        {:opening_result, reference, result},
        %{reference: reference, claimed?: false, result: :pending} = state
      ) do
    send(state.owner, {:wotex_opening, reference, :ready})
    {:noreply, %{state | result: result}}
  end

  def handle_info({:opening_transport_down, reference}, %{reference: reference} = state) do
    send(state.owner, {:wotex_opening, reference, :transport_down})
    {:noreply, state}
  end

  def handle_info({:DOWN, monitor, :process, _, _}, %{monitor: monitor} = state),
    do: {:stop, :normal, stop_worker(state)}

  def handle_info({:DOWN, monitor, :process, _, _}, %{worker_monitor: monitor} = state) do
    send(state.owner, {:wotex_opening, state.reference, :transport_down})
    {:noreply, %{state | worker: nil, worker_monitor: nil}}
  end

  def handle_info(_, state), do: {:noreply, state}

  @impl GenServer
  def format_status(status) do
    Map.new(status, fn
      {:state, state} -> {:state, %{claimed?: state.claimed?, pending?: state.result == :pending}}
      {:message, _} -> {:message, :redacted}
      {:reason, _} -> {:reason, :redacted}
      {:log, _} -> {:log, []}
      entry -> entry
    end)
  end

  defp run(guardian, reference, function) do
    Process.flag(:trap_exit, true)
    worker = self()
    spawn(fn -> watch_worker(guardian, worker) end)
    result = function.()
    send(guardian, {:opening_result, reference, result})
    proxy(guardian, reference)
  end

  # Exit trapping must cover the callback's linked-resource cleanup. This
  # independent monitor still interrupts a blocked callback if its guardian dies.
  defp watch_worker(guardian, worker) do
    guardian_monitor = Process.monitor(guardian)
    worker_monitor = Process.monitor(worker)

    receive do
      {:DOWN, ^guardian_monitor, :process, ^guardian, _} ->
        Process.exit(worker, :kill)

      {:DOWN, ^worker_monitor, :process, ^worker, _} ->
        :ok
    end
  end

  # The callback may have linked a transport to its calling process. Keep that
  # link endpoint alive without retaining the callback or ExecutionContext.
  defp proxy(guardian, reference) do
    :erlang.garbage_collect()

    receive do
      {:EXIT, ^guardian, _} ->
        exit(:shutdown)

      {:EXIT, _, :normal} ->
        proxy(guardian, reference)

      {:EXIT, _, _} ->
        send(guardian, {:opening_transport_down, reference})
        proxy(guardian, reference)

      _ ->
        proxy(guardian, reference)
    end
  end

  defp stop_worker(%{worker: nil} = state), do: state

  defp stop_worker(state) do
    Process.exit(state.worker, :kill)
    monitor = state.worker_monitor

    receive do
      {:DOWN, ^monitor, :process, _, _} -> :ok
    after
      100 -> Process.demonitor(monitor, [:flush])
    end

    reference = state.reference

    result =
      receive do
        {:opening_result, ^reference, result} -> result
      after
        0 -> state.result
      end

    %{state | worker: nil, worker_monitor: nil, result: result}
  end

  defp call(opening, operation) do
    GenServer.call(opening.pid, {opening.reference, operation}, 1000)
  catch
    :exit, _ -> :none
  end
end
