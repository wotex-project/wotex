defmodule Wotex.Lab.Check.NervesGuest do
  @moduledoc false

  alias Wotex.Lab.Check.GuestConsole
  alias Wotex.Lab.Evidence.{Digest, Record}

  @host Path.expand("../../hosts/nerves", __DIR__)
  @sources ~w(config/config.exs lib/wotex_lab_nerves/application.ex
              lib/wotex_lab_nerves/smoke.ex mix.exs mix.lock rel/vm.args.eex)
  @loader "sha256:bcac25387c9ee094d10c0c2d256144004b769af7df429632ba73dc1196e058f4"
  @outcomes %{
    hardware: "not-run",
    proposal: 22.0,
    read_before_restart: 20.0,
    read_after_restart: 21.0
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
      replies = GuestConsole.observe!(workspace, arguments(), smoke_commands())

      %{
        firmware: Digest.file!(image),
        loader: @loader,
        observations: observations!(replies, "qemu_aarch64")
      }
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
  @spec smoke_commands() :: [String.t()]
  def smoke_commands do
    for index <- 1..2 do
      ~s|{:ok, %{evidence: e}} = WotexLabNerves.Smoke.run(); {:ok, json} = Wotex.Lab.Evidence.Record.encode(e); IO.puts(["WO", "TEX#{index}>", json])|
    end
  end

  @doc "Reads exactly one ordered, terminated response, excluding console echoes."
  @spec payload!(binary(), 0..2) :: binary()
  def payload!(console, index) do
    marker = "#{index}>"

    with [_, line] <- String.split("\n" <> console, "\nWOTEX", parts: 3),
         <<^marker::binary-size(2), rest::binary>> <- line,
         [json, _] <- :binary.split(rest, "\n"),
         true <- byte_size(json) in 1..16_385,
         bytes = String.replace_suffix(json, "\r", ""),
         true <- byte_size(bytes) in 1..16_384 do
      bytes
    else
      _ -> raise "missing or invalid guest observation #{index}"
    end
  end

  @doc "Verifies two smoke records from one VM against the selected Nerves project."
  @spec observations!([binary()], String.t(), Path.t()) :: [map()]
  def observations!(replies, target, host \\ @host) do
    case replies do
      [one, two] ->
        first = observation!(one, 1, target, host)
        second = observation!(two, 2, target, host)
        first === second || raise "guest observations differ"
        [first, second]

      _ ->
        raise "expected two guest observations"
    end
  end

  @spec observation!(binary(), 1 | 2) :: map()
  def observation!(console, index), do: observation!(console, index, "qemu_aarch64", @host)

  defp observation!(console, index, target, host) do
    bytes = payload!(console, index)
    outcomes = Map.put(@outcomes, :target, target)

    with {:ok, fields} <- Wotex.JSON.decode(bytes),
         {:ok, record} <- Record.from_map(fields),
         {:ok, ^bytes} <- Record.encode(record),
         true <- record.outcomes === outcomes,
         true <- record.budgets == %{deadline_ms: 5_000, max_children: 8},
         true <- expected?(fields, target, host) do
      fields
    else
      _ -> raise "missing or invalid guest observation #{index}"
    end
  end

  defp expected?(fields, target, host) do
    id = String.replace(target, "_", "-")
    {:ok, source} = Digest.tree(host, @sources)

    fixture =
      Digest.file!(Application.app_dir(:wotex_lab, "priv/fixtures/thermal/thing-description.json"))

    fields["scenario_id"] == "nerves-#{id}-smoke" and
      fields["revision"] == "source" and fields["attempt"] == 1 and fields["seed"] == 42 and
      fields["inputs"] == ["fixture:thermal/thing-description.json", "target:#{target}"] and
      fields["source_tree_digest"] == source and
      fields["lock_digest"] == Digest.file!(Path.join(host, "mix.lock")) and
      fields["fixtures"] == %{"thermal/thing-description.json" => fixture} and
      fields["assertions"] == assertions(id) and
      fields["cleanup"] == %{"status" => "ok", "details" => %{"things" => 0}}
  end

  defp assertions(id) do
    [
      %{"id" => "WLB-C10:#{id}-boot", "status" => "not_run"},
      %{"id" => "WLB-C03:thermal-binary", "status" => "pass"},
      %{"id" => "WLB-C10:loopback-reconnect", "status" => "pass"}
    ]
  end
end
