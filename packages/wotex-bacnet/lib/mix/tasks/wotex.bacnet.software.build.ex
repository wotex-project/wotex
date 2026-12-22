defmodule Mix.Tasks.Wotex.Bacnet.Software.Build do
  @shortdoc "Builds the explicitly owned BACnet software peer"
  @moduledoc """
  Builds a BACnet device in software for the tests.

  From the root of the repository:

      mix pkg wotex-bacnet wotex.bacnet.software.build --workspace /absolute/path

  It needs Docker and the source of this repository; it is not for applications that use this package. The task
  downloads and compiles the device, and checks everything against fixed versions. A finished folder is only
  checked. Then run `mix wotex.bacnet.software.run`. In this package you can also use `mix wotex.software.build`.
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
    implementation.main(:build, arguments)
  end
end
