defmodule Wotex.BLE.Check.Provisioned.Qualification do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.{Host, Payload}
  alias Wotex.Workspace.NativeArtifact.{Cache, Identity, PayloadManifest, Verifier}

  @spec check!(map(), map(), map()) :: :ok
  def check!(
        input,
        %{descriptor: descriptor, identity: identity, target: target} = source,
        assembly
      ) do
    archive = Path.join(input.work, "bluez.tar")
    cache = Path.join(input.work, "cache")
    build = identity.identity
    {:ok, first} = Cache.adopt(archive, descriptor, target.name, build, cache)
    false = first.reused
    {:ok, second} = Cache.adopt(archive, descriptor, target.name, build, cache)
    true = second.reused
    true = first.manifest == second.manifest
    true = first.transport_sha256 == assembly["transport_sha256"]
    true = first.transport_sha256 == Host.digest!(archive)
    {:ok, _} = Cache.inspect(cache, build, descriptor, target.name)

    negative = Path.join(input.work, "negative")
    File.mkdir!(negative)

    try do
      {:error, _} = Verifier.verify(archive, descriptor, target.name, Identity.sha256(build))
      {:error, _} = Verifier.verify(archive, descriptor, "linux-x86-64", build)
      corrupt!(archive, negative, input.payload, first.manifest, source)
      missing!(cache, negative, first.path, source)
      closure!(input, source, negative, first.manifest)
      {:ok, _} = Cache.inspect(cache, build, descriptor, target.name)
      :ok
    after
      File.rm_rf!(negative)
    end
  end

  defp corrupt!(archive, negative, directory, manifest, source) do
    bytes = File.read!(archive)
    changed = Path.join(negative, "changed.tar")

    for entry <- manifest.entries do
      content = File.read!(Path.join(directory, entry["path"]))
      {offset, _} = :binary.match(bytes, content)
      <<prefix::binary-size(^offset), octet, tail::binary>> = bytes
      File.write!(changed, [prefix, Bitwise.bxor(octet, 1), tail])

      {:error, _} =
        Verifier.verify(changed, source.descriptor, source.target.name, manifest.build_identity)
    end
  end

  defp missing!(cache, negative, path, source) do
    damaged = Path.join(negative, "cache")
    File.cp_r!(cache, damaged)
    copy = Path.join([damaged, Path.relative_to(path, cache), "payload"])

    for name <- ~w(components.json notices.json source-build.json output/bin/wotex-ble-guardian) do
      file = Path.join(copy, name)
      other = Path.join(negative, "removed")
      File.rename!(file, other)

      {:error, _} =
        Cache.inspect(damaged, source.identity.identity, source.descriptor, source.target.name)

      File.rename!(other, file)
    end

    file = Path.join(copy, "output/lib/libdbus-1.so.3")
    File.chmod!(file, 0o755)

    {:error, _} =
      PayloadManifest.build(source.descriptor, source.target.name, source.identity.identity, copy)

    {:error, _} =
      Cache.inspect(damaged, source.identity.identity, source.descriptor, source.target.name)
  end

  defp closure!(input, source, negative, manifest) do
    root = Host.stage_system!(negative, source.lock["system"])

    for link <- ~w(usr/lib/ld-linux-aarch64.so.1 usr/lib/aarch64-linux-gnu/libexpat.so.1.9.1) do
      path = Path.join(root, link)
      removed = Path.join(negative, "removed")
      File.rename!(path, removed)

      try do
        Payload.closure!(input, source, root, manifest)
        raise "accepted an incomplete system"
      rescue
        error in MatchError ->
          {:error, _} = error.term
      after
        File.rename!(removed, path)
      end
    end

    true =
      Host.json!(Path.join(input.work, "closure.json")) ==
        Payload.closure!(input, source, root, manifest)

    :ok
  end
end
