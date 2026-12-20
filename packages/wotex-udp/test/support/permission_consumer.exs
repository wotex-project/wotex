defmodule WotexUDPPermissionConsumerTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.UDP
  alias Wotex.UDP.{Config, Endpoint, Error}

  setup do
    assert :os.type() == {:unix, :linux}
    assert {:ok, [{_, ~c"lo"}]} = :net.if_names()
    assert File.read!("/proc/self/status") =~ ~r/^CapEff:\s+0+$/m
    assert String.trim(File.read!("/proc/sys/net/ipv4/ip_unprivileged_port_start")) == "1024"
    :ok
  end

  for {family, address} <- [inet: {127, 0, 0, 1}, inet6: {0, 0, 0, 0, 0, 0, 0, 1}] do
    @address address

    test "#{family} denied bind leaves no owner link or socket and a new bind succeeds" do
      opts = [unquote(family), :binary, active: false, ip: @address]
      assert {:error, :eacces} = :gen_udp.open(1023, opts)
      sockets = :socket.which_sockets(:udp)
      {:links, links} = Process.info(self(), :links)
      {:ok, denied} = Endpoint.bind(@address, 1023)
      {:ok, config} = Config.new(local: denied)

      assert {:error, %Error{kind: :permission, operation: :open, reason: :eacces}} =
               UDP.open(config)

      assert :socket.which_sockets(:udp) == sockets
      assert Process.info(self(), :links) == {:links, links}
      {:ok, local} = Endpoint.bind(@address, 0)
      {:ok, allowed} = Config.new(local: local)
      assert {:ok, fresh} = UDP.open(allowed)

      try do
        assert {:ok, %{address: @address, port: port}} = UDP.local(fresh)
        assert port >= 1024
        assert {:error, %Error{kind: :timeout}} = UDP.recv(fresh, 0)
      after
        assert :ok = UDP.close(fresh)
      end

      assert :socket.which_sockets(:udp) == sockets
    end
  end
end
