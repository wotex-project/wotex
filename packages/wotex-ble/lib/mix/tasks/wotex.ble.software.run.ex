defmodule Mix.Tasks.Wotex.Ble.Software.Run do
  @shortdoc "Runs the BlueZ virtual-controller software lanes"

  @moduledoc """
  Runs the tests with a virtual Bluetooth device.

      mix wotex.ble.software.run --workspace /absolute/path

  First build the folder with `mix wotex.ble.software.build`. The tests run with both supported versions of Elixir and
  Erlang, and the results are in `runs/` in that folder. In this package you can also use `mix wotex.software.run`.
  """

  use Mix.Task

  alias Wotex.BLE.Software.Run

  @doc "Runs the explicit software run task and reports its evidence path."
  @spec run([String.t()]) :: :ok
  @impl Mix.Task
  def run(args), do: run(args, File.cwd!(), Wotex.BLE.Software.Operations)

  @doc false
  @spec run([String.t()], String.t(), module()) :: :ok
  def run(args, root, operations) do
    case Run.arguments(args) do
      {:ok, workspace} -> report(workspace, Run.run(workspace, root, operations))
      {:error, _} -> Mix.raise("usage: mix wotex.ble.software.run --workspace ABSOLUTE_PATH")
    end
  end

  defp report(_, {:ok, result}) do
    Mix.shell().info("Software run passed: #{Path.join(result["directory"], "result.json")}")
  end

  defp report(_, {:error, reason}), do: Mix.raise("BLE software run failed: #{inspect(reason)}")
end
