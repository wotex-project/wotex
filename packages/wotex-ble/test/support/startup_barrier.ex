defmodule Wotex.BLE.StartupBarrier do
  @moduledoc false

  import ExUnit.Assertions

  alias Wotex.BLE.Error

  @spec owner() :: pid()
  def owner do
    pid = spawn(fn -> Process.sleep(:infinity) end)
    ExUnit.Callbacks.on_exit(fn -> Process.exit(pid, :kill) end)
    pid
  end

  # Stop a real GenServer just before it processes a successful receipt.
  # The following DOWN or timeout must not be required for it to notice loss.
  @spec interrupt(pid(), atom(), pid(), atom() | integer()) :: :ok
  def interrupt(connection, phase, owner, cause) do
    tag = make_ref()
    parent = self()
    connection_ref = Process.monitor(connection)
    :ok = :sys.install(connection, {observer(phase, parent, tag), :waiting})

    {starter, starter_ref} =
      spawn_monitor(fn ->
        result = GenServer.call(connection, :open, :infinity)
        send(parent, {tag, :result, result})
      end)

    try do
      assert_receive {^tag, :held}, 3_000

      case cause do
        :owner -> stop(owner, Process.monitor(owner))
        :starter -> stop(starter, starter_ref)
        deadline -> Process.sleep(max(0, deadline - System.monotonic_time(:millisecond) + 1))
      end
    after
      send(connection, {tag, :release})
    end

    receive do
      {:DOWN, ^connection_ref, :process, ^connection, :normal} -> :ok
      {^tag, :advanced, status} -> flunk("startup advanced to #{status} after #{phase}")
    after
      3_000 -> flunk("connection did not retire after #{phase}")
    end

    unless cause == :starter do
      code = if cause == :owner, do: :disconnected, else: :timeout
      assert_receive {^tag, :result, {:error, %Error{code: ^code}}}, 1_000
      assert_receive {:DOWN, ^starter_ref, :process, ^starter, :normal}, 1_000
    end

    :ok
  end

  defp stop(pid, ref) do
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^ref, :process, ^pid, :killed}, 1_000
  end

  defp observer(phase, parent, tag) do
    fn
      :waiting, {:in, message}, _ ->
        if receipt(message) == phase do
          send(parent, {tag, :held})

          receive do
            {^tag, :release} -> :released
          after
            4_000 -> :expired
          end
        else
          :waiting
        end

      :released, {:noreply, state}, _ ->
        status = Map.get(state, :phase) || Map.fetch!(state, :status)
        if status != :closing, do: send(parent, {tag, :advanced, status})
        :done

      stage, _, _ ->
        stage
    end
  end

  defp receipt({:"$gen_call", _, :open}), do: :requested

  defp receipt({type, pid, {:ok, _}}) when type in [:native_artifacts, :verified] and is_pid(pid),
    do: :verified

  defp receipt({port, {:data, {:eol, line}}}) when is_port(port) do
    case Jason.decode(line) do
      {:ok, %{"event" => "ready"}} -> :ready
      {:ok, %{"id" => "open", "ok" => true}} -> :open
      {:ok, %{"id" => "1", "ok" => true}} -> :discovered
      _ -> nil
    end
  end

  defp receipt(_), do: nil
end
