defmodule Wotex.BLE.Check.Provisioned.Payload do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Host

  alias Wotex.Workspace.NativeArtifact.{
    Archive,
    CanonicalJSON,
    DependencyClosure,
    Identity,
    PayloadManifest,
    Verifier
  }

  @files ~w(components.json notices.json output/bin/dbus-daemon output/bin/wotex-ble-guardian
            output/bin/wotex-ble-host output/lib/libdbus-1.so.3 source-build.json)

  @spec seal!(map(), map()) :: {map(), String.t()}
  def seal!(input, source) do
    %{descriptor: descriptor, identity: identity, target: target} = source
    %{payload: directory, work: work} = input
    {:ok, payload} = PayloadManifest.build(descriptor, target.name, identity.identity, directory)
    @files = Enum.map(payload.entries, &Map.fetch!(&1, "path"))
    {:ok, entries} = PayloadManifest.scan_tree(directory)
    :ok = Verifier.validate_entries(payload, entries, descriptor, target.name, identity.identity)

    {:ok, canonical} = PayloadManifest.encode(payload)
    file = Path.join(directory, Archive.manifest_path())
    File.write!(file, canonical, [:exclusive])
    File.chmod!(file, 0o644)

    archive = Path.join(work, "bluez.tar")

    args = [
      "--format=ustar",
      "--mtime=@0",
      "--numeric-owner",
      "--owner=0",
      "--group=0",
      "--no-recursion",
      "--create",
      "--file",
      archive,
      "--directory",
      directory,
      "--",
      Archive.manifest_path() | @files
    ]

    {"", 0} =
      System.cmd("/usr/bin/tar", args,
        env: Host.environment(),
        stderr_to_stdout: true
      )

    {:ok, verified} = Verifier.verify(archive, descriptor, target.name, identity.identity)
    ^payload = verified.manifest
    root = Host.stage_system!(work, source.lock["system"])
    closure = closure!(input, source, root, payload)
    digest = Host.write!(Path.join(work, "closure.json"), closure)

    record = %{
      "schema" => "wotex.ble-assembly@1",
      "repository_revision" => identity.document["repository_revision"],
      "profile" => descriptor.profile,
      "package" => descriptor.package,
      "target" => target.name,
      "build_identity" => identity.identity,
      "payload_identity" => payload.payload_identity,
      "payload_manifest_sha256" => Identity.sha256(canonical),
      "transport_sha256" => verified.transport_sha256,
      "closure_sha256" => digest,
      "native_manifest_sha256" => input.pin
    }

    false = String.contains?(CanonicalJSON.encode!(record), [input.native, File.cwd!()])
    {record, Host.write!(Path.join(work, "assembly.json"), record)}
  end

  @spec closure!(map(), map(), Path.t(), PayloadManifest.t()) :: map()
  def closure!(input, source, system_root, payload) do
    artifact = %DependencyClosure.Artifact{
      name: Path.join([payload.package, payload.profile, payload.build_identity]),
      external_libraries: source.descriptor.raw["external_libraries"],
      path: input.payload,
      target: payload.target,
      build_identity: payload.build_identity,
      payload_identity: payload.payload_identity
    }

    {:ok, closure} = DependencyClosure.check([artifact], system_root, source.target, source.system)
    system = source.lock["system"]["files"] |> Map.delete("/etc/ld.so.cache")

    expected =
      Map.new(system, fn {path, item} -> {String.trim_leading(path, "/"), item["sha256"]} end)

    {dependencies, products} = Enum.split_with(closure.files, &(&1["source"] == "rootfs"))
    ^expected = Map.new(dependencies, &{&1["path"], &1["sha256"]})
    6 = length(dependencies)
    4 = length(products)
    by_path = Map.new(input.record["binaries"], &{&1["path"], &1})

    for file <- products do
      %{"architecture" => "aarch64", "path" => relative} = file
      binary = Map.fetch!(by_path, relative)
      true = file["sha256"] == binary["sha256"]
      true = file["soname"] == binary["soname"]
      true = Enum.sort(file["needed"]) == Enum.sort(binary["needed_libraries"])
      interpreter = if binary["purpose"] != "runtime_library", do: "/lib/ld-linux-aarch64.so.1"
      ^interpreter = file["interpreter"]
    end

    closure
    |> Map.from_struct()
    |> Map.new(fn {key, value} -> {Atom.to_string(key), value} end)
    |> Map.merge(%{"schema" => "wotex.native-dependency-closure@1", "result" => "passed"})
  end
end
