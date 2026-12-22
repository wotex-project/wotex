# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Directory.Repository) do
  defmodule Wotex.Lab.Adapters.Directory.Clock do
    @moduledoc """
    A clock for a Directory that you control yourself.

    | State | Time |
    | --- | --- |
    | `{:fixed, datetime}` | Always the same |
    | `{:agent, pid}` | Changes only when you call `advance/2` with a number of seconds |

    Use it to test expiry without waiting. In production, use `Wotex.Directory.Clock.System`.
    """

    @behaviour Wotex.Directory.Clock

    @doc "Starts an advancing clock agent at `start`."
    @spec start_link(DateTime.t()) :: Agent.on_start()
    def start_link(%DateTime{} = start), do: Agent.start_link(fn -> start end)

    @doc "Advances an agent-backed clock by `seconds`."
    @spec advance(pid(), integer()) :: :ok
    def advance(agent, seconds) when is_integer(seconds),
      do: Agent.update(agent, &DateTime.add(&1, seconds, :second))

    @impl Wotex.Directory.Clock
    def now({:fixed, %DateTime{} = instant}), do: {:ok, instant}
    def now({:agent, agent}) when is_pid(agent), do: {:ok, Agent.get(agent, & &1)}
    def now(_), do: {:error, :invalid_clock}
  end
end
