# Run through the repository tooling project with the pinned B01 workspace.
for file <- ~w(host.exs build.exs payload.exs qualification.exs),
    do: Code.require_file(file, __DIR__)

defmodule Wotex.BLE.Check.Provisioned.Assembly do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.{Build, Host, Payload, Qualification}
  alias Wotex.Workspace.Manifest
  alias Wotex.Workspace.NativeArtifact.{Identity, Inventory}

  @spec run([String.t()]) :: :ok
  def run([
        "--revision",
        revision,
        "--native",
        native,
        "--manifest-sha256",
        pin,
        "--workspace",
        work
      ]) do
    :absolute = Path.type(work)
    ^work = Path.expand(work)
    true = Regex.match?(~r/\A[0-9a-f]{40}\z/, revision)
    true = Regex.match?(~r/\A[0-9a-f]{64}\z/, pin)
    :ok = Host.check_directory!(Path.dirname(work))
    false = String.starts_with?(work, [File.cwd!() <> "/", native <> "/"])
    {:error, :enoent} = File.lstat(work)
    source = inputs!(revision)
    record = Build.verify!(native, pin, source.lock)

    input = %{
      native: native,
      pin: pin,
      work: work,
      payload: Path.join(work, "payload"),
      record: record
    }

    {assembly, digest} = assemble!(input, source)

    repeat = Path.join(work, "repeat")

    {^assembly, ^digest} =
      assemble!(%{input | work: repeat, payload: Path.join(repeat, "payload")}, source)

    :ok = Qualification.check!(input, source, assembly)
    ^source = inputs!(revision)
    ^record = Build.verify!(native, pin, source.lock)

    Mix.shell().info(
      "verified repeated BlueZ assembly, closure, cache and negative controls for " <> digest
    )
  end

  def run(_),
    do:
      raise(
        "expected --revision REVISION --native B01 --manifest-sha256 SHA256 --workspace NEW_DIRECTORY"
      )

  defp assemble!(input, source) do
    File.mkdir!(input.work)
    File.chmod!(input.work, 0o700)
    :ok = Build.stage!(input, source)
    Payload.seal!(input, source)
  end

  defp inputs!(revision) do
    manifest = Manifest.load!()
    {:ok, inventory} = Inventory.load(manifest)
    {:ok, descriptor} = Inventory.fetch(inventory, "wotex-ble", "production")
    target = Map.fetch!(manifest.native_artifact.targets, "linux-aarch64")
    system = Map.fetch!(manifest.native_artifact.systems, target.system)
    {:ok, identity} = Identity.build(descriptor, target.name, revision, manifest)

    %{
      descriptor: descriptor,
      identity: identity,
      target: target,
      system: system,
      lock: Host.inputs!()
    }
  end
end

Wotex.BLE.Check.Provisioned.Assembly.run(System.argv())
