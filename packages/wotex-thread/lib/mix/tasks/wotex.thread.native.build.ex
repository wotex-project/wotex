defmodule Mix.Tasks.Wotex.Thread.Native.Build do
  @shortdoc "Builds the pinned first-party Thread native host"

  @moduledoc """
  Builds the program that runs a Thread node on Linux.

      mix wotex.thread.native.build --workspace /absolute/path

  | Option | Meaning |
  | --- | --- |
  | `--workspace` | An empty folder, or one with a finished build, which is then only checked. Required |
  | `--sanitizers` | Also find memory errors. Slower, for testing |

  The task downloads the OpenThread source and compiles it. Give the path and SHA-256 of the program to
  `Wotex.Thread.OpenThread`. In this package you can also use `mix wotex.native.build`.
  """

  use Mix.Task
  alias Wotex.Thread.Native.{Build, Workspace}

  @doc "Runs the explicit native build and reports its verified executable."
  @spec run([String.t()], Build.environment()) :: :ok
  @impl Mix.Task
  def run(args, environment \\ Build.environment()) do
    unless Mix.Project.config()[:app] == :wotex_thread,
      do: Mix.raise("Thread native build requires its root project")

    case Workspace.arguments(args) do
      {:ok, workspace, sanitizers} ->
        case Build.run(workspace, sanitizers, environment) do
          {:ok, result} ->
            Mix.shell().info(
              "Native build #{if(result.reused, do: "verified", else: "completed")}: #{workspace}"
            )

            Mix.shell().info("Executable: #{Path.join(workspace, "build/wotex-thread-host")}")
            Mix.shell().info("Manifest: #{Path.join(workspace, "native-manifest.json")}")

          {:error, reason} ->
            Mix.raise("Thread native build failed: #{inspect(reason)}")
        end

      {:error, _} ->
        Mix.raise("usage: mix wotex.thread.native.build --workspace ABSOLUTE_PATH [--sanitizers]")
    end
  end
end
