defmodule Mix.Tasks.Wotex.Thread.Software.Build do
  @shortdoc "Builds the manifest-bound Thread software fixtures"

  @moduledoc """
  Builds everything for testing with a simulated Thread network.

      mix wotex.thread.software.build --workspace /absolute/path

  It needs Linux and the source of this repository, because the test programs are not in the Hex package.
  The folder must be empty or have a finished build. Then run `mix wotex.thread.software.run`. In this package
  you can also use `mix wotex.software.build`.
  """

  use Mix.Task
  alias Wotex.Thread.Software.Build

  @doc "Runs the explicit software fixture build and reports its manifest."
  @spec run([String.t()], Build.environment()) :: :ok
  @impl Mix.Task
  def run(args, environment \\ Build.environment()) do
    unless Mix.Project.config()[:app] == :wotex_thread,
      do: Mix.raise("Thread software build requires its root project")

    case Build.arguments(args) do
      {:ok, workspace} ->
        case Build.run(workspace, environment) do
          {:ok, result} ->
            Mix.shell().info(
              "Software build #{if(result.reused, do: "verified", else: "completed")}: #{workspace}"
            )

            Mix.shell().info("Manifest: #{Path.join(workspace, "software-manifest.json")}")

          {:error, reason} ->
            Mix.raise("Thread software build failed: #{inspect(reason)}")
        end

      {:error, _} ->
        Mix.raise("usage: mix wotex.thread.software.build --workspace ABSOLUTE_PATH")
    end
  end
end
