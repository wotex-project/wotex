defmodule Mix.Tasks.Wotex.Bacnet.Software.Run do
  @shortdoc "Runs the owned BACnet software fixture and records evidence"
  @moduledoc """
  Runs the tests against a BACnet device in software.

  From the root of the repository:

      mix pkg wotex-bacnet wotex.bacnet.software.run --workspace /absolute/path

  First build the folder with `mix wotex.bacnet.software.build`. The task starts the device, runs the tests, saves
  the results in the folder and stops the device. It fails if something is missing or cannot be stopped. It never
  uses a real device. In this package you can also use `mix wotex.software.run`.
  """

  use Mix.Task

  @impl Mix.Task
  def run(arguments) do
    unless Mix.Project.config()[:app] == :wotex_bacnet,
      do: Mix.raise("software_fixture_wrong_project")

    runner = Path.expand("test/support/software/fixture.exs")
    unless File.regular?(runner), do: Mix.raise("software_fixture_source_required")
    Code.require_file(runner)
    implementation = Module.safe_concat([Wotex.BACnet, SoftwareFixture])
    implementation.main(:run, arguments)
  end
end
