defmodule ArchiveModel.Workers do
  @moduledoc false

  import ExUnit.Assertions

  @command [:ex_maude, :server, :command_start]
  @receipt [:ex_maude, :verification, :search_run, :stop]

  @spec observe((reference() -> term())) :: term()
  def observe(run) do
    tag = make_ref()
    :ok = :telemetry.attach_many(tag, [@command, @receipt], &__MODULE__.event/4, {tag, self()})

    try do
      run.(tag)
    after
      :ok = :telemetry.detach(tag)
    end
  end

  # Pause the worker on the first *actual* command per Port. No input,
  # output, interpreter command or private backend state is substituted.
  @spec event([atom()], map(), map(), {reference(), pid()}) :: term()
  def event(@command, _, %{backend: :port, pid: worker}, {tag, test}) when worker == self() do
    unless Process.put(tag, true) do
      monitor = Process.monitor(test)
      send(test, {tag, :running, worker})

      receive do
        {^tag, :continue} -> :ok
        {:DOWN, ^monitor, :process, ^test, _} -> :ok
      after
        6_000 -> send(test, {tag, :hold_expired})
      end

      Process.demonitor(monitor, [:flush])
    end
  end

  def event(@receipt, %{count: 1}, %{backend: :port} = metadata, {tag, test}) do
    send(test, {tag, :receipt, self(), metadata})
  end

  @spec hold(reference()) :: map()
  def hold(tag) do
    assert_receive {^tag, :running, worker}, 3_000
    {:links, links} = Process.info(worker, :links)
    [port] = Enum.filter(links, &is_port/1)
    assert {:connected, ^worker} = Port.info(port, :connected)
    assert {:name, name} = Port.info(port, :name)
    assert List.to_string(name) == System.fetch_env!("WOTEX_ROUTINES_MAUDE_PATH")
    assert {:os_pid, os_pid} = Port.info(port, :os_pid)
    {output, 0} = inspect_process(os_pid)
    assert String.trim(output) == Integer.to_string(os_pid)

    %{
      worker: worker,
      port: port,
      os_pid: os_pid,
      tag: tag,
      process_ref: Process.monitor(worker),
      port_ref: :erlang.monitor(:port, port)
    }
  end

  @spec release(map()) :: :ok
  def release(observed) do
    send(observed.worker, {observed.tag, :continue})
    :ok
  end

  @spec retired(map(), atom()) :: :ok
  def retired(observed, reason), do: retired(observed, reason, reason)

  @spec retired(map(), term(), atom()) :: :ok
  def retired(
        %{worker: worker, port: port, process_ref: wm, port_ref: pm, os_pid: id},
        reason,
        port_reason
      ) do
    assert_receive {:DOWN, ^wm, :process, ^worker, ^reason}, 3_000
    assert_receive {:DOWN, ^pm, :port, ^port, ^port_reason}, 3_000
    assert Port.info(port) == nil
    await_exit(id, System.monotonic_time(:millisecond) + 1_500)
  end

  defp inspect_process(pid) do
    clear = Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
    System.cmd("ps", ["-p", Integer.to_string(pid), "-o", "pid="], env: clear)
  end

  defp await_exit(id, deadline) do
    case inspect_process(id) do
      {"", 1} ->
        :ok

      {_, 0} ->
        assert System.monotonic_time(:millisecond) < deadline
        Process.sleep(5)
        await_exit(id, deadline)
    end
  end

  @spec receipt(reference(), pid(), atom()) :: :ok
  def receipt(tag, caller, expected) do
    assert_receive {^tag, :receipt, ^caller, metadata}, 3_000
    assert metadata == %{backend: :port, termination: expected}
    :ok
  end

  @spec clear(reference()) :: :ok
  def clear(tag) do
    refute_received {^tag, :hold_expired}
    refute_received {^tag, :running, _}
    refute_received {^tag, :receipt, _, _}
    :ok
  end
end
