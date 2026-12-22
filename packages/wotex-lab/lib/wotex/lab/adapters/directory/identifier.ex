# Compiled only when the optional package behind this seam is present;
# the base package stays usable without it.
if Code.ensure_loaded?(Wotex.Directory.Repository) do
  defmodule Wotex.Lab.Adapters.Directory.Identifier do
    @moduledoc """
    Creates IDs that are the same in every run: `urn:wotex:lab:thing:0`, then `1`, and so on.

    Start the counter with `start_link/1`, where you can also choose another prefix. After a restart it begins again, and two
    counters give the same IDs. So use it for tests only; in production, use UUIDs.
    """

    @behaviour Wotex.Directory.Identifier

    @doc "Starts a counter; `prefix` defaults to `urn:wotex:lab:thing:`."
    @spec start_link(String.t()) :: Agent.on_start()
    def start_link(prefix \\ "urn:wotex:lab:thing:") when is_binary(prefix),
      do: Agent.start_link(fn -> {prefix, 0} end)

    @impl Wotex.Directory.Identifier
    def generate(agent) when is_pid(agent) do
      {:ok,
       Agent.get_and_update(agent, fn {prefix, n} ->
         {prefix <> Integer.to_string(n + 1), {prefix, n + 1}}
       end)}
    end

    def generate(_), do: {:error, :invalid_identifier_state}
  end
end
