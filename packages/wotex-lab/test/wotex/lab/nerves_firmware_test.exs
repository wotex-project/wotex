Code.require_file("../../../bin/support/child_environment.exs", __DIR__)
Code.require_file("../../../bin/support/guest_console.exs", __DIR__)
Code.require_file("../../../bin/support/firmware_runtime.exs", __DIR__)
Code.require_file("../../../bin/support/nerves_firmware.exs", __DIR__)

defmodule Wotex.Lab.NervesFirmwareTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.{FirmwareRuntime, GuestConsole, NervesFirmware}

  @path "srv/erlang/erts-17.0.6/bin/beam.smp"
  @interpreter "/lib/ld-linux-aarch64.so.1\0"

  test "the pinned fwup labels and root filesystems identify four distinct targets" do
    for target <- ~w(rpi3 rpi4 rpi5 qemu_aarch64) do
      arch = if target == "rpi5", do: "aarch64", else: "arm"
      version = if target == "qemu_aarch64", do: "0.4.2", else: "2.1.2"

      metadata = """
      meta-platform=#{target}
      meta-architecture=#{arch}
      meta-product=wotex_lab_nerves
      meta-version=0.1.0
      """

      release = """
      ID=nerves
      NERVES_SYSTEM_BR_VERSION=1.34.4
      NERVES_SYSTEM_NAME=nerves_system_#{target}
      NERVES_SYSTEM_VERSION=#{version}
      """

      assert :ok = NervesFirmware.check_metadata!(target, metadata)
      assert :ok = NervesFirmware.check_system!(target, release)
      other = if target == "rpi3", do: "rpi4", else: "rpi3"
      assert_raise RuntimeError, fn -> NervesFirmware.check_metadata!(other, metadata) end
      assert_raise RuntimeError, fn -> NervesFirmware.check_system!(other, release) end

      for bad <- [
            metadata <> "meta-platform=#{target}",
            metadata <> "meta-product=other",
            String.replace(metadata, "meta-version=0.1.0", ""),
            String.replace(metadata, "meta-architecture=#{arch}", "meta-architecture=x86")
          ] do
        assert_raise RuntimeError, fn -> NervesFirmware.check_metadata!(target, bad) end
      end

      for bad <- [
            release <> "NERVES_SYSTEM_NAME=other",
            String.replace(release, "1.34.4", "1.34.1"),
            String.replace(release, version, "0.0.0")
          ] do
        assert_raise RuntimeError, fn -> NervesFirmware.check_system!(target, bad) end
      end
    end
  end

  test "only one versioned ERTS runtime can supply the ELF input" do
    listing = "squashfs-root/srv\nsquashfs-root/#{@path}\n"
    assert @path == NervesFirmware.runtime_path!(listing)

    for bad <- ["", listing <> listing, String.replace(listing, "17.0.6", "../etc")] do
      assert_raise RuntimeError, fn -> NervesFirmware.runtime_path!(bad) end
    end
  end

  test "class, machine, endianness and ARM float ABI must agree" do
    assert :ok = FirmwareRuntime.check!(arm64(), "gnu")
    assert :ok = FirmwareRuntime.check!(arm32(), "gnueabihf")
    assert_raise RuntimeError, fn -> FirmwareRuntime.check!(arm64(), "gnueabihf") end
    assert_raise RuntimeError, fn -> FirmwareRuntime.check!(arm32(), "gnu") end

    for {offset, byte} <- [{4, 1}, {5, 2}, {18, 40}, {54, 32}] do
      <<head::binary-size(^offset), _, tail::binary>> = arm64()
      bad = <<head::binary, byte, tail::binary>>
      assert_raise RuntimeError, fn -> FirmwareRuntime.check!(bad, "gnu") end
    end

    assert_raise RuntimeError, fn -> FirmwareRuntime.check!(arm32(0x05000200), "gnueabihf") end
  end

  test "a loader string outside one bounded PT_INTERP is insufficient" do
    valid = arm64()

    for n <- 0..(byte_size(valid) - 1) do
      assert_raise RuntimeError, fn -> FirmwareRuntime.check!(binary_part(valid, 0, n), "gnu") end
    end

    for bad <- [
          arm64(0),
          arm64(2, 176),
          arm64(1, 0xFFFFFFFFFFFFFFFF),
          arm64(1, 120, "/bin/other\0")
        ] do
      assert_raise RuntimeError, fn -> FirmwareRuntime.check!(bad, "gnu") end
    end
  end

  @tag :tmp_dir
  test "refuses unknown targets, relative, empty or linked files and reused workspaces", %{
    tmp_dir: root
  } do
    firmware = Path.join(root, "image")
    link = Path.join(root, "alias")
    work = Path.join(root, "work")
    File.write!(firmware, "")
    File.ln_s!(firmware, link)

    for input <- [firmware, link, "image", root] do
      assert_raise RuntimeError, fn -> NervesFirmware.run!("rpi5", input, work) end
    end

    File.write!(firmware, "input")
    assert_raise RuntimeError, fn -> NervesFirmware.run!("host", firmware, work) end
    assert_raise RuntimeError, fn -> NervesFirmware.run!("rpi5", firmware, "work") end
    assert_raise RuntimeError, fn -> NervesFirmware.run!("rpi5", link, work) end
    assert_raise File.Error, fn -> NervesFirmware.run!("rpi5", firmware, root) end
    refute File.exists?(work)
    assert File.read!(firmware) == "input"
  end

  @tag :tmp_dir
  test "streams tool output into fresh private files with a hard byte limit", %{tmp_dir: root} do
    assert :ok = GuestConsole.capture!(root, "printf", ["123"], "bytes", 3)
    assert_raise File.Error, fn -> GuestConsole.capture!(root, "printf", ["4"], "bytes", 3) end
    assert File.read!(Path.join(root, "bytes")) == "123"

    assert_raise RuntimeError, "guest file output limit exceeded", fn ->
      GuestConsole.capture!(root, "printf", ["1234"], "too-much", 3)
    end

    assert_raise RuntimeError, fn -> GuestConsole.capture!(root, "false", [], "failure", 3) end
    assert_raise RuntimeError, fn -> GuestConsole.capture!(root, "true", [], "../escape", 3) end
  end

  defp arm64(count \\ 1, start \\ 120, loader \\ @interpreter) do
    header =
      <<0x7F, "ELF", 2, 1, 1, 0::72, 3::little-16, 183::little-16, 1::little-32, 0::64,
        64::little-64, 0::96, 64::little-16, 56::little-16, count::little-16, 0::48>>

    entry = <<3::little-32, 0::32, start::little-64, 0::128, byte_size(loader)::little-64, 0::128>>
    header <> :binary.copy(entry, count) <> loader
  end

  defp arm32(flags \\ 0x05000400) do
    loader = "/lib/ld-linux-armhf.so.3\0"

    <<0x7F, "ELF", 1, 1, 1, 0::72, 3::little-16, 40::little-16, 1::little-32, 0::32, 52::little-32,
      0::32, flags::little-32, 52::little-16, 32::little-16, 1::little-16, 0::48, 3::little-32,
      84::little-32, 0::64, byte_size(loader)::little-32, 0::96, loader::binary>>
  end
end
