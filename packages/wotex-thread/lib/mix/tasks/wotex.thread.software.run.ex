defmodule Mix.Tasks.Wotex.Thread.Software.Run do
  @shortdoc "Runs the Thread software acceptance lanes"

  @moduledoc """
  Runs the tests with a simulated Thread network.

      mix wotex.thread.software.run --workspace /absolute/path

  First build the folder with `mix wotex.thread.software.build`. It needs Linux. The result is in
  `software-run/result.json` in that folder, also if a test fails. In this package you can also use
  `mix wotex.software.run`.
  """

  use Mix.Task
  alias Wotex.Thread.Software.Run

  @doc "Runs the explicit software lanes and reports the result path."
  @spec run([String.t()], Run.environment()) :: :ok
  @impl Mix.Task
  def run(args, environment \\ Run.environment()) do
    unless Mix.Project.config()[:app] == :wotex_thread,
      do: Mix.raise("Thread software run requires its root project")

    case Run.arguments(args) do
      {:ok, workspace} ->
        case Run.run(workspace, environment) do
          {:ok, %{path: path}} ->
            Mix.shell().info("Software run passed: #{path}")

          {:error, reason} ->
            Mix.raise("Thread software run failed: #{inspect(reason)}")
        end

      {:error, _} ->
        Mix.raise("usage: mix wotex.thread.software.run --workspace ABSOLUTE_PATH")
    end
  end
end
