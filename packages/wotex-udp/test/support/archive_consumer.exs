defmodule WotexUDPArchiveConsumerTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.UDP
  alias Wotex.UDP.{Config, Endpoint, Error, Handle}

  @ipv4 {127, 0, 0, 1}
  @ipv6 {0, 0, 0, 0, 0, 0, 0, 1}

  test "only the passive, extracted library supplies UDP code" do
    assert Application.load(:wotex_udp) in [:ok, {:error, {:already_loaded, :wotex_udp}}]
    assert Application.spec(:wotex_udp, :mod) in [nil, [], :undefined]
    refute List.keymember?(Application.started_applications(), :wotex_udp, 0)
    refute Code.ensure_loaded?(ExCoveralls)
    expected = Path.expand("_build/test/lib/wotex_udp/ebin")
    extracted = Path.expand("../extracted/lib") <> "/"

    modules = Application.spec(:wotex_udp, :modules)
    assert UDP in modules

    for module <- modules do
      assert {:module, ^module} = Code.ensure_loaded(module)
      assert Path.dirname(List.to_string(:code.which(module))) == expected

      assert module.module_info(:compile)[:source]
             |> List.to_string()
             |> String.starts_with?(extracted)
    end
  end

  test "an endpoint cannot move between unicast, broadcast and multicast by relabelling it" do
    {_, handle, local} = subject(@ipv4, max_datagram_bytes: 1)
    group = {239, 1, 2, 255}
    assert {:ok, multicast} = Endpoint.multicast(group, 123)
    assert {:error, %Error{kind: :invalid_endpoint}} = Endpoint.broadcast(group, 123)

    assert {:ok, mapped} = Endpoint.unicast({0, 0, 0, 0, 0, 0xFFFF, 0x7F00, 1}, 123)

    for destination <- [
          %{multicast | kind: :broadcast},
          %{multicast | kind: :unicast},
          %{mapped | address: {0, 0, 0, 0, 0, 0xFFFF, 0xEF01, 0x02FF}},
          %{mapped | address: {0, 0, 0, 0, 0, 0xFFFF, 0xC000, 0x02FF}},
          %{mapped | address: {0, 0, 0, 0, 0, 0xFFFF, 0, 0}}
        ] do
      refute Endpoint.valid?(destination)

      # A two-byte body cannot pass the owner's one-byte limit even if validation regresses.
      assert {:error, %Error{kind: :invalid_endpoint, operation: :send, reason: nil}} =
               UDP.send(handle, destination, <<0, 1>>, 500)
    end

    assert :ok = UDP.send(handle, local, <<1>>, 500)
    assert {:ok, %{data: <<1>>, source: ^local}} = UDP.recv(handle, 500)
  end

  test "a consumer can send to itself, wait for shutdown and bind a new epoch" do
    {_, handle, destination} = subject(@ipv4, [])
    assert :ok = UDP.send(handle, destination, <<0, 255>>, 500)
    assert {:ok, %{data: <<0, 255>>, source: ^destination}} = UDP.recv(handle, 500)
    assert :ok = UDP.close(handle)
    assert :error = Handle.max_datagram_bytes(handle)
    {:ok, local} = Endpoint.bind(@ipv4, destination.port)
    {:ok, config} = Config.new(local: local)
    {:ok, replacement} = UDP.open(config)

    try do
      assert {:ok, ^destination} = UDP.local(replacement)
      assert {:error, %Error{kind: :owner_lost}} = UDP.recv(handle, 0)
      assert {:error, %Error{kind: :timeout}} = UDP.recv(replacement, 0)
    after
      UDP.close(replacement)
    end
  end

  for {family, address} <- [inet: @ipv4, inet6: @ipv6] do
    @family family
    @address address

    test "an independent #{family} peer decodes and replies to literal binary requests" do
      {_, handle, local} = subject(@address, [])
      {peer, endpoint} = peer(@family, @address)
      source_port = local.port
      request = Base.decode16!("B1011234000300FF2A")
      response = Base.decode16!("B10212340004FF002A7F")

      assert :ok = UDP.send(handle, endpoint, request, 500)

      assert {:ok, {@address, ^source_port, <<0xB1, 1, id::16, len::16, body::binary-size(len)>>}} =
               :gen_udp.recv(peer, 0, 500)

      assert id == 0x1234
      assert body == <<0, 255, 42>>

      assert :ok =
               :gen_udp.send(
                 peer,
                 @address,
                 source_port,
                 <<0xB1, 2, id::16, 4::16, 255, 0, 42, 127>>
               )

      assert {:ok, %{source: ^endpoint, data: ^response}} = UDP.recv(handle, 500)
      assert {:error, :timeout} = :gen_udp.recv(peer, 0, 0)
      assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
    end
  end

  test "queued over-limit packets never deliver a valid prefix, even after a good batch entry" do
    {_, handle, local} = subject(@ipv4, max_datagram_bytes: 64, max_batch_datagrams: 2)
    {peer, endpoint} = peer(:inet, @ipv4)

    for size <- [0, 1, 63, 64] do
      bytes = :binary.copy(<<size>>, size)
      assert :ok = :gen_udp.send(peer, @ipv4, local.port, bytes)
      assert {:ok, %{source: ^endpoint, data: ^bytes}} = UDP.recv(handle, 500)
    end

    for size <- [65, 512, 8_192] do
      bytes = :binary.copy(<<255>>, size)
      assert :ok = :gen_udp.send(peer, @ipv4, local.port, bytes)
      assert {:error, %Error{kind: :datagram_too_large, reason: nil}} = UDP.recv(handle, 500)
      assert :ok = :gen_udp.send(peer, @ipv4, local.port, <<1>>)
      assert :ok = :gen_udp.send(peer, @ipv4, local.port, bytes)
      assert :ok = :gen_udp.send(peer, @ipv4, local.port, <<2>>)

      assert {:error, %Error{kind: :datagram_too_large, reason: nil}} =
               UDP.recv_batch(handle, 2, 500)

      assert {:ok, %{source: ^endpoint, data: <<2>>}} = UDP.recv(handle, 500)
    end
  end

  test "batch credit preserves identical data from different source ports" do
    {_, handle, local} = subject(@ipv4, max_batch_datagrams: 2)
    {left, first} = peer(:inet, @ipv4)
    {right, second} = peer(:inet, @ipv4)
    refute first.port == second.port
    request = <<0xB1, 1, 42::16, 0::16>>
    assert :ok = :gen_udp.send(left, @ipv4, local.port, request)
    assert :ok = :gen_udp.send(right, @ipv4, local.port, request)
    assert :ok = :gen_udp.send(left, @ipv4, local.port, <<>>)

    assert {:ok, [%{data: ^request, source: ^first}, %{data: ^request, source: ^second}]} =
             UDP.recv_batch(handle, 2, 500)

    assert {:ok, %{data: <<>>, source: ^first}} = UDP.recv(handle, 500)
    assert {:error, %Error{kind: :timeout}} = UDP.recv(handle, 0)
  end

  test "a replacement socket requires its own multicast permission and membership" do
    options = [multicast: true, multicast_interface: @ipv4]
    {_, handle, endpoint} = subject(@ipv4, options)
    {:ok, group} = Endpoint.multicast({239, 1, 2, 3}, endpoint.port)
    assert :ok = UDP.join(handle, group, @ipv4)
    assert :ok = UDP.close(handle)
    {:ok, local} = Endpoint.bind(@ipv4, endpoint.port)
    {:ok, config} = Config.new(local: local)
    {:ok, disabled} = UDP.open(config)

    try do
      assert {:error, %Error{kind: :multicast_disabled}} = UDP.join(disabled, group, @ipv4)
      assert {:error, %Error{kind: :multicast_disabled}} = UDP.send(disabled, group, <<1>>, 0)
    after
      UDP.close(disabled)
    end

    {:ok, enabled} = Config.new([{:local, local} | options])
    {:ok, replacement} = UDP.open(enabled)

    try do
      assert {:error, %Error{kind: :owner_lost}} = UDP.leave(handle, group, @ipv4)
      assert :ok = UDP.join(replacement, group, @ipv4)
      assert :ok = UDP.leave(replacement, group, @ipv4)
    after
      UDP.close(replacement)
    end
  end

  test "a private loopback peer sees only admitted group sends and unicast stays available" do
    group = {239, 1, 2, 4}

    {:ok, peer} =
      :gen_udp.open(0, [:binary, active: false, ip: {0, 0, 0, 0}, add_membership: {group, @ipv4}])

    on_exit(fn -> :gen_udp.close(peer) end)
    {:ok, {_, port}} = :inet.sockname(peer)
    {:ok, destination} = Endpoint.multicast(group, port)
    {:ok, unicast} = Endpoint.unicast(@ipv4, port)

    {_, handle, %{port: source}} =
      subject(@ipv4,
        multicast: true,
        multicast_interface: @ipv4,
        max_datagram_bytes: 3,
        max_group_sends_per_second: 2,
        max_group_bytes_per_second: 3
      )

    assert :ok = UDP.send(handle, destination, <<0, 255, 7>>, 500)

    assert {:error, %Error{kind: :overload, operation: :send, reason: nil}} =
             UDP.send(handle, destination, <<1>>, 500)

    assert :ok = UDP.send(handle, destination, <<>>, 500)

    assert {:error, %Error{kind: :overload, operation: :send, reason: nil}} =
             UDP.send(handle, destination, <<>>, 500)

    assert :ok = UDP.send(handle, unicast, <<2>>, 500)

    for expected <- [<<0, 255, 7>>, <<>>, <<2>>] do
      assert {:ok, {@ipv4, ^source, ^expected}} = :gen_udp.recv(peer, 0, 500)
    end

    assert {:error, :timeout} = :gen_udp.recv(peer, 0, 0)
  end

  test "a slow passive consumer accounts for complete frames under a finite burst" do
    {owner, handle, local} =
      subject(@ipv4, receive_buffer_bytes: 2_048, max_datagram_bytes: 512, max_batch_datagrams: 4)

    {peer, source} = peer(:inet, @ipv4)
    padding = :binary.copy(<<0, 255>>, 255)
    initial = if System.get_env("WOTEX_UDP_LINUX_DROPS") == "1", do: linux_counter(local)

    accepted =
      for id <- 1..512, reduce: MapSet.new() do
        sent ->
          case :gen_udp.send(peer, @ipv4, local.port, <<id::16, padding::binary>>) do
            :ok -> MapSet.put(sent, id)
            {:error, :enobufs} -> sent
          end
      end

    assert {:message_queue_len, messages} = Process.info(owner, :message_queue_len)
    assert messages <= 1
    assert {:error, %Error{kind: :invalid_batch_size}} = UDP.recv_batch(handle, 5, 0)
    seen = drain(handle, source, padding, accepted, MapSet.new())
    count = MapSet.size(accepted)
    observed = MapSet.size(seen)
    assert observed > 0
    assert MapSet.subset?(seen, accepted)

    lost = count - observed

    report = %{
      attempted: 512,
      accepted: count,
      received: observed,
      unobserved: lost,
      mailbox: messages
    }

    report =
      if initial == nil do
        report
      else
        {inode, before_burst} = initial
        {^inode, after_burst} = linux_counter(local)
        drops = after_burst - before_burst
        assert drops > 0
        assert drops == lost
        Map.put(report, :socket_drops, drops)
      end

    File.write!("burst.json", JSON.encode!(report))
  end

  # Only the isolated Linux peer selects this observation. The socket stays
  # open while both counter samples are matched to its loopback port and inode.
  defp linux_counter(%Endpoint{port: port}) do
    assert {:unix, :linux} == :os.type()
    assert :little == :erlang.system_info(:endian)
    address = "0100007F:" <> String.pad_leading(Integer.to_string(port, 16), 4, "0")

    [header | rows] = File.read!("/proc/self/net/udp") |> String.split("\n", trim: true)

    assert String.split(header) ==
             ~w(sl local_address rem_address st tx_queue rx_queue tr tm->when retrnsmt uid timeout inode ref pointer drops)

    matches =
      for row <- rows,
          [_, ^address, _, _, _, _, _, _, _, inode, _, _, drops] <- [String.split(row)] do
        {String.to_integer(inode), String.to_integer(drops)}
      end

    assert [{inode, drops}] = matches
    assert inode > 0 and drops >= 0
    {inode, drops}
  end

  defp drain(handle, source, padding, accepted, seen) do
    case UDP.recv_batch(handle, 4, 50) do
      {:ok, datagrams} ->
        assert length(datagrams) in 1..4

        next =
          Enum.reduce(datagrams, seen, fn datagram, acc ->
            assert %{source: ^source, data: <<id::16, ^padding::binary>>} = datagram
            assert MapSet.member?(accepted, id)
            refute MapSet.member?(acc, id)
            MapSet.put(acc, id)
          end)

        drain(handle, source, padding, accepted, next)

      {:error, %Error{kind: :timeout}} ->
        seen
    end
  end

  defp subject(address, options) do
    {:ok, local} = Endpoint.bind(address, 0)
    {:ok, config} = Config.new([{:local, local} | options])
    owner = start_supervised!(UDP.child_spec(config, restart: :temporary))
    {:ok, handle} = UDP.handle(owner)
    {:ok, endpoint} = UDP.local(handle)
    {owner, handle, endpoint}
  end

  defp peer(family, address) do
    {:ok, socket} =
      :gen_udp.open(0, [{:inet_backend, :inet}, family, :binary, active: false, ip: address])

    on_exit(fn -> :gen_udp.close(socket) end)
    {:ok, {^address, port}} = :inet.sockname(socket)
    {:ok, endpoint} = Endpoint.unicast(address, port)
    {socket, endpoint}
  end
end
