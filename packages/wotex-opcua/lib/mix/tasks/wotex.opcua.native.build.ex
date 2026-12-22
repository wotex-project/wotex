defmodule Mix.Tasks.Wotex.Opcua.Native.Build do
  @shortdoc "Builds the program for OPC UA"

  @moduledoc """
  Builds the program that this package uses to connect to OPC UA servers.

      mix wotex.opcua.native.build --workspace /absolute/path

  The folder must be empty or have a finished build. The task downloads the source of open62541 and OpenSSL, checks it, and
  builds it. A finished build is used again only if nothing changed. In this package you can also use
  `mix wotex.native.build`.
  """

  use Mix.Task

  alias Wotex.OPCUA.Native.Build

  @doc "Builds the program and shows where it is."
  @spec run([String.t()]) :: :ok
  @impl Mix.Task
  def run(args) do
    case Build.arguments(args) do
      {:ok, workspace} ->
        case Build.run(workspace) do
          {:ok, result} ->
            Mix.shell().info(
              "Native build #{if result.reused, do: "verified", else: "completed"}: #{workspace}"
            )

            Mix.shell().info("Executable: #{Path.join(workspace, "output/bin/wotex_opcua_native")}")
            Mix.shell().info("Receipt: #{Path.join(workspace, "wotex-native-build.json")}")

          {:error, reason} ->
            Mix.raise("OPC UA native build failed: #{inspect(reason)}")
        end

      {:error, _} ->
        Mix.raise("usage: mix wotex.opcua.native.build --workspace ABSOLUTE_PATH")
    end
  end
end
