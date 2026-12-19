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
      with_link("wtx1", "198.51.100.1/24", fn ->
        with_link("wtx0", "192.0.2.1/24", fn ->
          check(unquote(family), unquote(change))
        end)
      end)

      assert {:ok, [{_, ~c"lo"}]} = :net.if_names()
    end
  end

  defp with_link(name, address, run) do
    ip(["link", "add", name, "type", "dummy"])

    try do
      ip(["addr", "add", address, "dev", name])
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
    {any, address, first, other, source, replacement} = routes(family)

    {:ok, peer} =
      :gen_udp.open(0, [
        family,
        :binary,
        active: false,
        ip: any,
        add_membership: {address, first},
        add_membership: {address, other}
      ])

    try do
      :ok = :inet.setopts(peer, mode: :binary)
      assert {:ok, [mode: :binary]} = :inet.getopts(peer, [:mode])
      {:ok, {_, port}} = :inet.sockname(peer)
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
    after
      :gen_udp.close(peer)
    end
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
