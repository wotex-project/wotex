defmodule Mix.Tasks.Wotex.Ble.Software.Build do
  @shortdoc "Builds the BlueZ virtual-controller software fixture"

  @moduledoc """
  Builds a virtual Bluetooth device for the tests.

      mix wotex.ble.software.build --workspace /absolute/path

  It needs Docker, a C compiler and the source of this repository. The folder must be empty or have a finished build. Then
  run `mix wotex.ble.software.run`. In this package you can also use `mix wotex.software.build`.
  """

  use Mix.Task

  alias Wotex.BLE.Software.Build

  @doc "Runs the explicit software build task and reports its evidence path."
  @spec run([String.t()]) :: :ok
  @impl Mix.Task
  def run(args), do: run(args, File.cwd!(), Wotex.BLE.Software.Operations)

  @doc false
  @spec run([String.t()], String.t(), module()) :: :ok
  def run(args, root, operations) do
    case Build.arguments(args) do
      {:ok, workspace} -> report(workspace, Build.run(workspace, root, operations))
      {:error, _} -> Mix.raise("usage: mix wotex.ble.software.build --workspace ABSOLUTE_PATH")
    end
  end

  defp report(workspace, {:ok, result}) do
    status = if result.reused, do: "verified", else: "completed"
    Mix.shell().info("Software build #{status}: #{workspace}")
    Mix.shell().info("Manifest: #{Path.join(workspace, "software-manifest.json")}")
  end

  defp report(_, {:error, reason}), do: Mix.raise("BLE software build failed: #{inspect(reason)}")
end
