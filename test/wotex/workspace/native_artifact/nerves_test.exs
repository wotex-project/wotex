defmodule Wotex.Workspace.NativeArtifact.NervesTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Workspace.Manifest
  alias Wotex.Workspace.NativeArtifact.Descriptor
  alias Wotex.Workspace.NativeArtifact.Identity
  alias Wotex.Workspace.NativeArtifact.Inventory

  @targets ~w(rpi5 rpi3 rpi4 qemu_aarch64)
  @host "packages/wotex-lab/hosts/nerves"

  setup_all do
    manifest = Manifest.load!()
    assert {:ok, inventory} = Inventory.load(manifest)
    {:ok, manifest: manifest, inventory: inventory}
  end

  test "each firmware identity selects its own lock, toolchain, ABI and image", context do
    ids = Enum.map(@targets, &firmware_identity(&1, context))
    assert length(Enum.uniq(ids)) == length(@targets)
  end

  test "hosted investigations cannot satisfy a firmware target", context do
    assert {:ok, host} = Inventory.fetch(context.inventory, "wotex-lab", "hosted-investigation")

    for target <- @targets do
      assert {:ok, %{status: :unsupported}} = Descriptor.target(host, profile(target))
    end
  end

  defp firmware_identity(target, context) do
    name = profile(target)
    assert {:ok, firmware} = Inventory.fetch(context.inventory, "wotex-lab", name)
    assert {:ok, %{status: :unsupported}} = Descriptor.target(firmware, "linux-aarch64")

    assert {:ok, artifact} =
             Identity.build(firmware, name, String.duplicate("a", 40), context.manifest)

    assert firmware.kind == "firmware"
    raw = firmware.raw
    assert raw["build"]["options"] == %{"mix_target" => target, "mix_env" => "prod"}
    assert raw["qualification"]["options"]["mix_target"] == target
    assert "hosts/nerves/rel/vm.args.eex" in raw["sources"]["first_party"]
    assert [%{"kind" => "file", "required" => true, "path" => image}] = raw["outputs"]
    assert image == "hosts/nerves/_build/#{target}_prod/nerves/images/wotex_lab_nerves.fw"
    check_abi(target, artifact.document["target"])
    check_lock(target, artifact.document["toolchain"]["requirements"], raw["compatibility"])
    artifact.identity
  end

  defp check_abi(target, spec) do
    {arch, abi} = if target == "rpi3", do: {"arm", "gnueabihf"}, else: {"aarch64", "gnu"}

    assert %{"architecture" => ^arch, "abi" => ^abi, "libc" => "glibc", "endianness" => "little"} =
             spec
  end

  defp check_lock(target, requirements, compatibility) do
    lock = File.read!(Path.join(@host, "mix.lock"))
    project = File.read!(Path.join(@host, "mix.exs"))

    toolchain =
      if target == "rpi3", do: "armv7_nerves_linux_gnueabihf", else: "aarch64_nerves_linux_gnu"

    system = "nerves_system_#{target}"
    assert requirements[system] == compatibility["nerves_system"]
    assert compatibility["host_equivalence"] == "none"
    assert project =~ ~s(nerves_bootstrap: "#{Map.fetch!(requirements, "nerves_bootstrap")}")

    assert project =~
             ~s({:#{system}, "#{requirements[system]}", runtime: false, targets: :#{target}})

    for name <- ["nerves", "nerves_system_br", system, "nerves_toolchain_#{toolchain}"] do
      version = Map.fetch!(requirements, name)
      assert lock =~ ~s("#{name}": {:hex, :#{name}, "#{version}",)
    end
  end

  defp profile(target), do: "nerves-" <> String.replace(target, "_", "-")
end
