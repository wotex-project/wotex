defmodule Mix.Tasks.Wotex.Matter.Software.Run do
  @shortdoc "Runs the owned Matter software-peer acceptance lane"
  @moduledoc """
  Runs the Matter tests with a real controller and a test device.

      mix wotex.matter.software.run --workspace /absolute/path

  First build the folder with the software build task. This task starts the controller and device, runs the tests, stops
  everything and saves the results. It fails if something is missing or cannot be stopped. In this package you can also use
  `mix wotex.software.run`.
  """

  use Mix.Task

  @impl Mix.Task
  def run(arguments) do
    unless Mix.Project.config()[:app] == :wotex_matter,
      do: Mix.raise("software_fixture_wrong_project")

    runner = Path.expand("test/support/software/fixture.exs")
    unless File.regular?(runner), do: Mix.raise("software_fixture_source_required")
    Code.require_file(runner)
    fixture = Module.safe_concat([Wotex, Matter, SoftwareFixture])
    fixture.main(:run, arguments)
  end
end
