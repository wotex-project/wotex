defmodule Mix.Tasks.Wotex.Lab.Scenarios do
  @shortdoc "Lists the scenarios of the Lab as JSON"

  @moduledoc """
  Prints the scenarios of the Lab as JSON.

      mix wotex.lab.scenarios
      mix wotex.lab.scenarios smart-room

  The first prints all of them as `{"scenarios": [...]}` and the second only one. MCP clients and the Workbench get the
  same data. An unknown name is an error. The task starts no Lab.
  """

  use Mix.Task

  alias Wotex.Lab.Scenario

  @requirements ["compile"]

  @impl Mix.Task
  def run([]),
    do: print(%{"scenarios" => Enum.map(Scenario.admitted(), &Scenario.to_map/1)})

  def run([id]) do
    case Scenario.fetch_admitted(id) do
      {:ok, scenario} -> print(Scenario.to_map(scenario))
      {:error, error} -> Mix.raise("#{error.code}: #{error.message}")
    end
  end

  def run(_), do: Mix.raise("usage: mix wotex.lab.scenarios [SCENARIO_ID]")

  defp print(map) do
    {:ok, json} = Wotex.JSON.encode(map)
    Mix.shell().info(json)
  end
end
