# Run through the repository tooling project. This script belongs to the
# independent reference build, never to the installed Modbus library.
for file <- ~w(inputs.exs provenance.exs payload.exs qualification.exs),
    do: Code.require_file(file, __DIR__)

defmodule Wotex.Modbus.Check.RegisterAssembly do
  @moduledoc false

  alias Wotex.Modbus.Check.{RegisterInputs, RegisterPayload, RegisterProvenance}
  alias Wotex.Workspace.Manifest
  alias Wotex.Workspace.NativeArtifact.{Identity, Inventory}

  @spec run([String.t()]) :: :ok
  def run(["--qualify", "--revision", revision, "--cargo-home", cache, "--workspace", work]) do
    {input, source, digest} = build!(revision, cache, work)
    {_, ^source, ^digest} = build!(revision, cache, Path.join(work, "repeat"))
    :ok = Wotex.Modbus.Check.RegisterQualification.check!(input, source)
    Mix.shell().info("verified repeat build, cache and negative controls for " <> digest)
  end

  def run(["--revision", revision, "--cargo-home", cache, "--workspace", work]) do
    {_, _, digest} = build!(revision, cache, work)
    Mix.shell().info("verified register assembly sha256 " <> digest)
  end

  def run(_),
    do:
      raise("expected [--qualify] --revision REVISION --cargo-home CACHE --workspace NEW_DIRECTORY")

  defp build!(revision, cache, work) do
    {:unix, :linux} = :os.type()
    "aarch64-unknown-linux-gnu" = List.to_string(:erlang.system_info(:system_architecture))
    :absolute = Path.type(work)
    :absolute = Path.type(cache)
    true = work == Path.expand(work)
    true = cache == Path.expand(cache)
    false = String.starts_with?(work, File.cwd!() <> "/")
    false = String.starts_with?(work, cache <> "/")
    check_directory!(Path.dirname(work))
    check_directory!(cache)
    false = File.exists?(work)
    source = inputs!(revision)
    [header] = source.descriptor.raw["sources"]["upstream"]
    input = RegisterInputs.prepare!(work, cache, header)
    :ok = RegisterInputs.compile!(input)
    :ok = RegisterProvenance.write!(input, source.identity)
    digest = RegisterPayload.seal!(input, source)
    ^source = inputs!(revision)
    {input, source, digest}
  end

  defp check_directory!("/"), do: :ok

  defp check_directory!(path) do
    %{type: :directory} = File.lstat!(path)
    check_directory!(Path.dirname(path))
  end

  defp inputs!(revision) do
    manifest = Manifest.load!()
    {:ok, inventory} = Inventory.load(manifest)
    {:ok, descriptor} = Inventory.fetch(inventory, "wotex-modbus", "register-codec-reference")
    target = Map.fetch!(manifest.native_artifact.targets, "linux-aarch64")
    system = Map.fetch!(manifest.native_artifact.systems, target.system)
    {:ok, identity} = Identity.build(descriptor, target.name, revision, manifest)
    %{descriptor: descriptor, identity: identity, target: target, system: system}
  end
end

Wotex.Modbus.Check.RegisterAssembly.run(System.argv())
