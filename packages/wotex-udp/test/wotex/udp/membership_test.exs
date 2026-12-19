defmodule Wotex.UDP.MembershipTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.UDP.{Backend, Config, Endpoint, Error, Membership}

  @group {0xFF02, 0, 0, 0, 0, 0, 0, 17}
  @other {0xFF02, 0, 0, 0, 0, 0, 0, 18}
  @loopback {0, 0, 0, 0, 0, 0, 0, 1}
  @source %{family: :inet6, addr: @loopback, port: 4040}
  @key %{multiaddr: @group, interface: 7}

  test "only Linux wildcard and group binds request the family-specific options" do
    for {address, mode} <- [
          {{0, 0, 0, 0}, :linux_ipv4},
          {{224, 0, 0, 1}, :linux_ipv4},
          {{239, 255, 254, 1}, :linux_ipv4},
          {{127, 0, 0, 1}, :default},
          {{0, 0, 0, 0, 0, 0, 0, 0}, :linux_ipv6},
          {{0xFF0E, 0, 0, 0, 0, 0, 0, 5}, :linux_ipv6},
          {@loopback, :default}
        ] do
      {:ok, local} = Endpoint.bind(address, 0)
      assert Membership.mode({:unix, :linux}, local) == mode
      assert Membership.mode({:unix, :darwin}, local) == :default
      assert Membership.mode({:win32, :nt}, local) == :default
    end

    for mode <- [:default, :linux_ipv4] do
      assert {:ok, nil} = Membership.new(mode)
      assert :ok = Membership.owned(nil)
      assert :ok = Membership.close(nil)
    end
  end

  test "a receive group must be valid even when it names a real multicast address" do
    {:ok, group} = Endpoint.multicast(@group, 4040, scope_id: 7)
    assert Endpoint.valid?(group)

    for invalid <- [
          %{group | kind: :broadcast},
          %{group | kind: :unicast},
          %{group | kind: :unknown},
          %{group | scope_id: 0},
          %{group | family: :inet}
        ] do
      refute Endpoint.valid?(invalid)
    end
  end

  test "admission follows successful changes on one socket and ignores the untrusted source" do
    {:ok, table} = Membership.new(:linux_ipv6)
    {:ok, separate} = Membership.new(:linux_ipv6)
    message = packet(@group, 7)

    assert {:error, :enodev} =
             Membership.change(table, :add_membership, @key, fn -> {:error, :enodev} end)

    assert_mismatch(table, message)
    assert :ok = Membership.change(table, :add_membership, @key, fn -> :ok end)
    assert_mismatch(separate, message)
    assert_mismatch(table, packet(@other, 7))
    assert_mismatch(table, %{packet(@group, 8) | addr: Map.put(@source, :scope_id, 7)})
    assert_mismatch(table, packet({0, 0, 0, 0, 0, 0xFFFF, 0xE000, 2}, 7))
    assert {:ok, {@source, <<0, 255>>}} = Membership.packet(table, packet(@loopback, 11))

    assert {:error, :eaddrnotavail} =
             Membership.change(table, :drop_membership, @key, fn -> {:error, :eaddrnotavail} end)

    assert {:ok, {@source, <<0, 255>>}} = Membership.packet(table, message)
    assert :ok = Membership.change(table, :drop_membership, @key, fn -> :ok end)
    assert_mismatch(table, message)
    assert :ok = Membership.close(table)
    assert {:error, :closed} = Membership.change(table, :add_membership, @key, fn -> flunk() end)
    assert :ok = Membership.close(separate)
  end

  test "partial data and incomplete or ambiguous packet information fail without bytes" do
    {:ok, table} = Membership.new(:linux_ipv6)
    message = packet(@loopback, 7)

    assert {:error, %Error{kind: :datagram_too_large, operation: :datagram, reason: nil}} =
             Membership.packet(table, %{message | flags: [:trunc]})

    for invalid <- [
          %{message | flags: [:ctrunc]},
          %{message | ctrl: []},
          %{message | ctrl: message.ctrl ++ message.ctrl},
          %{message | ctrl: [%{level: :ipv6, type: :pktinfo, data: <<>>}]},
          %{message | iov: [<<1>>, <<2>>]},
          packet(@loopback, 0),
          packet(@loopback, 0x80000000),
          packet({127, 0, 0, 1}, 1)
        ] do
      assert {:error, %Error{kind: :unsupported_feature, operation: :recv, reason: nil}} =
               Membership.packet(table, invalid)
    end
  end

  test "the private membership budget is checked before joining and released on leave" do
    {:ok, table} = Membership.new(:linux_ipv6)

    for index <- 1..256 do
      key = %{@key | interface: index}
      assert :ok = Membership.change(table, :add_membership, key, fn -> :ok end)
    end

    next = %{@key | interface: 257}
    assert {:error, :enobufs} = Membership.change(table, :add_membership, next, fn -> flunk() end)
    assert_mismatch(table, packet(@group, 257))
    assert :ok = Membership.change(table, :drop_membership, @key, fn -> :ok end)
    assert :ok = Membership.change(table, :add_membership, next, fn -> :ok end)
    assert {:ok, _} = Membership.packet(table, packet(@group, 257))

    Task.await(
      Task.async(fn ->
        assert {:error, :eperm} =
                 Membership.change(table, :drop_membership, next, fn -> flunk() end)

        assert {:error, :eperm} = Membership.close(table)
      end)
    )

    assert :ok = Membership.close(table)
    assert :undefined = :ets.info(table)
  end

  test "a receive requiring packet information has no recvfrom fallback" do
    {:ok, local} = Endpoint.bind(@loopback, 0)
    {:ok, config} = Config.new(local: local)
    {:ok, socket} = Backend.open(config)
    {:ok, endpoint} = Backend.local(socket)
    # This loopback socket deliberately has no packet information option.
    {:ok, table} = Membership.new(:linux_ipv6)
    receiver = %{socket | memberships: table}

    try do
      assert {:error, %Error{kind: :timeout}} = Backend.recv(receiver, 0)
      assert :ok = Backend.send(socket, endpoint, <<0, 255>>, 100)

      Task.await(
        Task.async(fn ->
          assert {:error, %Error{kind: :permission}} = Backend.recv(receiver, 0)
          assert {:error, %Error{kind: :permission}} = Backend.close(receiver)
        end)
      )

      assert {:error, %Error{kind: :unsupported_feature, reason: nil}} = Backend.recv(receiver, 500)
      assert {:error, %Error{kind: :timeout}} = Backend.recv(receiver, 0)
    after
      assert :ok = Backend.close(receiver)
    end

    assert :undefined = :ets.info(table)
  end

  defp packet(address, index) do
    info = %{level: :ipv6, type: :pktinfo, value: %{addr: address, ifindex: index}}
    %{addr: @source, ctrl: [info], flags: [], iov: [<<0, 255>>]}
  end

  defp assert_mismatch(table, message) do
    assert {:error, %Error{kind: :membership_mismatch, operation: :recv, reason: nil}} =
             Membership.packet(table, message)
  end
end
