defmodule Wotex.Lab.Check.NervesFirmware do
  @moduledoc false

  alias Wotex.Lab.Check.{FirmwareRuntime, GuestConsole}
  alias Wotex.Lab.Evidence.Digest

  @targets %{
    "rpi5" => {"2.1.2", "aarch64", "gnu"},
    "rpi3" => {"2.1.2", "arm", "gnueabihf"},
    "rpi4" => {"2.1.2", "arm", "gnu"},
    "qemu_aarch64" => {"0.4.2", "arm", "gnu"}
  }
  @mib 1_048_576

  @doc "Inspects one locally built image without running it or applying it to media."
  @spec run!(String.t(), Path.t(), Path.t()) :: map()
  def run!(target, firmware, workspace) do
    inspect_image!(target, firmware, workspace, nil, &Function.identity/1)
  end

  @doc "Pins a private firmware copy before inspection and keeps its root available to the guest."
  @spec with_root!(String.t(), Path.t(), Path.t(), String.t(), (map() -> map())) :: map()
  def with_root!(target, firmware, workspace, expected, fun) do
    if not (is_binary(expected) and byte_size(expected) == 64 and
              Regex.match?(~r/\A[0-9a-f]{64}\z/, expected)) do
      raise "expected a lowercase firmware SHA-256"
    end

    inspect_image!(target, firmware, workspace, "sha256:" <> expected, fun)
  end

  defp inspect_image!(target, firmware, workspace, expected, fun) do
    Map.has_key?(@targets, target) || raise "unknown firmware target"
    Path.type(workspace) == :absolute || raise "expected an absolute firmware workspace"
    check_image!(firmware)
    File.mkdir!(workspace)

    try do
      File.chmod!(workspace, 0o700)
      image = Path.join(workspace, "lab.fw")
      File.cp!(firmware, image)
      check_image!(image)
      digest = Digest.file!(image)
      (is_nil(expected) or digest == expected) || raise "wrong firmware digest"
      fun.(inspect_copy!(target, workspace, digest))
    after
      File.rm_rf!(workspace)
    end
  end

  defp check_image!(path) do
    with :absolute <- Path.type(path),
         {:ok, %{type: :regular, size: size}} when size > 0 and size <= 256 * @mib <-
           File.lstat(path) do
      :ok
    else
      _ -> raise "expected a bounded local firmware archive at an absolute path"
    end
  end

  defp inspect_copy!(target, workspace, digest) do
    GuestConsole.command!(workspace, "fwup", ~w(--verify -i lab.fw))
    metadata = GuestConsole.command!(workspace, "fwup", ~w(--metadata -i lab.fw))
    check_metadata!(target, metadata)

    # Never extract archive paths. Select one resource and copy its bytes
    # directly into a new file under our own private directory.
    capture!(workspace, "unzip", ~w(-p lab.fw data/rootfs.img), "rootfs.img", 128)
    release = squashfs!(workspace, ~w(-cat rootfs.img etc/os-release))
    check_system!(target, release)
    listing = squashfs!(workspace, ~w(-l rootfs.img srv/erlang))
    runtime = runtime_path!(listing)
    capture!(workspace, "unsquashfs", ["-cat", "rootfs.img", runtime], "beam.smp", 32)

    {version, _, abi} = Map.fetch!(@targets, target)
    beam = Path.join(workspace, "beam.smp")
    FirmwareRuntime.check!(File.read!(beam), abi)

    %{
      target: target,
      system: "nerves_system_#{target}",
      version: version,
      abi: abi,
      firmware: digest,
      runtime: Digest.file!(beam),
      integrity: "verified",
      signer_trust: "not-run",
      hardware: "not-run"
    }
  end

  defp capture!(dir, tool, args, name, mib),
    do: GuestConsole.capture!(dir, tool, args, name, mib * @mib)

  defp squashfs!(dir, args), do: GuestConsole.command!(dir, "unsquashfs", args)

  @doc "Requires a unique runtime under the versioned ERTS directory."
  @spec runtime_path!(binary()) :: String.t()
  def runtime_path!(listing) do
    with ["squashfs-root/" <> path] <-
           Enum.filter(String.split(listing, "\n"), &String.ends_with?(&1, "/bin/beam.smp")),
         true <- Regex.match?(~r"\Asrv/erlang/erts-[0-9]+(?:\.[0-9]+){1,4}/bin/beam\.smp\z", path) do
      path
    else
      _ -> raise "expected a single packaged firmware runtime"
    end
  end

  @doc "Checks the fwup product, version, platform and system-supplied architecture label."
  @spec check_metadata!(String.t(), binary()) :: :ok
  def check_metadata!(target, metadata) do
    {_, architecture, _} = Map.fetch!(@targets, target)

    fields!(metadata, [
      {"meta-product", "wotex_lab_nerves"},
      {"meta-version", "0.1.0"},
      {"meta-platform", target},
      {"meta-architecture", architecture}
    ])
  end

  @doc "Matches the system inside the root filesystem to the selected Nerves lock."
  @spec check_system!(String.t(), binary()) :: :ok
  def check_system!(target, release) do
    {version, _, _} = Map.fetch!(@targets, target)

    fields!(release, [
      {"ID", "nerves"},
      {"NERVES_SYSTEM_BR_VERSION", "1.34.4"},
      {"NERVES_SYSTEM_NAME", "nerves_system_#{target}"},
      {"NERVES_SYSTEM_VERSION", version}
    ])
  end

  defp fields!(data, expectations) do
    lines = String.split(data, "\n")

    Enum.each(expectations, fn {name, expected} ->
      prefix = name <> "="
      matches = Enum.filter(lines, &String.starts_with?(&1, prefix))
      matches == [prefix <> expected] || raise "unexpected firmware field #{name}"
    end)
  end
end
