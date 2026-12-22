defmodule WotexLabWorkbench.ScriptedServer do
  @moduledoc false

  use GenServer

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts),
    do: GenServer.start_link(__MODULE__, opts[:reply], name: Keyword.fetch!(opts, :name))

  @impl GenServer
  def init(reply), do: {:ok, reply}

  @impl GenServer
  def handle_call(message, _, reply), do: {:reply, reply.(message), reply}
end
