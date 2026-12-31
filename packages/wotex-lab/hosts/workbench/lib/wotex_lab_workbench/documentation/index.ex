defmodule WotexLabWorkbench.Documentation.Index do
  @moduledoc """
  Holds the built-in documentation for the Workbench supervisor.

  The host publishes the index only after loading a complete site within
  its size budget. A changed file or an unavailable owner yields a cache
  miss. Use `WotexLabWorkbench.Documentation.for_reader/1` to include the
  normal file checks and direct loading on a miss.
  """

  use GenServer

  alias WotexLabWorkbench.Documentation.Reader

  @type loader :: (-> {:ok, binary(), map()} | :ignore)
  @type result :: {:ok, Reader.t(), struct() | nil} | {:redirect, String.t()}

  @doc "Owns one read-only index for the lifetime of the built-in Workbench site."
  @spec start_link({loader(), pos_integer()}) :: GenServer.on_start()
  def start_link(options), do: GenServer.start_link(__MODULE__, options)

  @impl GenServer
  def init({load, budget}) do
    with {:ok, bytes, site} <- load.(),
         reader = Reader.new(site),
         table = populate(site, reader, bytes),
         true <- :ets.info(table, :memory) * :erlang.system_info(:wordsize) <= budget do
      # Publish last. Hibernation releases the decoded site and the temporary build data.
      :ets.rename(table, __MODULE__)
      {:ok, nil, :hibernate}
    else
      _ -> :ignore
    end
  rescue
    # An unusable artifact must not take the host down. An ignored owner drops its table.
    _ -> :ignore
  end

  @doc "Uses only an exact source match and a single generation of the table."
  @spec lookup(binary(), String.t() | nil) :: result() | :miss
  def lookup(bytes, route) do
    with table when table != :undefined <- :ets.whereis(__MODULE__),
         [{:source, ^bytes}] <- :ets.lookup(table, :source) do
      resolve(table, route)
    else
      _ -> :miss
    end
  rescue
    # The supervisor may have stopped this generation between any two lookups.
    ArgumentError -> :miss
  end

  defp populate(site, reader, bytes) do
    table =
      :ets.new(__MODULE__.Building, [
        :named_table,
        :protected,
        :set,
        :compressed,
        read_concurrency: true
      ])

    :ets.insert(table, [{:reader, reader}, {:source, bytes}])

    Enum.each(site.pages, fn {id, page} -> :ets.insert(table, {{:page, id}, page}) end)
    Enum.each(site.routes, fn {route, id} -> :ets.insert(table, {{:route, route}, {:page, id}}) end)

    Enum.each(site.redirects, fn {route, target} ->
      :ets.insert(table, {{:route, route}, {:redirect, target}})
    end)

    table
  end

  defp resolve(table, nil), do: {:ok, reader(table), nil}

  defp resolve(table, route) do
    case :ets.lookup(table, {:route, route}) do
      [{_, {:redirect, _} = redirect}] -> redirect
      [{_, key}] -> {:ok, reader(table), :ets.lookup_element(table, key, 2, nil)}
      [] -> {:ok, reader(table), nil}
    end
  end

  defp reader(table), do: :ets.lookup_element(table, :reader, 2)
end
