defmodule Mix.Tasks.Wotex.Modbus.Software.Build do
  @shortdoc "Builds the explicitly owned Modbus software peer"
  @moduledoc """
  Builds the Modbus test device.

      mix wotex.modbus.software.build --workspace /absolute/path

  It needs Docker, a C compiler and the source of this repository, and downloads the source of the device. Then run
  `mix wotex.modbus.software.run`. In this package you can also use `mix wotex.software.build`.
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
    implementation.main(:build, arguments)
  end
end
