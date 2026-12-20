defmodule Wotex.BLE.Check.Provisioned.Processes do
  @moduledoc false

  alias Wotex.BLE.Check.Provisioned.Isolation

  @root "/opt/ble/output/"
  @guardian @root <> "bin/wotex-ble-guardian"
  @host @root <> "bin/wotex-ble-host"
  @dbus @root <> "lib/libdbus-1.so.3"
  @system "/usr/lib/aarch64-linux-gnu/"
  @base [@system <> "ld-linux-aarch64.so.1", @system <> "libc.so.6"]
  @cxx Enum.map(~w(libgcc_s.so.1 libm.so.6 libstdc++.so.6.0.33), &(@system <> &1))

  @spec observe!(map()) :: map()
  def observe!(prior) do
    [guardian] =
      for port <- Port.list(),
          {:connected, owner} <- [Port.info(port, :connected)],
          Process.alive?(owner),
          Port.info(port, :name) == {:name, String.to_charlist(@guardian)},
          {:os_pid, pid} <- [Port.info(port, :os_pid)],
          not Map.has_key?(prior, pid),
          do: pid

    current = running()
    @guardian = Map.fetch!(current, guardian)
    [host] = for {id, @host} <- current, parent(id) == guardian, do: id
    true = Map.drop(current, [guardian, host]) == prior
    setup = parent(guardian)
    true = File.read!("/proc/#{setup}/comm") == "erl_child_setup\n"
    true = parent(setup) == String.to_integer(System.pid())

    %{
      guardian: inspect!(guardian, [@guardian | @base]),
      host: inspect!(host, [@host, @dbus | @base ++ @cxx])
    }
  end

  @spec running() :: map()
  def running do
    for file <- Path.wildcard("/proc/[0-9]*/exe"),
        {:ok, @root <> _ = program} <- [File.read_link(file)],
        into: %{} do
      [_, _, id, _] = Path.split(file)
      {String.to_integer(id), program}
    end
  end

  @spec retired?(map()) :: boolean()
  def retired?(%{host: %{pid: host}, guardian: %{pid: guardian}}) do
    Enum.all?([host, guardian], &(File.lstat("/proc/#{&1}") == {:error, :enoent}))
  end

  defp parent(pid) do
    [value] = for "PPid:" <> value <- File.stream!("/proc/#{pid}/status"), do: value
    String.to_integer(String.trim(value))
  end

  defp inspect!(pid, expected) do
    directory = "/proc/#{pid}"
    status = Isolation.status!(directory)
    [rss] = for "VmRSS:" <> text <- status, do: text
    [value, "kB"] = String.split(rss)
    memory = String.to_integer(value)
    true = memory > 0
    files = mappings!(directory)
    true = Enum.sort(expected) == files
    %{pid: pid, rss_kib: memory, mappings: files}
  end

  defp mappings!(directory) do
    directory
    |> Path.join("maps")
    |> File.stream!()
    |> Stream.map(&String.split/1)
    |> Enum.flat_map(&mapping!/1)
    |> Enum.uniq()
    |> Enum.sort()
  end

  # Reject deleted files, unlisted file mappings and executable anonymous pages.
  defp mapping!([_, permissions, _, _, "0" | names]) do
    true = names == ["[vdso]"] or not String.contains?(permissions, "x")
    []
  end

  defp mapping!([_, permissions, _, _, inode, "/" <> _ = path]) do
    false = String.contains?(permissions, "wx")
    true = File.lstat!(path).inode == String.to_integer(inode)
    [path]
  end
end
