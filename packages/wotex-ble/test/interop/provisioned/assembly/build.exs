defmodule Wotex.BLE.Check.Provisioned.Build do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Host
  alias Wotex.Workspace.NativeArtifact.Identity

  @root Path.expand("../../../..", __DIR__)
  @host "output/bin/wotex-ble-host"
  @guardian "output/bin/wotex-ble-guardian"
  @daemon "output/bin/dbus-daemon"
  @library "output/lib/libdbus-1.so.3"
  @outputs %{
    @host => {"sdk_host", 0o755},
    @guardian => {"runtime_guardian", 0o755},
    @daemon => {"private_bus_fixture", 0o755},
    @library => {"runtime_library", 0o644}
  }
  @runpath "$ORIGIN/../lib"
  @ready %{
    "backend" => "bluez-native",
    "event" => "ready",
    "revision" => "2123ab772fbe97d1369fc9e179ea87c3469cf98f",
    "version" => 1
  }

  @spec verify!(Path.t(), String.t(), map()) :: map()
  def verify!(native, pin, lock) do
    :ok = Host.check_directory!(native)
    manifest = Path.join(native, "native-manifest.json")
    ^pin = Host.digest!(manifest)
    # The package owns B01. Require read-only reuse of an already built
    # workspace, including the complete source and toolchain identity.
    {response, 0} =
      System.cmd("/usr/local/bin/mix", ["wotex.ble.native.build", "--workspace", native],
        cd: @root,
        env: Host.environment(),
        stderr_to_stdout: true
      )

    true = ("Native build verified: " <> native) in String.split(response, "\n")
    ^pin = Host.digest!(manifest)
    record = Host.json!(manifest)
    true = record["toolchain"]["executables"] == lock["tools"]
    audit!(native, record)
    outputs!(native, record)
    ^pin = Host.digest!(manifest)
    record
  end

  @spec stage!(map(), map()) :: :ok
  def stage!(input, source) do
    %{native: native, payload: payload, record: record, pin: pin} = input
    %{identity: identity, descriptor: descriptor, lock: lock} = source
    File.mkdir!(payload)

    for {relative, {_, mode}} <- @outputs do
      path = Path.join(payload, relative)
      File.mkdir_p!(Path.dirname(path))
      File.cp!(Path.join(native, relative), path)
      File.chmod!(path, mode)
      true = Host.digest!(path) == Map.fetch!(record["artifacts"], relative)
    end

    upstream = Map.new(descriptor.raw["sources"]["upstream"], &{&1["name"], &1})
    true = upstream["libdbus"]["sha256"] == record["audit"]["libdbus"]["archive_sha256"]
    true = upstream["nlohmann-json"]["sha256"] == record["source_files"]["vendor/json.hpp"]

    notices = Host.notices!(native, lock)
    digest = Host.write!(Path.join(payload, "notices.json"), notices)

    components = %{
      "schema" => "wotex.ble-components@1",
      "package" => descriptor.package,
      "revision" => identity.document["repository_revision"],
      "sources" => upstream,
      "licenses" => %{
        "wotex-ble" => "Apache-2.0",
        "libdbus" => "AFL-2.1 OR GPL-2.0-or-later",
        "nlohmann-json" => "MIT"
      },
      "notices_sha256" => digest,
      "system" => lock["system"]["packages"]
    }

    Host.write!(Path.join(payload, "components.json"), components)

    projection = %{
      "schema" => "wotex.ble-source-build@1",
      "build_identity" => identity.identity,
      "manifest_sha256" => pin,
      "source_revision" => record["source_revision"],
      "features" => record["build_features"],
      "arguments" => arguments!(record["arguments"], native),
      "toolchain" => record["toolchain"],
      "binaries" => record["binaries"],
      "probe" => record["audit"]["ready_probe"],
      "inputs" => lock
    }

    Host.write!(Path.join(payload, "source-build.json"), projection)
    outputs!(native, record)
    ^pin = Host.digest!(Path.join(native, "native-manifest.json"))
    :ok
  end

  defp arguments!(steps, native) do
    package = Path.join(@root, "_build/dev/lib/wotex_ble/priv/bluez/native")

    Map.new(steps, fn {step, args} ->
      normalized =
        Enum.map(args, fn arg ->
          value =
            arg
            |> String.replace(package, "priv/bluez/native")
            |> String.replace(native <> "/", "workspace/")

          false = String.contains?(value, [native, File.cwd!()])
          value
        end)

      {step, normalized}
    end)
  end

  defp audit!(native, record) do
    %{
      "target_triple" => "aarch64-linux-gnu",
      "advisory_scan" => "not_performed",
      "python_runtime_dependency" => false,
      "ready_probe" => %{"exit_status" => 1, "frame" => @ready, "output_sha256" => hash},
      "logs" => logs
    } = record["audit"]

    ^hash = Host.digest!(Path.join(native, "logs/ready_probe.log"))
    @ready = Host.json!(Path.join(native, "logs/ready_probe.log"))

    expected =
      Map.keys(record["arguments"]) ++
        ~w(bootstrap audit_daemon audit_guardian audit_host audit_library ready_probe)

    true = Enum.sort(expected) == Enum.sort(Map.keys(logs))

    for {name, log} <- logs do
      relative = "logs/" <> name <> ".log"
      path = Path.join(native, relative)
      true = log["exit_status"] == if(name == "ready_probe", do: 1, else: 0)
      true = is_integer(log["elapsed_ms"]) and log["elapsed_ms"] >= 0
      true = File.stat!(path).size == log["bytes"]
      sha = Identity.sha256(File.read!(path))
      ^sha = log["sha256"]
      ^sha = record["artifacts"][relative]
    end
  end

  defp outputs!(native, record) do
    binaries = record["binaries"]
    true = Enum.sort(Map.keys(@outputs)) == Enum.sort(Enum.map(binaries, & &1["path"]))
    ["bin", "lib"] = Enum.sort(File.ls!(Path.join(native, "output")))

    ["dbus-daemon", "wotex-ble-guardian", "wotex-ble-host"] =
      Enum.sort(File.ls!(Path.join(native, "output/bin")))

    ["libdbus-1.so.3"] = File.ls!(Path.join(native, "output/lib"))

    for entry <- binaries do
      %{"path" => relative, "elf_machine" => "AArch64"} = entry
      {purpose, mode} = Map.fetch!(@outputs, relative)
      path = Path.join(native, relative)
      :ok = Host.check_directory!(Path.dirname(path))
      %{type: :regular, links: 1, mode: actual} = File.lstat!(path)
      ^mode = Bitwise.band(actual, 0o7777)
      ^purpose = entry["purpose"]
      true = entry["runpath"] == if(relative == @guardian, do: nil, else: @runpath)
      true = entry["soname"] == if(relative == @library, do: "libdbus-1.so.3", else: nil)
      hash = Host.digest!(path)
      ^hash = entry["sha256"]
      ^hash = record["artifacts"][relative]
    end
  end
end
