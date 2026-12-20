defmodule WotexUDPInterfaceConsumerTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.UDP
  alias Wotex.UDP.{Config, Endpoint, Error}

  @primary {192, 0, 2, 1}
  @other {198, 51, 100, 1}
  @limit 5_000

  setup do
    # This file is copied only into the explicit isolated Linux consumer.
    # Touch only links this test creates. Never remove an existing device.
    assert :os.type() == {:unix, :linux}
    assert {:ok, [{_, ~c"lo"}]} = :net.if_names()
    assert System.find_executable("ip")
    :ok
  end

  for {family, change} <- [
        inet: :down,
        inet: :delete,
        inet: :remove_address,
        inet6: :down,
        inet6: :delete
      ] do
    test "#{family} #{change} retires the original owner before any queued send" do
      with_links(fn -> check(unquote(family), unquote(change)) end)
    end
  end

  for family <- [:inet, :inet6],
      binding <- [:wildcard, :group],
      mode <- [:enabled, :disabled, :queued_before_leave] do
    test "#{family} #{binding} receive memberships with multicast #{mode}" do
      with_links(fn ->
        check_membership(unquote(family), unquote(binding), unquote(mode))
      end)
    end
  end

  test "IPv6 wildcard does not inherit IPv4 memberships" do
    with_links(fn -> check_membership(:inet, :ipv6, :disabled) end)
  end

  test "IPv6 wildcard reads preserve unicast boundaries, deadlines and cancellation" do
    loopback = {0, 0, 0, 0, 0, 0, 0, 1}
    {:ok, local} = Endpoint.bind({0, 0, 0, 0, 0, 0, 0, 0}, 0)
    {:ok, config} = Config.new(local: local, max_datagram_bytes: 64)
    {:ok, peer} = :gen_udp.open(0, [:inet6, :binary, active: false, ip: loopback])
    {:ok, {_, sender}} = :inet.sockname(peer)
    {:ok, handle} = UDP.open(config)

    try do
      {:ok, %{port: port}} = UDP.local(handle)
      assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 10)
      batch = pending(fn -> UDP.recv_batch(handle, 2, @limit) end)
      full = :binary.copy(<<0, 255>>, 32)
      :ok = :gen_udp.send(peer, loopback, port, <<>>)
      :ok = :gen_udp.send(peer, loopback, port, full)

      assert {:ok,
              [
                %{data: <<>>, source: %{address: ^loopback, port: ^sender}},
                %{data: ^full, source: %{address: ^loopback, port: ^sender}}
              ]} =
               Task.await(batch, @limit)

      for size <- [65, 4096] do
        :ok = :gen_udp.send(peer, loopback, port, <<0>>)
        :ok = :gen_udp.send(peer, loopback, port, :binary.copy(<<42>>, size))
        :ok = :gen_udp.send(peer, loopback, port, <<255>>)

        assert {:error, %Error{kind: :datagram_too_large}} = UDP.recv_batch(handle, 2, 500)
        assert {:ok, %{data: <<255>>}} = UDP.recv(handle, 0)
        assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
      end

      reader = pending(fn -> UDP.recv(handle, @limit) end)
      assert :ok = UDP.close(handle)
      assert {:error, %Error{kind: :closed}} = Task.await(reader, @limit)
    after
      UDP.close(handle)
      :gen_udp.close(peer)
    end
  end

  defp with_links(run) do
    with_link("wtx1", "198.51.100.1/24", "fe80::2/64", fn ->
      with_link("wtx0", "192.0.2.1/24", "fe80::1/64", run)
    end)

    assert {:ok, [{_, ~c"lo"}]} = :net.if_names()
  end

  defp with_peer(family, {any, address, first, other, _, _}, run) do
    {:ok, peer} = :gen_udp.open(0, [family, :binary, active: false, ip: any])

    try do
      # Keep the independent peer on both links, including while the owner
      # has no memberships. Set the repeated option in separate calls.
      :ok = :inet.setopts(peer, add_membership: {address, first})
      :ok = :inet.setopts(peer, add_membership: {address, other})
      :ok = :inet.setopts(peer, mode: :binary)
      assert {:ok, [mode: :binary]} = :inet.getopts(peer, [:mode])
      {:ok, {_, port}} = :inet.sockname(peer)
      run.(peer, port)
    after
      :gen_udp.close(peer)
    end
  end

  defp check_membership(family, binding, mode) do
    {any, address, first, other, source, replacement} = routes = routes(family)

    {:ok, local} =
      case binding do
        :wildcard -> Endpoint.bind(any, 0)
        :group -> Endpoint.bind(address, 0, scope_id: scope(family, first))
        :ipv6 -> Endpoint.bind({0, 0, 0, 0, 0, 0, 0, 0}, 0)
      end

    options = if mode == :disabled, do: [], else: [multicast: true, multicast_interface: first]
    {:ok, selected} = Config.new([local: local] ++ options)

    with_peer(family, routes, fn peer, peer_port ->
      assert {:ok, handle} = UDP.open(selected)

      try do
        assert {:ok, %{port: port}} = UDP.local(handle)
        refute port == peer_port
        group = destination(family, address, port, first)
        target = {handle, peer, group, peer_port}
        first_link = {first, source}
        other_link = {other, replacement}

        deliver_group(target, first_link, 1, :absent)

        cond do
          mode == :queued_before_leave ->
            queued_before_leave(target, first_link, binding)

          mode == :enabled ->
            assert :ok = UDP.join(handle, group, first)
            deliver_group(target, first_link, 2, :present)
            deliver_group(target, other_link, 3, :wrong_interface)
            assert :ok = UDP.leave(handle, group, first)
            deliver_group(target, first_link, 4, :absent)
            assert :ok = UDP.join(handle, group, first)
            deliver_group(target, first_link, 5, :present)

            if binding == :wildcard do
              alternate = destination(family, address, port, other)
              assert :ok = UDP.join(handle, alternate, other)
              deliver_group(target, other_link, 6, :present)
              assert :ok = UDP.leave(handle, group, first)
              deliver_group(target, first_link, 7, :wrong_interface)
              deliver_group(target, other_link, 8, :present)
            end

          true ->
            unless binding == :ipv6 do
              assert {:error, %Error{kind: :multicast_disabled}} = UDP.join(handle, group, first)
            end

            deliver_group(target, other_link, 9, :absent)
        end
      after
        assert :ok = UDP.close(handle)
      end
    end)
  end

  defp queued_before_leave({handle, _, group, _} = target, {interface, _} = link, binding) do
    assert :ok = UDP.join(handle, group, interface)
    deliver_group(target, link, 10, :present)

    if binding == :wildcard, do: queue_unicast(group)
    deliver_group(target, link, 11, :queued)
    assert :ok = UDP.leave(handle, group, interface)

    result =
      if binding == :wildcard, do: UDP.recv_batch(handle, 2, 500), else: UDP.recv(handle, 500)

    assert {:error, %Error{kind: :membership_mismatch, operation: :recv, reason: nil}} = result
    assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
    assert :ok = UDP.join(handle, group, interface)
    deliver_group(target, link, 12, :present)
  end

  defp queue_unicast(group) do
    address = if group.family == :inet, do: {127, 0, 0, 1}, else: {0, 0, 0, 0, 0, 0, 0, 1}
    {:ok, peer} = :gen_udp.open(0, [group.family, :binary, active: false, ip: address])

    try do
      :ok = :gen_udp.send(peer, address, group.port, <<0, 254>>)
    after
      :gen_udp.close(peer)
    end
  end

  defp deliver_group({handle, peer, group, port}, {interface, source}, seq, expected) do
    bytes = <<0, seq, 255>>
    {:ok, sender} = :socket.open(group.family, :dgram, :udp)

    try do
      level = if group.family == :inet, do: :ip, else: :ipv6
      :ok = :socket.setopt(sender, level, :multicast_if, interface)
      :ok = :socket.setopt(sender, level, :multicast_loop, true)
      target = address(group, interface)
      :ok = :socket.sendto(sender, bytes, %{target | port: port})
      {:ok, %{port: sent}} = :socket.sockname(sender)
      assert {:ok, {^source, ^sent, ^bytes}} = :gen_udp.recv(peer, 0, 500)
      :ok = :socket.sendto(sender, bytes, target)
      index = scope(group.family, interface)

      case expected do
        :queued ->
          :ok

        :present ->
          assert {:ok, %{source: sender, data: ^bytes}} = UDP.recv(handle, 500)
          assert %{address: ^source, port: ^sent, scope_id: ^index} = sender

        :wrong_interface when group.family == :inet6 ->
          # A kernel may discard this before the owner can observe it.
          assert {:error, %Error{kind: kind, operation: :recv}} = UDP.recv(handle, 30)
          assert kind in [:timeout, :membership_mismatch]

        _ ->
          assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 30)
      end

      unless expected == :queued do
        assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
      end
    after
      :ok = :socket.close(sender)
    end
  end

  defp scope(:inet6, interface), do: interface
  defp scope(:inet, _), do: 0

  defp address(%{family: :inet6, address: address, port: port}, index),
    do: %{family: :inet6, addr: address, scope_id: index, port: port}

  defp address(group, _), do: %{family: :inet, addr: group.address, port: group.port}

  defp with_link(name, address, link_local, run) do
    ip(["link", "add", name, "type", "dummy"])

    try do
      # Both dummy devices are private to this namespace. Assign distinct,
      # immediately usable IPv6 sources before the first peer send.
      ip(["link", "set", name, "addrgenmode", "none"])
      ip(["addr", "add", address, "dev", name])
      ip(["-6", "addr", "add", link_local, "dev", name, "nodad"])
      ip(["link", "set", name, "up"])
      run.()
    after
      if match?({:ok, _}, :net.if_name2index(String.to_charlist(name))) do
        ip(["link", "del", name])
      end
    end
  end

  defp ip(args) do
    env = Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
    assert {_, 0} = System.cmd("ip", args, env: env, stderr_to_stdout: true)
  end

  defp check(family, change) do
    {any, address, first, other, source, replacement} = routes = routes(family)

    with_peer(family, routes, fn peer, port ->
      group = destination(family, address, port, first)
      alternate = destination(family, address, port, other)
      config = config(any, 0, first)
      {:ok, supervisor} = Supervisor.start_link([UDP.child_spec(config)], strategy: :one_for_one)

      try do
        [{_, owner, _, _}] = Supervisor.which_children(supervisor)
        {:ok, handle} = UDP.handle(owner)
        {:ok, local} = UDP.local(handle)
        assert :ok = UDP.join(handle, group, first)
        assert :ok = UDP.send(handle, group, <<0, 255, 1>>, @limit)
        assert {:ok, {^source, sender, <<0, 255, 1>>}} = :gen_udp.recv(peer, 0, 500)
        assert sender == local.port

        disrupt(change)
        lose_route(owner, handle, group)
        assert {:error, %Error{kind: :owner_lost}} = UDP.local(handle)
        assert eventually(fn -> Supervisor.which_children(supervisor) == [] end)
        assert {:error, :timeout} = :gen_udp.recv(peer, 0, 20)
        verify_replacement(any, sender, other, alternate, handle, peer, replacement)
      after
        Supervisor.stop(supervisor)
      end
    end)
  end

  defp routes(:inet) do
    ip(~w(route add 239.253.0.1/32 dev wtx1))
    {{0, 0, 0, 0}, {239, 253, 0, 1}, @primary, @other, @primary, @other}
  end

  defp routes(:inet6) do
    {:ok, first} = :net.if_name2index(~c"wtx0")
    {:ok, other} = :net.if_name2index(~c"wtx1")
    {:ok, interfaces} = :inet.getifaddrs()

    source = fn name ->
      {_, attrs} = List.keyfind(interfaces, name, 0)
      [addr] = for {:addr, addr} <- attrs, tuple_size(addr) == 8, do: addr
      addr
    end

    {{0, 0, 0, 0, 0, 0, 0, 0}, {0xFF02, 0, 0, 0, 0, 0, 0, 9}, first, other, source.(~c"wtx0"),
     source.(~c"wtx1")}
  end

  defp config(any, port, interface) do
    {:ok, local} = Endpoint.bind(any, port)

    {:ok, config} =
      Config.new(
        local: local,
        multicast: true,
        multicast_interface: interface,
        max_pending_calls: 2,
        max_timeout_ms: @limit
      )

    config
  end

  defp destination(family, address, port, interface) do
    scope = if family == :inet6, do: interface, else: 0
    {:ok, group} = Endpoint.multicast(address, port, scope_id: scope)
    group
  end

  defp disrupt(:down), do: ip(~w(link set wtx0 down))
  defp disrupt(:delete), do: ip(~w(link del wtx0))
  defp disrupt(:remove_address), do: ip(~w(addr del 192.0.2.1/24 dev wtx0))

  defp lose_route(owner, handle, group) do
    # An independent loopback peer would observe a queued unicast if the
    # original owner kept dispatching after the failed multicast.
    {:ok, observer} = :gen_udp.open(0, [group.family, :binary, active: false])

    try do
      {:ok, {_, port}} = :inet.sockname(observer)
      loopback = if group.family == :inet, do: {127, 0, 0, 1}, else: {0, 0, 0, 0, 0, 0, 0, 1}
      {:ok, local} = Endpoint.unicast(loopback, port)
      :ok = :sys.suspend(owner)

      {failed, queued} =
        try do
          failed = pending(fn -> UDP.send(handle, group, <<0, 255, 2>>, @limit) end)
          queued = pending(fn -> UDP.send(handle, local, <<0, 255, 3>>, @limit) end)
          assert {:error, %Error{kind: :overload}} = UDP.recv(handle, 0)
          {failed, queued}
        after
          :ok = :sys.resume(owner)
        end

      assert {:error, %Error{kind: :socket, operation: :send, reason: reason}} =
               Task.await(failed, @limit)

      assert reason in [:enetunreach, :eaddrnotavail, :enetdown, :enodev, :enxio]
      alive = Process.alive?(owner)
      result = Task.await(queued, @limit)
      observed = :gen_udp.recv(observer, 0, 20)

      assert {false, {:error, %Error{kind: :closed}}, {:error, :timeout}} =
               {alive, result, observed}
    after
      :gen_udp.close(observer)
    end
  end

  defp pending(run) do
    caller = self()

    job =
      Task.async(fn ->
        send(caller, {:started, self()})
        run.()
      end)

    pid = job.pid
    assert_receive {:started, ^pid}, 500

    assert eventually(fn -> Process.info(pid, :status) == {:status, :waiting} end)

    job
  end

  defp eventually(check) do
    Enum.any?(1..200, fn _ ->
      Process.sleep(1)
      check.()
    end)
  end

  defp verify_replacement(any, port, interface, group, old, peer, source) do
    assert {:ok, fresh} = UDP.open(config(any, port, interface))

    try do
      assert {:error, %Error{kind: :owner_lost}} = UDP.send(old, group, <<0, 255, 4>>, 0)
      assert :ok = UDP.join(fresh, group, interface)
      assert :ok = UDP.send(fresh, group, <<0, 255, 5>>, 0)
      assert {:ok, {^source, ^port, <<0, 255, 5>>}} = :gen_udp.recv(peer, 0, 500)
      assert :ok = UDP.leave(fresh, group, interface)
      assert {:error, :timeout} = :gen_udp.recv(peer, 0, 20)
    after
      assert :ok = UDP.close(fresh)
    end
  end
end
