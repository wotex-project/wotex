Code.require_file("archive_members.exs", __DIR__)
Code.require_file("qualification/contract.exs", __DIR__)
Code.require_file("qualification/installation.exs", __DIR__)

defmodule Wotex.Zigbee.Check.Archive do
  @moduledoc """
  Compares an exact Hex archive with the Zigbee package checkout.

  Pass `--uart-consumer` to compile the archive in a standalone project
  with the two locked Hex dependencies and run the private PTY suite.
  Pass `--continuity-consumer` instead to exercise a synthetic offline
  store against the same package without opening a serial port.
  An optional `--archive ABSOLUTE_PATH --sha256 DIGEST` selects a supplied
  archive. A rejected selection never falls back to a build.
  """

  alias Wotex.Zigbee.Check.ArchiveMembers, as: Members
  alias Wotex.Zigbee.Check.Qualification.Installation

  @uart %{
    name: "UART",
    count: 19,
    test: "test/wotex/zigbee/serial_pty_test.exs",
    support: ~w(test/support/reporting.exs test/support/znp_pty.py)
  }
  @continuity %{
    name: "continuity",
    count: 13,
    test: "test/wotex/zigbee/disk_continuity_test.exs",
    support: ~w(test/support/continuity_files.ex test/support/disk_continuity_store.ex)
  }
  @scrub ~w(WOTEX_PATH_DEPS MIX_PATH ERL_LIBS MIX_BUILD_PATH MIX_BUILD_ROOT MIX_DEPS_PATH MIX_EXS MIX_TARGET)

  @spec main() :: :ok
  def main do
    suffix = Base.url_encode64(:crypto.strong_rand_bytes(16), padding: false)
    temporary = Path.join(System.tmp_dir!(), "wotex_zigbee-archive-" <> suffix)
    File.mkdir!(temporary)

    try do
      {suite, args} = selection(System.argv())
      bytes = archive!(args, temporary)
      package = Path.join(temporary, "wotex_zigbee")
      files = Members.verify!(bytes)
      Mix.shell().info("Zigbee verified #{map_size(files)} files")
      Mix.shell().info("archive sha256: #{Members.digest(bytes)}")

      if suite do
        Members.write!(package, files)
        consumer!(temporary, suite)
        unchanged!(package, files)
      end

      Mix.shell().info("archive check passed")
    after
      File.rm_rf!(temporary)
    end
  end

  defp selection(["--qualification-install", workspace]) do
    [test | support] = Installation.inputs()
    {%{test: test, support: support, workspace: workspace}, []}
  end

  defp selection(["--uart-consumer" | args]), do: {@uart, args}
  defp selection(["--continuity-consumer" | args]), do: {@continuity, args}
  defp selection(args), do: {nil, args}

  defp archive!([], directory) do
    path = Path.join(directory, "wotex_zigbee.tar")
    mix!(["hex.build", "--output", path], File.cwd!(), "prod")
    File.read!(path)
  end

  defp archive!(["--archive", path, "--sha256", pin], _), do: Members.pinned!(path, pin)

  defp archive!(_, _),
    do:
      raise(
        "expected [--uart-consumer | --continuity-consumer] [--archive ABSOLUTE_PATH --sha256 DIGEST]"
      )

  defp consumer!(root, suite) do
    consumer = Path.join(root, "consumer")
    File.mkdir_p!(Path.join(consumer, "deps"))

    File.write!(Path.join(consumer, "mix.exs"), """
    defmodule InstalledZigbee.MixProject do
      use Mix.Project

      def project do
        [app: :installed_zigbee, version: "0.0.0", elixir: "~> 1.18",
         deps: [{:wotex_zigbee, path: "../wotex_zigbee"}]]
      end

      def application, do: [extra_applications: [:crypto]]
    end
    """)

    inputs =
      for file <-
            Enum.uniq([
              "mix.lock",
              "test/test_helper.exs",
              "test/support/pty_uart.ex",
              suite.test | suite.support
            ]),
          into: %{} do
        source =
          if file == "test/test_helper.exs", do: "test/support/archive_helper.exs", else: file

        target = Path.join(consumer, file)
        bytes = File.read!(source)
        File.mkdir_p!(Path.dirname(target))
        File.write!(target, bytes, [:exclusive])
        Mix.shell().info("#{source} sha256=#{Members.digest(bytes)}")
        {file, bytes}
      end

    dependencies = stage_dependencies!(consumer)
    mix!(["compile", "--warnings-as-errors"], consumer, "test")
    execute!(consumer, suite)
    unchanged!(consumer, inputs)
    for {target, files} <- dependencies, do: unchanged!(target, files)
  end

  defp execute!(consumer, %{workspace: workspace}) do
    bytes = File.read!(Path.join(Path.dirname(consumer), "wotex_zigbee.tar"))
    Installation.prepare!(workspace, consumer, bytes)
  end

  defp execute!(consumer, suite) do
    mix!(
      [
        "test",
        suite.test,
        "--no-start",
        "--no-compile",
        "--warnings-as-errors"
      ],
      consumer,
      "test"
    )

    report = File.read!(Path.join(consumer, "suite.json"))
    expected = suite.count
    %{"tests" => ^expected} = :json.decode(report)
    Mix.shell().info("verified #{suite.name} consumer " <> report)
  end

  # Extract only the two archives whose full hashes occur in the project
  # lock. Retain Hex's checkout receipts for Mix dependency checks. No
  # registry, prebuilt driver, sibling source or existing build is copied.
  defp stage_dependencies!(consumer) do
    lock = Mix.Dep.Lock.read()
    paths = Mix.Project.deps_paths()
    cache = System.get_env("HEX_CACHE_HOME") || System.get_env("HEX_HOME") || Path.expand("~/.hex")

    for app <- [:elixir_make, :circuits_uart] do
      {:hex, ^app, version, inner, _, _, "hexpm", pin} = Map.fetch!(lock, app)
      path = Path.join([cache, "packages", "hexpm", "#{app}-#{version}.tar"])
      bytes = Members.pinned!(path, pin)
      {:ok, result} = :mix_hex_tarball.unpack(bytes, :memory)
      ^inner = Base.encode16(result.inner_checksum, case: :lower)
      ^version = result.metadata["version"]
      name = Atom.to_string(app)
      ^name = result.metadata["name"]
      target = Path.join([consumer, "deps", Atom.to_string(app)])
      files = Map.new(result.contents, fn {name, data} -> {List.to_string(name), data} end)
      receipt = File.read!(Path.join(Map.fetch!(paths, app), ".hex"))
      files = Map.put(files, ".hex", receipt)
      Members.write!(target, files)
      Mix.shell().info("#{app} #{version} sha256=#{pin}")
      {target, files}
    end
  end

  defp unchanged!(root, files) do
    for {name, data} <- files do
      unless File.read(Path.join(root, name)) == {:ok, data} do
        raise "changed archive consumer input #{name}"
      end
    end
  end

  defp mix!(args, directory, mode) do
    env = [{"MIX_ENV", mode}, {"HEX_OFFLINE", "1"} | Enum.map(@scrub, &{&1, nil})]

    {_, status} =
      System.cmd("mix", args, cd: directory, env: env, stderr_to_stdout: true, into: IO.stream())

    unless status == 0, do: raise("mix #{Enum.join(args, " ")} failed")
  end
end

Wotex.Zigbee.Check.Archive.main()
