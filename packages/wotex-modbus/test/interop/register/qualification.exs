defmodule Wotex.Modbus.Check.RegisterQualification do
  @moduledoc false

  alias Wotex.Modbus.Check.RegisterInputs
  alias Wotex.Workspace.NativeArtifact.{Cache, Identity, Verifier}

  @spec check!(map(), map()) :: :ok
  def check!(input, %{descriptor: descriptor, identity: identity, target: target}) do
    :ok = check_pipes!(input)
    archive = Path.join(input.work, "register.tar")
    cache = Path.join(input.work, "cache")
    build = identity.identity
    {:ok, first} = Cache.adopt(archive, descriptor, target.name, build, cache)
    false = first.reused
    {:ok, second} = Cache.adopt(archive, descriptor, target.name, build, cache)
    true = second.reused
    true = first.manifest == second.manifest
    true = first.transport_sha256 == Identity.sha256(File.read!(archive))
    {:ok, _} = Cache.inspect(cache, build, descriptor, target.name)

    # Work only on private copies. Preserve the verified inputs and cache.
    negative = Path.join(input.work, "negative")
    File.mkdir!(negative)

    try do
      corrupt = Path.join(negative, "changed.tar")
      bytes = File.read!(archive)
      code = File.read!(Path.join(input.payload, "register-rust"))
      {offset, _} = :binary.match(bytes, code)
      <<prefix::binary-size(^offset), octet, tail::binary>> = bytes
      File.write!(corrupt, [prefix, Bitwise.bxor(octet, 1), tail])
      {:error, _} = Verifier.verify(corrupt, descriptor, target.name, build)
      {:error, _} = Verifier.verify(archive, descriptor, target.name, Identity.sha256(build))

      damaged = Path.join(negative, "cache")
      File.cp_r!(cache, damaged)
      path = Path.relative_to(first.path, cache)
      File.rm!(Path.join([damaged, path, "payload/notices.json"]))
      {:error, _} = Cache.inspect(damaged, build, descriptor, target.name)
      {:ok, _} = Cache.inspect(cache, build, descriptor, target.name)
      :ok
    after
      File.rm_rf!(negative)
    end
  end

  # Exercise the actual custody loop with controlled private pipes. Keep
  # all test code and its executable outside the verified payload.
  defp check_pipes!(input) do
    executable = Path.join(input.work, "register-faults")
    source = Path.join(input.sources, "test/interop/native/register_faults.c")

    RegisterInputs.tool!(
      input,
      "/usr/bin/gcc-13",
      ~w(-std=c11 -O2 -Wall -Wextra -Werror -static) ++ [source, "-o", executable]
    )

    "register pipe checks passed\n" = RegisterInputs.tool!(input, executable, [])
    Mix.shell().info("verified register pipe readiness and fault cleanup")
  end
end
