for source <-
      ~w(child_environment guest_console firmware_runtime nerves_firmware nerves_guest nerves_board) do
  Code.require_file("../../../bin/support/#{source}.exs", __DIR__)
end

defmodule Wotex.Lab.NervesBoardTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Check.{NervesBoard, NervesGuest}
  alias Wotex.Lab.Evidence.{Digest, Record}

  @sha String.duplicate("12ab", 16)
  @runtime "sha256:" <> @sha
  @image %{target: "rpi5", runtime: @runtime, hardware: "not-run"}
  @platform "aarch64-buildroot-linux-gnu"
  @path "/srv/erlang/lib/wotex_lab_nerves-0.1.0/ebin/Elixir.WotexLabNerves.Smoke.beam"
  @root "/dev/root / squashfs ro,relatime,errors=continue 0 0"
  @tmp "tmpfs /root tmpfs rw,nodev,relatime,size=32768k,mode=700 0 0"
  @identity [@runtime, 8, @platform, @path, [@root, @tmp]]

  test "each CPU gets one read-only root, no network and an ephemeral data mount" do
    for {target, cpu} <- [{"rpi5", "cortex-a76"}, {"rpi3", "cortex-a53"}, {"rpi4", "cortex-a72"}] do
      assert [
               "-no-user-config",
               "-nodefaults",
               "-machine",
               "virt,accel=tcg",
               "-cpu",
               ^cpu,
               "-smp",
               "1",
               "-m",
               "384M",
               "-kernel",
               "Image",
               "-nic",
               "none",
               "-global",
               "virtio-mmio.force-legacy=false",
               "-drive",
               "if=none,file=rootfs.img,format=raw,readonly=on,id=vdisk",
               "-device",
               "virtio-blk-device,drive=vdisk,bus=virtio-mmio-bus.0",
               "-display",
               "none",
               "-serial",
               "mon:stdio",
               "-no-reboot",
               "-append",
               boot
             ] = NervesBoard.arguments(target)

      assert boot ==
               "console=ttyAMA0,115200 root=/dev/vda rootfstype=squashfs ro rootwait " <>
                 "-- -c ttyAMA0 -m tmpfs:/root:tmpfs:nodev:size=32m,mode=700"
    end
  end

  @tag :tmp_dir
  test "only pinned local board images reach the inspector", %{tmp_dir: dir} do
    file = Path.join(dir, "untrusted")
    link = Path.join(dir, "link")
    work = Path.join(dir, "guest")
    File.write!(file, "invalid firmware")
    File.ln_s!(file, link)

    for target <- ["host", "qemu_aarch64", "rpi", "rpi5 "] do
      assert_raise RuntimeError, ~r/board target/, fn ->
        NervesBoard.run!(target, file, @sha, file, work)
      end
    end

    for kernel <- [dir, link, "relative", work] do
      assert_raise RuntimeError, ~r/bounded local kernel/, fn ->
        NervesBoard.run!("rpi5", file, @sha, kernel, work)
      end
    end

    for sha <- ["", @runtime, String.upcase(@sha), @sha <> "\n", String.duplicate("a", 63)] do
      assert_raise RuntimeError, ~r/firmware SHA-256/, fn ->
        NervesBoard.run!("rpi5", file, sha, file, work)
      end
    end

    assert_raise File.Error, fn -> NervesBoard.run!("rpi5", file, @sha, file, dir) end

    assert_raise RuntimeError, "wrong firmware digest", fn ->
      NervesBoard.run!("rpi5", file, @sha, file, work)
    end

    refute File.exists?(work)
    assert File.read!(file) == "invalid firmware"
  end

  test "the live architecture and digest must match the inspected executable" do
    response = line(0, @identity)
    assert :ok = NervesBoard.check_identity!("rpi5", @runtime, response)
    assert :ok = NervesBoard.check_identity!("rpi4", @runtime, response)
    arm = [@runtime, 4, "arm-buildroot-linux-gnueabihf", @path, [@root, @tmp]]
    assert :ok = NervesBoard.check_identity!("rpi3", @runtime, line(0, arm))

    for bad <- [
          line(0, arm),
          line(1, @identity),
          response <> response,
          String.trim(response),
          "iex(1)> " <> response,
          line(0, List.replace_at(@identity, 1, 4)),
          line(0, List.replace_at(@identity, 2, "arm64")),
          line(0, List.replace_at(@identity, 3, "/tmp/other.beam")),
          line(0, List.replace_at(@identity, 4, [@root])),
          String.replace(response, "ro,", "rw,"),
          String.replace(response, "32768k", "65536k"),
          String.replace(response, "nodev", "dev"),
          String.replace(response, @runtime, "other")
        ] do
      assert_raise RuntimeError, fn -> NervesBoard.check_identity!("rpi5", @runtime, bad) end
    end
  end

  test "terminal noise cannot supply a missing or unterminated observation" do
    data = String.duplicate("x", 16_384)
    assert ^data = NervesGuest.payload!("iex(1)> \nWOTEX1>" <> data <> "\r\niex(2)> ", 1)

    for bad <- [
          "WOTEX0>\n",
          "WOTEX0>x",
          "WOTEX0>\r\n",
          "WOTEX0>" <> data <> "x\r\n",
          "WOTEX0>one\nWOTEX1>two\n",
          "WOTEX0>x\nWOTEX"
        ] do
      assert_raise RuntimeError, fn -> NervesGuest.payload!(bad, 0) end
    end
  end

  @tag :tmp_dir
  test "both records bind the project inputs, platform, result and unrun board case", %{
    tmp_dir: dir
  } do
    doc = smoke(dir)
    identity = line(0, @identity)
    first = line(1, doc)
    second = line(2, doc)
    check = fn replies -> NervesBoard.verify!(@image, replies, dir) end

    assert %{
             cpu: "cortex-a76",
             hardware: "not-run",
             execution: "qemu-virt",
             observations: [^doc, ^doc]
           } = check.([identity, first, second])

    for bad <- [
          [],
          [identity],
          [identity, first],
          [identity, second, first],
          [identity, first, first],
          [first, second, identity],
          [identity, first, second, second],
          [identity, first, line(2, %{doc | "durations" => %{"run_ms" => 1}})]
        ] do
      assert_raise RuntimeError, fn -> check.(bad) end
    end

    for bad <- changed_records(doc) do
      assert_raise RuntimeError, fn -> check.([identity, line(1, bad), line(2, bad)]) end
    end

    File.write!(Path.join(dir, "mix.lock"), "changed")
    assert_raise RuntimeError, fn -> check.([identity, first, second]) end
  end

  defp line(index, value) do
    {:ok, bytes} = Wotex.JSON.encode(value)
    "WOTEX#{index}>" <> bytes <> "\r\n"
  end

  defp changed_records(doc) do
    [
      put_in(doc, ["outcomes", "hardware"], "pass"),
      put_in(doc, ["outcomes", "target"], "rpi3"),
      put_in(doc, ["outcomes", "proposal"], 21.0),
      put_in(doc, ["outcomes", "read_before_restart"], 21.0),
      put_in(doc, ["outcomes", "read_after_restart"], 20.0),
      put_in(doc, ["cleanup", "details", "things"], 1),
      put_in(doc, ["toolchain", "platform"], "arm-buildroot-linux-gnueabihf"),
      put_in(doc, ["toolchain", "backend"], "other"),
      put_in(doc, ["budgets", "max_children"], 9),
      put_in(doc, ["assertions", Access.at(0), "status"], "pass"),
      %{doc | "seed" => 43},
      %{doc | "lock_digest" => @runtime},
      %{doc | "source_tree_digest" => @runtime},
      %{doc | "scenario_id" => "nerves-rpi3-smoke"},
      %{doc | "fixtures" => %{}}
    ]
  end

  defp smoke(dir) do
    for path <- ~w(mix.lock mix.exs config/config.exs rel/vm.args.eex
                    lib/wotex_lab_nerves/application.ex lib/wotex_lab_nerves/smoke.ex) do
      dst = Path.join(dir, path)
      File.mkdir_p!(Path.dirname(dst))
      File.write!(dst, path)
    end

    {:ok, tree} = Digest.tree(dir, ["**/*"])
    fixture = "thermal/thing-description.json"
    bytes = Digest.file!(Application.app_dir(:wotex_lab, "priv/fixtures/" <> fixture))

    {:ok, record} =
      Record.new(%{
        scenario_id: "nerves-rpi5-smoke",
        revision: "source",
        attempt: 1,
        source_tree_digest: tree,
        lock_digest: Digest.file!(Path.join(dir, "mix.lock")),
        dependencies: [%{name: "wotex", version: "0.1.0", archive: :missing}],
        fixtures: %{fixture => bytes},
        seed: 42,
        toolchain: %{Digest.toolchain(Nx.BinaryBackend) | platform: @platform},
        budgets: %{deadline_ms: 5_000, max_children: 8},
        inputs: ["fixture:" <> fixture, "target:rpi5"],
        assertions: [
          %{id: "WLB-C10:rpi5-boot", status: :not_run},
          %{id: "WLB-C03:thermal-binary", status: :pass},
          %{id: "WLB-C10:loopback-reconnect", status: :pass}
        ],
        outcomes: %{
          target: "rpi5",
          hardware: "not-run",
          proposal: 22.0,
          read_before_restart: 20.0,
          read_after_restart: 21.0
        },
        durations: %{},
        cleanup: %{status: :ok, details: %{things: 0}}
      })

    Record.to_map(record)
  end
end
