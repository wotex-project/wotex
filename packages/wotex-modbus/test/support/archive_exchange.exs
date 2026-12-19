# This fixture runs only in the isolated Hex consumer after its ordinary
# archive and lifecycle checks. It records protocol bytes from synthetic
# registrations. No native program is started here.
Code.require_file("register_transcript.ex", __DIR__)

ExUnit.start(autorun: false, seed: 0)

defmodule Wotex.Modbus.ArchiveExchangeTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Modbus.RegisterTranscript

  test "the installed public Host produces two complete, retired exchanges" do
    before = installed_modules()
    streams = RegisterTranscript.capture()
    assert Enum.map(streams, &length/1) == [7, 5]
    assert installed_modules() == before

    receipt = %{
      "modules" => before,
      "streams" => Enum.map(streams, fn frames -> Enum.map(frames, &Tuple.to_list/1) end)
    }

    File.write!("installed-exchanges.json", JSON.encode!(receipt), [:binary, :exclusive])
  end

  defp installed_modules do
    root = System.fetch_env!("WOTEX_ARCHIVE_CONSUMER_ROOT")
    running = Enum.map(Application.started_applications(), &elem(&1, 0))

    for app <- [:wotex, :wotex_runtime, :wotex_modbus], into: %{} do
      refute app in running
      name = Atom.to_string(app)
      source = Path.join([root, "deps", name, "lib"]) <> "/"
      ebin = Path.join([root, "_build", "lib", name, "ebin"])
      [_ | _] = modules = Application.spec(app, :modules)

      identities =
        Map.new(modules, fn module ->
          assert {:module, ^module} = Code.ensure_loaded(module)
          path = List.to_string(:code.which(module))
          assert Path.dirname(path) == ebin
          assert String.starts_with?(to_string(module.module_info(:compile)[:source]), source)
          {Atom.to_string(module), digest(File.read!(path))}
        end)

      {name, identities}
    end
  end

  defp digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end

%{total: 1, failures: 0, skipped: 0, excluded: 0} = ExUnit.run()
