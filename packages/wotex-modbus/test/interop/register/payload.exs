defmodule Wotex.Modbus.Check.RegisterPayload do
  @moduledoc false

  alias Wotex.Modbus.Check.RegisterInputs

  alias Wotex.Workspace.NativeArtifact.{
    Archive,
    CanonicalJSON,
    DependencyClosure,
    Identity,
    PayloadManifest,
    Verifier
  }

  @programs ~w(register-cpp register-custodian register-rust)
  @inputs ~w(components.json notices.json reference-build.json register-cpp register-custodian register-rust)

  @spec seal!(map(), map()) :: binary()
  def seal!(input, %{descriptor: descriptor, identity: identity, target: target} = source) do
    @inputs = Enum.sort(File.ls!(input.payload))

    {:ok, payload} =
      PayloadManifest.build(descriptor, target.name, identity.identity, input.payload)

    {:ok, entries} = PayloadManifest.scan_tree(input.payload)
    :ok = Verifier.validate_entries(payload, entries, descriptor, target.name, identity.identity)
    {:ok, canonical} = PayloadManifest.encode(payload)
    File.write!(Path.join(input.payload, Archive.manifest_path()), canonical)

    archive = Path.join(input.work, "register.tar")

    RegisterInputs.tool!(input, "/usr/bin/tar", [
      "--format=ustar",
      "--mtime=@0",
      "--sort=name",
      "--numeric-owner",
      "--owner=0",
      "--group=0",
      "--create",
      "--file",
      archive,
      "--directory",
      input.payload,
      "--",
      Archive.manifest_path() | @inputs
    ])

    {:ok, verified} = Verifier.verify(archive, descriptor, target.name, identity.identity)
    ^payload = verified.manifest
    closure = check_closure!(source, payload, input)
    write!(input.work, "closure.json", closure)

    verification = %{
      "schema" => "wotex.register-assembly@1",
      "repository_revision" => identity.document["repository_revision"],
      "profile" => descriptor.profile,
      "package" => descriptor.package,
      "target" => target.name,
      "build_identity" => identity.identity,
      "payload_identity" => payload.payload_identity,
      "payload_manifest_sha256" => Identity.sha256(canonical),
      "transport_sha256" => verified.transport_sha256,
      "closure_sha256" => Identity.sha256(CanonicalJSON.encode!(closure))
    }

    write!(input.work, "assembly.json", verification)
  end

  defp check_closure!(source, payload, input) do
    system_root = Path.join(input.work, "empty-system")
    File.mkdir!(system_root)

    artifact = %DependencyClosure.Artifact{
      name: Path.join([payload.package, payload.profile, payload.build_identity]),
      external_libraries: source.descriptor.raw["external_libraries"],
      path: input.payload,
      target: payload.target,
      build_identity: payload.build_identity,
      payload_identity: payload.payload_identity
    }

    {:ok, closure} = DependencyClosure.check([artifact], system_root, source.target, source.system)
    [] = closure.edges
    @programs = Enum.sort(Enum.map(closure.files, &Map.fetch!(&1, "path")))

    for file <- closure.files do
      %{"interpreter" => nil, "needed" => [], "architecture" => "aarch64"} = file

      true =
        Enum.any?(payload.entries, fn entry ->
          entry["path"] == file["path"] and entry["sha256"] == file["sha256"] and
            entry["mode"] == 0o755
        end)
    end

    closure
    |> Map.from_struct()
    |> Map.new(fn {key, value} -> {Atom.to_string(key), value} end)
    |> Map.merge(%{"schema" => "wotex.native-dependency-closure@1", "result" => "passed"})
  end

  defp write!(root, name, value) do
    bytes = CanonicalJSON.encode!(value)
    File.write!(Path.join(root, name), bytes)
    Identity.sha256(bytes)
  end
end
