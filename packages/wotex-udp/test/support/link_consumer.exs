defmodule WotexUDPLinkConsumerTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.UDP
  alias Wotex.UDP.{Config, Endpoint, Error}

  @local4 {192, 0, 2, 10}
  @local6 {0x2001, 0xDB8, 1, 0, 0, 0, 0, 0x10}
  @peer4 {192, 0, 2, 11}
  @peer6 {0x2001, 0xDB8, 1, 0, 0, 0, 0, 0x11}
  @timeout 2_000

  setup do
    # Require the dedicated dual-stack fixture before sending any traffic.
    assert :os.type() == {:unix, :linux}
    assert File.read!("/proc/self/status") =~ ~r/^CapEff:\s+0+$/m
    {:ok, names} = :net.if_names()
    assert Enum.sort(Enum.map(names, &elem(&1, 1))) == [~c"eth0", ~c"lo"]

    [%{"addr_info" => addresses}] = ip(~w(addr show dev eth0))

    assert Enum.sort(for %{"scope" => "global", "local" => addr} <- addresses, do: addr) ==
             ["192.0.2.10", "2001:db8:1::10"]

    assert routes("-4") == ["192.0.2.0/24"]
    assert routes("-6") in [["2001:db8:1::/64"], ["2001:db8:1::/64", "fe80::/64"]]
    :ok
  end

  test "IPv4 unicast preserves exact, empty and oversized boundaries across a link" do
    {:ok, endpoint} = Endpoint.unicast(@peer4, 49_191)
    exchange(1, @local4, endpoint, @peer4, [])
  end

  test "IPv6 unicast preserves exact, empty and oversized boundaries across a link" do
    {:ok, endpoint} = Endpoint.unicast(@peer6, 49_191)
    exchange(2, @local6, endpoint, @peer6, [])
  end

  test "only an explicitly admitted owner can send the IPv4 broadcast" do
    {:ok, endpoint} = Endpoint.broadcast({192, 0, 2, 255}, 49_192)
    denied(@local4, endpoint, :broadcast_disabled)

    exchange(3, @local4, endpoint, @peer4,
      broadcast: true,
      multicast: true,
      multicast_interface: @local4
    )
  end

  test "IPv4 multicast uses the configured link after explicit admission" do
    {:ok, endpoint} = Endpoint.multicast({239, 253, 0, 9}, 49_193)
    denied(@local4, endpoint, :multicast_disabled)

    exchange(4, @local4, endpoint, @peer4,
      broadcast: true,
      multicast: true,
      multicast_interface: @local4
    )
  end

  test "IPv6 multicast uses the configured link and group scope after explicit admission" do
    {:ok, index} = :net.if_name2index(~c"eth0")
    {:ok, endpoint} = Endpoint.multicast({0xFF02, 0, 0, 0, 0, 0, 0, 0x109}, 49_193, scope_id: index)
    denied(@local6, endpoint, :multicast_disabled)
    exchange(5, @local6, endpoint, @peer6, multicast: true, multicast_interface: index)
  end

  defp denied(local, destination, kind) do
    with_owner(local, [], fn handle ->
      assert {:error, %Error{kind: ^kind}} = UDP.send(handle, destination, <<0>>, @timeout)
      assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
    end)
  end

  defp exchange(id, local, destination, peer, options) do
    {:ok, source} = Endpoint.unicast(peer, 49_191)
    tail = for byte <- 0..59, into: <<>>, do: <<byte>>
    request = <<"WTU", id, tail::binary>>
    reply = <<0xFF, id, 0, 1, tail::binary>>

    with_owner(local, options, fn handle ->
      assert :ok = UDP.send(handle, destination, request, @timeout)
      check_group_limit(id, handle, destination)
      assert {:ok, %{source: ^source, data: ^reply}} = UDP.recv(handle, @timeout)
      assert {:ok, %{source: ^source, data: <<>>}} = UDP.recv(handle, @timeout)

      assert {:error, %Error{kind: :datagram_too_large, operation: :datagram, reason: nil}} =
               UDP.recv_batch(handle, 1, @timeout)

      assert {:ok, %{source: ^source, data: <<^id>>}} = UDP.recv(handle, @timeout)
      assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
    end)
  end

  defp check_group_limit(id, _, _) when id in [1, 2], do: :ok

  defp check_group_limit(id, handle, destination) do
    {:ok, blocked} =
      case id do
        3 -> Endpoint.multicast({239, 253, 0, 9}, 49_193)
        4 -> Endpoint.broadcast({192, 0, 2, 255}, 49_192)
        5 -> {:ok, destination}
      end

    assert {:error, %Error{kind: :overload, operation: :send, reason: nil}} =
             UDP.send(handle, blocked, <<>>, @timeout)
  end

  defp with_owner(address, options, run) do
    {:ok, local} = Endpoint.bind(address, 49_190)

    {:ok, config} =
      Config.new([local: local, max_datagram_bytes: 64, max_group_sends_per_second: 1] ++ options)

    assert {:ok, handle} = UDP.open(config)

    try do
      assert {:ok, %{address: ^address, port: 49_190}} = UDP.local(handle)
      run.(handle)
    after
      assert :ok = UDP.close(handle)
    end
  end

  defp routes(family) do
    ip([family, "route"])
    |> Enum.map(fn %{"dev" => "eth0", "dst" => dst} = entry ->
      refute Map.has_key?(entry, "gateway")
      dst
    end)
    |> Enum.sort()
  end

  defp ip(args) do
    env = Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
    {result, 0} = System.cmd("ip", ["-j" | args], env: env)
    :json.decode(result)
  end
end
