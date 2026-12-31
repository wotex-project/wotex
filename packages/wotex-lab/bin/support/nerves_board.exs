defmodule Wotex.Lab.Check.NervesBoard do
  @moduledoc false

  alias Wotex.Lab.Check.{GuestConsole, NervesFirmware, NervesGuest}
  alias Wotex.Lab.Evidence.Digest

  # Linux Image in nerves_system_qemu_aarch64-portable-0.4.2-31CF801.
  @kernel "sha256:33f2d8aa71b67cec15c8445d8144fd92564caf62bfea679a66fa61ca04a45d1c"
  @aarch64 "aarch64-buildroot-linux-gnu"
  @boards %{
    "rpi5" => {"cortex-a76", 8, @aarch64},
    "rpi3" => {"cortex-a53", 4, "arm-buildroot-linux-gnueabihf"},
    "rpi4" => {"cortex-a72", 8, @aarch64}
  }
  @smoke "/srv/erlang/lib/wotex_lab_nerves-0.1.0/ebin/Elixir.WotexLabNerves.Smoke.beam"
  @mounts [
    "/dev/root / squashfs ro,relatime,errors=continue 0 0",
    "tmpfs /root tmpfs rw,nodev,relatime,size=32768k,mode=700 0 0"
  ]

  @doc "Executes one trusted board build under a separate virtual kernel."
  @spec run!(String.t(), Path.t(), String.t(), Path.t(), Path.t()) :: map()
  def run!(target, firmware, expected, kernel, workspace) do
    Map.has_key?(@boards, target) || raise "expected a supported board target"
    check_kernel_file!(kernel)

    NervesFirmware.with_root!(target, firmware, workspace, expected, fn image ->
      copy_kernel!(kernel, workspace)
      boot!(workspace, image)
    end)
  end

  defp check_kernel_file!(path) do
    with :absolute <- Path.type(path),
         {:ok, %{type: :regular, size: size}} when size in 1..33_554_432 <- File.lstat(path) do
      :ok
    else
      _ -> raise "expected a bounded local kernel at an absolute path"
    end
  end

  defp copy_kernel!(kernel, workspace) do
    copy = Path.join(workspace, "Image")
    File.cp!(kernel, copy)
    check_kernel_file!(copy)
    Digest.file!(copy) == @kernel || raise "wrong virtual kernel"
  end

  defp boot!(workspace, image) do
    root = Path.join(workspace, "rootfs.img")
    File.chmod!(root, 0o400)
    digest = Digest.file!(root)
    commands = [identity_command() | NervesGuest.smoke_commands()]
    replies = GuestConsole.observe!(workspace, arguments(image.target), commands)

    Digest.file!(root) == digest || raise "firmware root changed"
    verify!(image, replies) |> Map.put(:rootfs, digest)
  end

  @doc "Builds an offline virtual machine with no writable drive or host device."
  @spec arguments(String.t()) :: [String.t()]
  def arguments(target) do
    {cpu, _, _} = Map.fetch!(@boards, target)

    # erlinit normally uses the board display and tries to mount an SD
    # partition. Override the terminal and supply volatile data storage.
    cmdline =
      "console=ttyAMA0,115200 root=/dev/vda rootfstype=squashfs ro rootwait " <>
        "-- -c ttyAMA0 -m tmpfs:/root:tmpfs:nodev:size=32m,mode=700"

    ~w(-no-user-config -nodefaults -machine virt,accel=tcg -cpu #{cpu} -smp 1 -m 384M
        -kernel Image -nic none -global virtio-mmio.force-legacy=false
        -drive if=none,file=rootfs.img,format=raw,readonly=on,id=vdisk
        -device virtio-blk-device,drive=vdisk,bus=virtio-mmio-bus.0
        -display none -serial mon:stdio -no-reboot) ++ ["-append", cmdline]
  end

  # Keep the marker split in the IEx echo. Read the actual running binary
  # and loaded code path independently of the archive and Mix.target().
  defp identity_command do
    ~S"""
    m = File.read!("/proc/mounts") |> String.split("\n")
      |> Enum.filter(&String.contains?(&1, [" / ", " /root "]));
    {:ok, id} = Wotex.JSON.encode([Wotex.Lab.Evidence.Digest.file!("/proc/self/exe"),
      :erlang.system_info(:wordsize), to_string(:erlang.system_info(:system_architecture)),
      to_string(:code.which(WotexLabNerves.Smoke)), m]);
    IO.puts(["WO", "TEX0>", id])
    """
    |> String.replace("\n", " ")
  end

  @doc "Requires agreement between the live runtime and both application reports."
  @spec verify!(map(), [binary()], Path.t()) :: map()
  def verify!(image, replies, host \\ Path.expand("../../hosts/nerves", __DIR__))

  def verify!(image, [identity | smoke], host) do
    {cpu, _, platform} = Map.fetch!(@boards, image.target)
    check_identity!(image.target, image.runtime, identity)
    observations = NervesGuest.observations!(smoke, image.target, host)
    [first, _] = observations

    case first["toolchain"] do
      %{"platform" => ^platform, "backend" => "Nx.BinaryBackend"} ->
        Map.merge(image, %{
          kernel: @kernel,
          cpu: cpu,
          execution: "qemu-virt",
          observations: observations
        })

      _ ->
        raise "wrong guest toolchain"
    end
  end

  def verify!(_, _, _), do: raise("missing guest runtime identity")

  @doc "Matches the console response to the expected executable, ABI and mounts."
  @spec check_identity!(String.t(), String.t(), binary()) :: :ok
  def check_identity!(target, runtime, console) do
    {_, word_size, platform} = Map.fetch!(@boards, target)
    {:ok, expected} = Wotex.JSON.encode([runtime, word_size, platform, @smoke, @mounts])
    NervesGuest.payload!(console, 0) == expected || raise "wrong guest runtime"
    :ok
  end
end
