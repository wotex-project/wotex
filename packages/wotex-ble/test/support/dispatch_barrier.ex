defmodule Wotex.BLE.DispatchBarrier do
  @moduledoc false

  import ExUnit.Assertions

  alias Wotex.BLE
  alias Wotex.BLE.{BlueZ, CoreBluetooth, Error, NativeFixture}

  @spec owner() :: pid()
  def owner do
    pid = spawn(fn -> Process.sleep(:infinity) end)
    ExUnit.Callbacks.on_exit(fn -> Process.exit(pid, :kill) end)
    pid
  end

  # Queue in a known order, then hold either the first call or the first
  # successful native reply ahead of the monitor message for the participant.
  @spec interrupt(BLE.Session.t(), map(), pid(), :lookup | :call | :reply, atom()) :: :ok
  def interrupt(session, address, owner, phase, lost) do
    pid = session.handle.pid
    ref = Process.monitor(pid)
    exercise(session, address, owner, phase, lost)
    expected = if lost == :connection, do: :killed, else: :normal
    assert_receive {:DOWN, ^ref, :process, ^pid, ^expected}, 2_000

    # A new write made after confirmed local exit never reached that connection.
    assert {:error, %Error{code: :disconnected, effect: :none}} =
             BLE.write(session, address, <<43>>, write_mode: :without_response)

    :ok
  end

  defp exercise(session, _, owner, :lookup, :owner) do
    pid = session.handle.pid

    lookup =
      case session.client do
        BlueZ -> &BlueZ.Connection.session/1
        CoreBluetooth -> &CoreBluetooth.Connection.session/1
      end

    task =
      suspended(pid, fn ->
        task = enqueue(pid, fn -> lookup.(pid) end)
        stop(owner)
        task
      end)

    assert {:error, %Error{code: :disconnected}} = Task.await(task)
  end

  defp exercise(session, address, owner, phase, lost) do
    pid = session.handle.pid
    tag = make_ref()
    if phase == :reply, do: :ok = :sys.install(pid, {observer(self(), tag), :waiting})

    {active, queued} =
      suspended(pid, fn ->
        active = if phase == :reply, do: enqueue(pid, session, address, :with_response)
        queued = if lost != :connection, do: enqueue(pid, session, address, :without_response)
        if phase == :call, do: interrupt_caller(lost, owner, active, queued, pid)
        {active, queued}
      end)

    if phase == :reply do
      try do
        assert_receive {^tag, :ack}, 2_000
        interrupt_caller(lost, owner, active, queued, pid)
      after
        send(pid, {tag, :release})
      end
    end

    check_outcome(session, lost, active, queued)
  end

  defp check_outcome(session, :queued, active, _) do
    if active, do: assert({:ok, :written} = Task.await(active))
    assert {:ok, _} = BLE.health_check(session)
    assert :ok = BLE.disconnect(session)
  end

  defp check_outcome(_, lost, active, queued) do
    if queued do
      assert {:error, %Error{code: :disconnected, effect: :none}} = Task.await(queued)
    end

    if active && lost != :active do
      assert {:error, %Error{code: :disconnected, effect: :unknown, retryable: false}} =
               Task.await(active)
    end
  end

  defp suspended(pid, fun) do
    :ok = :sys.suspend(pid)

    try do
      fun.()
    after
      :ok = :sys.resume(pid)
    end
  end

  defp interrupt_caller(:owner, owner, _, _, _), do: stop(owner)
  defp interrupt_caller(:connection, _, _, _, pid), do: stop(pid)
  defp interrupt_caller(:active, _, active, _, _), do: Task.shutdown(active, :brutal_kill)
  defp interrupt_caller(:queued, _, _, queued, _), do: Task.shutdown(queued, :brutal_kill)

  defp stop(pid) do
    ref = Process.monitor(pid)
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^pid, :killed}, 1_000
  end

  defp enqueue(pid, session, address, mode) do
    enqueue(pid, fn -> BLE.write(session, address, <<42>>, write_mode: mode) end)
  end

  defp enqueue(pid, operation) do
    task = Task.async(operation)
    caller = task.pid

    NativeFixture.eventually(fn ->
      {:messages, messages} = Process.info(pid, :messages)
      Enum.any?(messages, &match?({:"$gen_call", {^caller, _}, _}, &1))
    end)

    task
  end

  defp observer(parent, tag) do
    fn
      :waiting, {:in, {port, {:data, {:eol, line}}}}, _ when is_port(port) ->
        case Jason.decode(line) do
          {:ok, %{"ok" => true}} ->
            send(parent, {tag, :ack})

            receive do
              {^tag, :release} -> :done
            after
              4_000 -> :expired
            end

          _ ->
            :waiting
        end

      status, _, _ ->
        status
    end
  end
end
