defmodule Wotex.Streams.Worker do
  @moduledoc false

  @doc false
  @spec now() :: integer()
  def now, do: System.monotonic_time(:microsecond)

  @doc false
  @spec run(integer(), (-> term())) :: {:done, term()} | :failure | :timeout | :lost
  def run(deadline, callback) do
    if deadline <= now() do
      :timeout
    else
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
        wait(token, pid, ref, deadline)
      after
        :erlang.unalias(token)
        Process.demonitor(ref, [:flush])
        Process.exit(pid, :kill)
        flush(token)
      end
    end
  end

  defp wait(token, pid, ref, deadline) do
    receive do
      {^token, result} -> if now() < deadline, do: result, else: :timeout
      {:DOWN, ^ref, :process, ^pid, _} -> :failure
      {:DOWN, _, :process, _, _} -> :lost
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
