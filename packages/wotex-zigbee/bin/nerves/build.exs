defmodule Wotex.Zigbee.Check.Nerves.Build do
  @moduledoc false

  alias Wotex.Zigbee.Check.ArchiveMembers, as: Members
  alias Wotex.Zigbee.Check.Nerves.Target
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @project [
    {"bin/nerves/consumer.exs", "mix.exs"},
    {"bin/nerves/config.exs", "config/config.exs"},
    {"bin/nerves/mix.lock", "mix.lock"}
  ]
  @tests ~w(test/support/pty_uart.ex test/support/reporting.exs test/support/znp_pty.py
            test/support/continuity_files.ex test/support/disk_continuity_store.ex
            test/wotex/zigbee/serial_pty_test.exs test/wotex/zigbee/disk_continuity_test.exs)
  @inputs [
            {"test/support/archive_helper.exs", "test/test_helper.exs"},
            {"bin/nerves/run.sh", "run.sh"},
            {"bin/nerves/suite.exs", "suite.exs"}
          ] ++ Enum.map(@tests, &{&1, &1})
  @driver "circuits_uart/priv/circuits_uart"
  @scrub ~w(WOTEX_PATH_DEPS MIX_PATH ERL_LIBS MIX_BUILD_PATH MIX_BUILD_ROOT MIX_DEPS_PATH
            MIX_EXS MIX_LOCKFILE NERVES_SYSTEM NERVES_TOOLCHAIN NERVES_APP NERVES_ENV_BOOTSTRAP)

  @spec prepare!(String.t(), map(), Path.t(), map()) :: map()
  def prepare!(name, target, root, files) do
    package = Path.join(root, "wotex_zigbee")
    consumer = Path.join(root, "consumer")
    bundle = Path.join(root, "bundle")
    Members.write!(package, files)
    stage!(@project, consumer)
    compile!(name, consumer)

    system = Path.join(File.read!(Path.join(consumer, "system.path")), "staging")
    lib = Path.join([consumer, "_build", name <> "_prod", "lib"])
    stage!(@inputs, bundle)

    installed =
      for app <- ~w(wotex_zigbee circuits_uart),
          entry <- File.ls!(Path.join([lib, app, "ebin"])) do
        true = Path.extname(entry) in [".beam", ".app"]
        Path.join([app, "ebin", entry])
      end

    libraries = for file <- [@driver | installed], do: {Path.join(lib, file), "lib/" <> file}
    stage!(libraries, bundle)
    File.chmod!(Path.join([bundle, "lib", @driver]), 0o755)
    # The unprivileged guest mounts only this tree. Its parent stays private.
    for dir <- [bundle | Path.wildcard(Path.join(bundle, "**"))], File.dir?(dir) do
      File.chmod!(dir, 0o755)
    end

    %{
      consumer: consumer,
      package: package,
      bundle: bundle,
      target: target,
      system: system,
      libraries: libraries
    }
  end

  defp compile!(name, consumer) do
    env = Enum.map(@scrub, &{&1, nil}) ++ [{"MIX_TARGET", name}, {"MIX_ENV", "prod"}]

    for args <- [~w(deps.get --check-locked), ~w(target.build)] do
      {_, 0} = System.cmd("mix", args, cd: consumer, env: env, into: IO.stream())
    end
  end

  defp stage!(pairs, root) do
    for {source, destination} <- pairs do
      file = Path.join(root, destination)
      File.mkdir_p!(Path.dirname(file))
      File.write!(file, read!(source), [:exclusive])
      File.chmod!(file, 0o644)
    end
  end

  @spec measure!(map(), map()) :: map()
  def measure!(build, files) do
    for {name, bytes} <- files do
      ^bytes = read!(Path.join(build.package, name))
    end

    expected = Enum.map(@inputs ++ build.libraries, &elem(&1, 1))
    inventory!(build.bundle, expected)

    target = build.target
    check_system!(build.system, "usr/lib/erlang/erts-17.0.6/bin/beam.smp", target.beam)
    check_system!(build.system, "lib/" <> target.loader, target.loader_pin)
    check_system!(build.system, "lib/libc.so.6", target.libc)
    driver = read!(Path.join([build.bundle, "lib", @driver]))
    true = Target.driver?(target, driver)

    %{
      "driver_sha256" => C.digest(driver),
      "build_sha256" => compare!(@project, build.consumer),
      "suites_sha256" => compare!(@inputs, build.bundle),
      "installed_sha256" => compare!(build.libraries, build.bundle)
    }
  end

  @spec inventory!(Path.t(), [String.t()]) :: :ok
  def inventory!(root, names) do
    expected = MapSet.new(names)
    actual = entries(root, "")
    unless MapSet.new(actual) == expected, do: raise(ArgumentError, "guest inputs changed")
    :ok
  end

  defp entries(root, dir) do
    Enum.flat_map(File.ls!(Path.join(root, dir)), fn name ->
      relative = Path.join(dir, name)

      case File.lstat!(Path.join(root, relative)).type do
        :directory when byte_size(relative) < 128 -> entries(root, relative)
        :regular -> [relative]
        _ -> raise ArgumentError, "unexpected guest input"
      end
    end)
  end

  defp check_system!(root, name, pin) do
    ^pin = C.digest(read!(Path.join(root, name)))
  end

  defp compare!(pairs, root) do
    pairs
    |> Enum.map(fn {source, destination} ->
      bytes = read!(source)
      ^bytes = read!(Path.join(root, destination))
      [destination, 0, C.digest(bytes), 0]
    end)
    |> Enum.sort()
    |> C.digest()
  end

  defp read!(file), do: C.read!(Path.expand(file), 64 * 1024 * 1024)
end
