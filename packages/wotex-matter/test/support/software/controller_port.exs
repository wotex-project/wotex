defmodule Wotex.Matter.SoftwareControllerPort do
  @moduledoc false

  import ExUnit.Assertions

  # The private Linux profile runs the peers and controllers in one namespace.
  # A reusable UDP socket can share an automatically assigned port with mDNS.
  @spec available!(pos_integer()) :: :ok
  def available!(port) do
    [low, high] =
      "/proc/sys/net/ipv4/ip_local_port_range"
      |> File.read!()
      |> String.split()
      |> Enum.map(&String.to_integer/1)

    refute port in low..high
    assert sockets(port) == []
    :ok
  end

  @spec bound!(pos_integer(), pos_integer()) :: :ok
  def bound!(port, child) do
    owned =
      for file <- Path.wildcard("/proc/#{child}/fd/*"),
          {:ok, link} <- [File.read_link(file)],
          into: MapSet.new(),
          do: link

    assert [{"udp", ipv4}, {"udp6", ipv6}] = sockets(port)
    assert ipv4 != ipv6
    for inode <- [ipv4, ipv6], do: assert(MapSet.member?(owned, "socket:[#{inode}]"))
    :ok
  end

  defp sockets(port) do
    for family <- ["udp", "udp6"],
        line <- File.stream!("/proc/net/" <> family) |> Stream.drop(1),
        [_, local, _, _, _, _, _, _, _, inode | _] = String.split(line),
        [_, hexadecimal] = String.split(local, ":"),
        String.to_integer(hexadecimal, 16) == port,
        do: {family, inode}
  end
end
