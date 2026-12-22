defmodule Wotex.Lab.Adapters.Runtime.Loopback.Session do
  @moduledoc """
  Ends a subscription when its simulated Thing ends.

  With a real transport, a lost connection ends a process. This process does the same: it monitors the Thing and stops with
  it, so the subscription reports `:transport_down`.
  """

  @doc "Starts a session linked to the calling subscription process."
  @spec start(pid()) :: pid()
  def start(host) when is_pid(host) do
    spawn_link(fn ->
      monitor = Process.monitor(host)

      receive do
        {:DOWN, ^monitor, :process, ^host, _} -> exit({:shutdown, :host_down})
        :close -> :ok
      end
    end)
  end

  @doc "Closes the session; the linked exit is `:normal`."
  @spec close(pid()) :: :ok
  def close(session) when is_pid(session) do
    send(session, :close)
    :ok
  end
end
