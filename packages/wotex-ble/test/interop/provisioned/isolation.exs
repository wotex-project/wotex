defmodule Wotex.BLE.Check.Provisioned.Isolation do
  @moduledoc false

  @root "/opt/ble"
  @directories ~w(/ /opt /etc /usr /usr/lib /usr/lib/aarch64-linux-gnu)
  @families ~w(/lib /usr/lib /etc/ld.so /opt/ble)

  @spec check!() :: :ok
  def check! do
    {:unix, :linux} = :os.type()
    ~c"aarch64-unknown-linux-gnu" = :erlang.system_info(:system_architecture)
    :ok = mounts!()
    status!("/proc/self")
    memory = String.to_integer(String.trim(File.read!("/sys/fs/cgroup/memory.max")))
    true = memory in 1..1_073_741_824
    ["lo"] = interfaces()
    {:error, :enoent} = File.lstat("/etc/ld.so.preload")
    false = Enum.any?(Map.keys(System.get_env()), &String.starts_with?(&1, ["LD_", "GLIBC_"]))
    for path <- @directories, do: immutable_directory!(path)
    :ok
  end

  @spec status!(Path.t()) :: [String.t()]
  def status!(process) do
    lines = File.read!(Path.join(process, "status")) |> String.split("\n")

    for field <- ~w(Uid Gid) do
      true = "#{field}:\t65534\t65534\t65534\t65534" in lines
    end

    for field <- ~w(CapInh CapPrm CapEff CapBnd CapAmb) do
      true = "#{field}:\t0000000000000000" in lines
    end

    true = "NoNewPrivs:\t1" in lines
    true = "Seccomp:\t2" in lines
    lines
  end

  defp immutable_directory!(path) do
    %{type: :directory, uid: 0, gid: 0, mode: mode} = File.lstat!(path)
    0 = Bitwise.band(mode, 0o022)
  end

  defp interfaces do
    for line <- File.stream!("/proc/self/net/dev"),
        [interface, _] <- [String.split(line, ":", parts: 2)],
        do: String.trim(interface)
  end

  # Reject stacked mounts as well as overlaid files and directories.
  defp mounts! do
    mounts =
      for line <- File.stream!("/proc/self/mountinfo"),
          [_, _, _, _, path, options | _] = String.split(line),
          path in @directories or String.starts_with?(path, @families) do
        true = "ro" in String.split(options, ",")
        path
      end

    ["/", @root] = Enum.sort(mounts)
    :ok
  end
end
