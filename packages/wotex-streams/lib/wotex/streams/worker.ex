defmodule Wotex.Streams.Worker do
  @moduledoc false

  @doc false
  @spec now() :: integer()
  def now, do: System.monotonic_time(:microsecond)

  @doc false
  @spec run(integer(), %{optional(reference()) => pid()}, (-> term())) ::
          {:done, term()} | :failure | :timeout | :lost
  def run(deadline, monitors, callback) do
    cond do
      deadline <= now() -> :timeout
      Enum.any?(monitors, fn {_, pid} -> not Process.alive?(pid) end) -> :lost
      true -> invoke_worker(deadline, monitors, callback)
    end
  end

  defp invoke_worker(deadline, monitors, callback) do
    caller = self()
    token = :erlang.alias([:reply])

    {pid, ref} =
      :erlang.spawn_opt(
        fn ->
          result = invoke(callback)
          send(token, {token, result})
          Process.unlink(caller)
        end,
        [:link, :monitor]
      )

    try do
      wait(token, pid, ref, deadline, monitors)
    after
      :erlang.unalias(token)
      Process.demonitor(ref, [:flush])
      Process.exit(pid, :kill)
      flush(token)
    end
  end

  defp wait(token, pid, ref, deadline, monitors) do
    receive do
      {^token, result} -> if now() < deadline, do: result, else: :timeout
      {:DOWN, ^ref, :process, ^pid, _} -> :failure
      {:DOWN, role_ref, :process, role, _} when :erlang.map_get(role_ref, monitors) == role -> :lost
    after
      max(0, div(deadline - now() + 999, 1000)) -> :timeout
    end
  end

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
