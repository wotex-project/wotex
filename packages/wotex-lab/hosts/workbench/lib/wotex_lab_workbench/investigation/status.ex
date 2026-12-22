defmodule WotexLabWorkbench.Investigation.Status do
  @moduledoc """
  Keeps the last status of the AI provider, for the page.

  There is one status for the whole Workbench and no history. `put/1` does not check or hide anything,
  so pass only what everybody may see.
  """

  use GenServer

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts), do: GenServer.start_link(__MODULE__, opts, name: __MODULE__)

  @doc "Reads the most recently published transition."
  @spec get() :: map()
  def get, do: GenServer.call(__MODULE__, :get)

  @doc "Stores one transition."
  @spec put(map()) :: :ok
  def put(status), do: GenServer.call(__MODULE__, {:put, status})

  @doc "Restores the idle state."
  @spec reset() :: :ok
  def reset, do: put(idle())

  @impl GenServer
  def init(_), do: {:ok, idle()}

  @impl GenServer
  def handle_call(:get, _, state), do: {:reply, state, state}
  def handle_call({:put, status}, _, _), do: {:reply, :ok, status}

  defp idle,
    do: %{state: :idle, provider: nil, model: nil, reason: nil, completed_at: nil}
end
