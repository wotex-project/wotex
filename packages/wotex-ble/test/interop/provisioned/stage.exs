# Control-side provisioning into an empty Docker volume, before consumer startup.
for file <- ~w(host.exs build.exs), do: Code.require_file("assembly/" <> file, __DIR__)

defmodule Wotex.BLE.Check.Provisioned.Stage do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.{Build, Host}
  alias Wotex.Workspace.Manifest
  alias Wotex.Workspace.NativeArtifact.{Cache, Identity, Inventory, PayloadManifest, Verifier}

  @target "linux-aarch64"
  @root "/opt/ble"
  @manifest "artifact-manifest.json"

  @spec run([String.t()]) :: :ok
  def run(["--workspace", work, "--assembly-sha256", pin | arm]) do
    :ok = Host.check_directory!(work)
    :ok = Host.check_directory!(@root)
    %{uid: 0, gid: 0, mode: 0o40755} = File.lstat!(@root)
    [] = File.ls!(@root)
    :ok = dedicated_mount!()
    true = Regex.match?(~r/\A[0-9a-f]{64}\z/, pin)
    file = Path.join(work, "assembly.json")
    ^pin = Host.digest!(file)

    %{
      "schema" => "wotex.ble-assembly@1",
      "repository_revision" => revision,
      "package" => "wotex-ble",
      "profile" => "production",
      "target" => @target,
      "build_identity" => build,
      "payload_identity" => payload
    } = record = Host.json!(file)

    manifest = Manifest.load!()
    {:ok, inventory} = Inventory.load(manifest)
    {:ok, descriptor} = Inventory.fetch(inventory, "wotex-ble", "production")
    {:ok, %{identity: ^build}} = Identity.build(descriptor, @target, revision, manifest)

    {directory, source, metadata} = select!(work, record, descriptor, arm)
    ^payload = metadata.payload_identity
    {:ok, bytes} = PayloadManifest.encode(metadata)
    true = Identity.sha256(bytes) == record["payload_manifest_sha256"]
    ^bytes = File.read!(Path.join(directory, @manifest))

    for path <- ~w(output output/bin output/lib) do
      target = Path.join(@root, path)
      File.mkdir!(target)
      File.chmod!(target, 0o755)
    end

    for %{"path" => name, "sha256" => digest, "mode" => mode} <- metadata.entries do
      base = if String.starts_with?(name, "output/"), do: source, else: directory
      copy!(base, name, mode, digest)
    end

    copy!(directory, @manifest, 0o644, record["payload_manifest_sha256"])
    {:ok, entries} = PayloadManifest.scan_tree(@root, [@manifest])
    :ok = Verifier.validate_entries(metadata, entries, descriptor, @target, build)
    copy!(work, "closure.json", 0o644, record["closure_sha256"])
    copy!(work, "assembly.json", 0o644, pin)
    Mix.shell().info("verified " <> hd(arm) <> " deployment " <> payload)
  end

  defp select!(work, record, descriptor, ["--source", native]) do
    build = record["build_identity"]
    source = Build.verify!(native, record["native_manifest_sha256"], Host.inputs!())
    {:ok, archive} = Verifier.verify(Path.join(work, "bluez.tar"), descriptor, @target, build)
    true = archive.transport_sha256 == record["transport_sha256"]

    for %{"path" => "output/" <> _ = name, "sha256" => sha} <- archive.manifest.entries do
      ^sha = Map.fetch!(source["artifacts"], name)
    end

    {Path.join(work, "payload"), native, archive.manifest}
  end

  defp select!(work, record, descriptor, ["--offline"]) do
    cache = Path.join(work, "cache")
    {:ok, entry} = Cache.inspect(cache, record["build_identity"], descriptor, @target)
    true = entry.transport_sha256 == record["transport_sha256"]
    directory = Path.join(entry.path, "payload")
    {directory, directory, entry.manifest}
  end

  defp dedicated_mount! do
    mounts =
      for line <- File.stream!("/proc/self/mountinfo"),
          [_, _, _, _, path, flags | _] = String.split(line),
          path == @root or String.starts_with?(path, @root <> "/") do
        true = "rw" in String.split(flags, ",")
        path
      end

    [@root] = mounts
    :ok
  end

  defp copy!(base, name, mode, digest) do
    file = Path.join(base, name)
    :ok = Host.check_directory!(Path.dirname(file))
    %{type: :regular} = File.lstat!(file)
    ^digest = Host.digest!(file)
    target = Path.join(@root, name)
    File.write!(target, File.read!(file), [:exclusive])
    File.chmod!(target, mode)
    ^digest = Host.digest!(target)
    :ok
  end
end

Wotex.BLE.Check.Provisioned.Stage.run(System.argv())
