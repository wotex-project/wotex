# The package declares no application callback, and starting its
# application starts no process of its own. Runs in the full gate:
# `mix run --no-start bin/check_application_free.exs`.

defmodule Wotex.Streams.Check.ApplicationFree do
  @moduledoc false

  @spec main() :: :ok
  def main do
    case Application.load(:wotex_streams) do
      :ok -> :ok
      {:error, {:already_loaded, :wotex_streams}} -> :ok
    end

    unless Application.spec(:wotex_streams, :mod) in [nil, []] do
      IO.puts(:stderr, "wotex_streams declares an application callback")
      System.halt(1)
    end

    {:ok, _started} = Application.ensure_all_started(:wotex_streams)
    IO.puts("application-free check passed")
    :ok
  end
end

Wotex.Streams.Check.ApplicationFree.main()
