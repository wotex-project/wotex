defmodule Wotex.Streams.Worker do
  @moduledoc false

  @retiring {__MODULE__, :retiring}

  @doc false
  @spec now() :: integer()
  def now, do: System.monotonic_time(:microsecond)

  @doc false
  @spec run(integer(), %{optional(reference()) => pid()}, (-> term())) ::
          {:done, term()} | :failure | :timeout | :lost
  def run(deadline, monitors, callback) do
    cond do
      not settled?(deadline) or deadline <= now() -> :timeout
      lost?(monitors) -> :lost
      true -> invoke_worker(deadline, monitors, callback)
    end
  end

  defp lost?(monitors), do: Enum.any?(monitors, fn {_, pid} -> not Process.alive?(pid) end)

  # Cancellation retires this session. Its one remaining callback, local
  # release, must pay for waiting for exit from its own finite budget.
  defp settled?(deadline) do
    case Process.get(@retiring) do
      nil ->
        true

      {pid, ref} ->
        receive do
          {:DOWN, ^ref, :process, ^pid, _} ->
            Process.delete(@retiring)
            true
        after
          remaining(deadline) -> false
        end
    end
  end

  defp invoke_worker(deadline, monitors, callback) do
    caller = self()
    token = :erlang.alias([:reply])

    worker =
      :erlang.spawn_opt(
        fn ->
          result = invoke(callback)
          send(token, {token, result})
          Process.unlink(caller)
        end,
        [:link, :monitor]
      )

    try do
      wait(token, worker, deadline, monitors, :failure)
    after
      :erlang.unalias(token)
      flush(token)
    end
  end

  defp wait(token, {pid, ref} = worker, deadline, monitors, result) do
    receive do
      {^token, reply} ->
        wait(token, worker, deadline, monitors, reply)

      {:DOWN, ^ref, :process, ^pid, :normal} ->
        completed(deadline, monitors, result)

      {:DOWN, ^ref, :process, ^pid, _} ->
        :failure

      {:DOWN, role_ref, :process, role, _} when :erlang.map_get(role_ref, monitors) == role ->
        cancel(worker, :lost)
    after
      remaining(deadline) -> cancel(worker, :timeout)
    end
  end

  defp completed(deadline, monitors, result) do
    cond do
      lost?(monitors) -> :lost
      now() >= deadline -> :timeout
      true -> result
    end
  end

  defp cancel({pid, _} = worker, reason) do
    Process.put(@retiring, worker)
    Process.exit(pid, :kill)
    reason
  end

  defp remaining(deadline), do: max(0, div(deadline - now() + 999, 1000))

  defp invoke(callback) do
    {:done, callback.()}
  catch
    _, _ -> :failure
  end

  defp flush(token) do
    receive do
      {^token, _} -> :ok
    after
      0 -> :ok
    end
  end
end
