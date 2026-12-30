Code.require_file("../../../bin/qualification/contract.exs", __DIR__)
Code.require_file("../../../bin/archive_members.exs", __DIR__)
Code.require_file("../../../bin/nerves/target.exs", __DIR__)
Code.require_file("../../../bin/nerves/build.exs", __DIR__)

defmodule Wotex.Zigbee.NervesTargetTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.Check.Nerves.{Build, Target}
  alias Wotex.Zigbee.Check.Qualification.Contract

  @pin String.duplicate("a", 64)
  @uart %{"driver_sha256" => @pin, "tests" => 19, "wotex_zigbee" => 61, "circuits_uart" => 8}

  test "WZG3-T6 the runtime is specific even when two boards share an architecture" do
    pi5 = Target.fetch!("rpi5")
    pi3 = Target.fetch!("rpi3")
    pi4 = Target.fetch!("rpi4")

    assert pi5.platform == "linux/arm64"
    assert pi3.platform == "linux/arm/v7"
    assert pi5.loader == pi4.loader
    refute pi5.beam == pi4.beam
    assert_raise ArgumentError, fn -> Target.fetch!("host") end
    assert_raise ArgumentError, fn -> Target.fetch!("") end
  end

  test "WZG3-T6 refuse a different ELF class, CPU, endian, soft-float driver or loader" do
    pi5 = Target.fetch!("rpi5")
    pi3 = Target.fetch!("rpi3")
    arm64 = driver(2, 183, 0, pi5.loader)
    armhf = driver(1, 40, 0x400, pi3.loader)
    assert Target.driver?(pi5, arm64)
    assert Target.driver?(pi3, armhf)

    for bytes <- [
          armhf,
          <<>>,
          driver(1, 183, 0, pi5.loader),
          driver(2, 40, 0, pi5.loader),
          driver(2, 183, 0, pi3.loader),
          driver(2, 183, 0, pi5.loader, 2)
        ] do
      refute Target.driver?(pi5, bytes)
    end

    refute Target.driver?(pi3, driver(1, 40, 0x200, pi3.loader))
  end

  @tag :tmp_dir
  test "WZG3-T6 reject reuse and malformed workspace mounts", %{tmp_dir: root} do
    File.chmod!(root, 0o700)
    workspace = Path.join(root, "first")
    assert :ok = Target.create!(workspace)
    assert :ok = Contract.private!(workspace)
    assert_raise File.Error, fn -> Target.create!(workspace) end

    for name <- ["relative", workspace <> ",rw", workspace <> ":rw"] do
      assert_raise ArgumentError, fn -> Target.create!(name) end
      refute File.exists?(name)
    end
  end

  @tag :tmp_dir
  test "WZG3-T6 reject extra or missing guest assets and symbolic links", %{tmp_dir: root} do
    File.mkdir!(Path.join(root, "lib"))
    file = Path.join(root, "lib/test.beam")
    File.write!(file, "fixture")
    names = ["lib/test.beam"]

    assert Build.inventory!(root, names) == :ok
    assert_raise ArgumentError, fn -> Build.inventory!(root, ["missing" | names]) end
    assert_raise ArgumentError, fn -> Build.inventory!(root, []) end
    File.ln_s!(file, Path.join(root, "link"))
    assert_raise ArgumentError, fn -> Build.inventory!(root, ["link" | names]) end
  end

  test "WZG3-T6 an installed result must describe the complete selected suite and driver" do
    assert Target.receipt!(Contract.encode(@uart), 19, @pin) == @uart
    recovery = Map.put(@uart, "tests", 13)
    assert Target.receipt!(Contract.encode(recovery), 13, @pin) == recovery

    for wrong <- [
          recovery,
          Map.put(@uart, "tests", 18),
          Map.put(@uart, "driver_sha256", String.duplicate("b", 64)),
          Map.put(@uart, "wotex_zigbee", 0),
          Map.put(@uart, "circuits_uart", 7),
          Map.put(@uart, "skipped", 1)
        ] do
      assert_raise ArgumentError, fn -> Target.receipt!(Contract.encode(wrong), 19, @pin) end
    end
  end

  defp driver(class, machine, flags, loader, endian \\ 1) do
    <<127, "ELF", class, endian, 1, 0::88, machine::little-16, 0::128, flags::little-32, "/lib/",
      loader::binary, 0>>
  end
end
