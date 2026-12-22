defmodule Mix.Tasks.Wotex.Modbus.Software.Run do
  @shortdoc "Runs the owned Modbus software fixture and records evidence"
  @moduledoc """
  Runs the tests with the Modbus test device.

      mix wotex.modbus.software.run --workspace /absolute/path

  First build it with `mix wotex.modbus.software.build`. The task starts the device, runs the tests, stops everything and
  saves the results in the folder. It fails if something is missing or cannot be stopped. In this package you can also use
  `mix wotex.software.run`.
  """

  use Mix.Task

  @impl Mix.Task
  def run(arguments) do
    unless Mix.Project.config()[:app] == :wotex_modbus,
      do: Mix.raise("software_fixture_wrong_project")

    runner = Path.expand("test/support/software/fixture.exs")
    unless File.regular?(runner), do: Mix.raise("software_fixture_source_required")
    Code.require_file(runner)
    implementation = Module.safe_concat([Wotex.Modbus, SoftwareFixture])
    implementation.main(:run, arguments)
  end
end
