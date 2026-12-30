defmodule Wotex.Lab.Check.NervesGuest do
  @moduledoc false

  alias Wotex.Lab.Check.GuestConsole
  alias Wotex.Lab.Evidence.{Digest, Record}

  @host Path.expand("../../hosts/nerves", __DIR__)
  @sources ~w(config/config.exs lib/wotex_lab_nerves/application.ex
              lib/wotex_lab_nerves/smoke.ex mix.exs mix.lock rel/vm.args.eex)
  @loader "sha256:bcac25387c9ee094d10c0c2d256144004b769af7df429632ba73dc1196e058f4"
  @signature [
    %{"id" => "WLB-C10:qemu-aarch64-boot", "status" => "not_run"},
    %{"id" => "WLB-C03:thermal-binary", "status" => "pass"},
    %{"id" => "WLB-C10:loopback-reconnect", "status" => "pass"}
  ]
  @outcomes %{
    hardware: "not-run",
    proposal: 22.0,
    read_before_restart: 20.0,
    read_after_restart: 21.0,
    target: "qemu_aarch64"
  }

  @spec run!(Path.t(), Path.t(), Path.t()) :: map()
  def run!(firmware, loader, workspace) do
    check_file!(firmware, 256 * 1_024 * 1_024)
    check_file!(loader, 128 * 1_024)
    Path.type(workspace) == :absolute || raise "expected an absolute guest workspace"
    File.mkdir!(workspace)

    try do
      File.chmod!(workspace, 0o700)
      File.cp!(loader, Path.join(workspace, "loader.elf"))
      Digest.file!(Path.join(workspace, "loader.elf")) == @loader || raise "wrong guest loader"
      image = Path.join(workspace, "lab.fw")
      File.cp!(firmware, image)
      prepare!(workspace)
      commands = for index <- 1..2, do: command(index)

      [first, second] =
        workspace
        |> GuestConsole.observe!(arguments(), commands)
        |> Enum.with_index(1)
        |> Enum.map(fn {output, index} -> observation!(output, index) end)

      first == second || raise "guest observations differ"
      %{firmware: Digest.file!(image), loader: @loader, observations: [first, second]}
    after
      File.rm_rf!(workspace)
    end
  end

  defp check_file!(path, limit) do
    with :absolute <- Path.type(path),
         {:ok, %{type: :regular, size: size}} when size > 0 and size <= limit <- File.lstat(path) do
      :ok
    else
      _ -> raise "expected a bounded local file at an absolute path"
    end
  end

  defp prepare!(workspace) do
    GuestConsole.command!(workspace, "fwup", ~w(--verify -i lab.fw))
    metadata = GuestConsole.command!(workspace, "fwup", ~w(--metadata -i lab.fw))
    fields = String.split(metadata, "\n")

    ("meta-platform=qemu_aarch64" in fields and "meta-product=wotex_lab_nerves" in fields) ||
      raise "expected a Lab guest firmware"

    GuestConsole.command!(workspace, "fwup", ~w(-a -i lab.fw -d guest.img -t complete))
  end

  defp arguments do
    ~w(-no-user-config -nodefaults -machine virt -cpu cortex-a53 -smp 1 -m 384M
       -kernel loader.elf -nic none -global virtio-mmio.force-legacy=false
       -drive if=none,file=guest.img,format=raw,id=vdisk
       -device virtio-blk-device,drive=vdisk,bus=virtio-mmio-bus.0
       -display none -serial mon:stdio -no-reboot)
  end

  # Split the prefix so the console's echo cannot be mistaken for a record.
  defp command(index) do
    ~s|{:ok, %{evidence: e}} = WotexLabNerves.Smoke.run(); {:ok, json} = Wotex.Lab.Evidence.Record.encode(e); IO.puts(["WO", "TEX#{index}>", json])|
  end

  @spec observation!(binary(), 1 | 2) :: map()
  def observation!(console, index) do
    prefix = "WOTEX#{index}>"
    lines = String.split(console, "\n")
    reports = Enum.filter(lines, &String.starts_with?(&1, "WOTEX"))

    with [line] <- reports,
         true <- String.starts_with?(line, prefix),
         json = String.replace_prefix(line, prefix, ""),
         bytes = String.trim_trailing(json, "\r"),
         true <- byte_size(bytes) <= 16_384,
         {:ok, fields} <- Wotex.JSON.decode(bytes),
         {:ok, record} <- Record.from_map(fields),
         {:ok, ^bytes} <- Record.encode(record),
         true <- record.outcomes === @outcomes,
         true <- record.budgets == %{deadline_ms: 5_000, max_children: 8},
         true <- expected?(fields) do
      fields
    else
      _ -> raise "missing or invalid guest observation #{index}"
    end
  end

  defp expected?(fields) do
    {:ok, source} = Digest.tree(@host, @sources)

    fixture =
      Digest.file!(Application.app_dir(:wotex_lab, "priv/fixtures/thermal/thing-description.json"))

    fields["scenario_id"] == "nerves-qemu-aarch64-smoke" and
      fields["inputs"] == ["fixture:thermal/thing-description.json", "target:qemu_aarch64"] and
      fields["source_tree_digest"] == source and
      fields["lock_digest"] == Digest.file!(Path.join(@host, "mix.lock")) and
      fields["fixtures"] == %{"thermal/thing-description.json" => fixture} and
      fields["assertions"] == @signature and
      fields["cleanup"] == %{"status" => "ok", "details" => %{"things" => 0}}
  end
end
