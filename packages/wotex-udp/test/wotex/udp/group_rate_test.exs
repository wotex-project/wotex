defmodule Wotex.UDP.GroupRateTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.UDP
  alias Wotex.UDP.{Backend, Config, Endpoint, Error, GroupRate}

  @loopback {127, 0, 0, 1}
  @group {239, 1, 2, 4}
  @limit {:error, %Error{kind: :overload, operation: :send, reason: nil}}

  test "only integer bounds that admit a complete datagram are accepted" do
    {:ok, local} = Endpoint.bind(@loopback, 0)
    {:ok, defaults} = Config.new(local: local)
    assert defaults.max_group_sends_per_second == 32
    assert defaults.max_group_bytes_per_second == 65_536

    for {key, invalid} <- [
          max_group_sends_per_second: [nil, -1, 0, 1.0, 257],
          max_group_bytes_per_second: [nil, -1, 0, 1_471, 1_472.0, 4_194_305]
        ],
        value <- invalid do
      refute Config.valid?(Map.put(defaults, key, value))
      assert {:error, %Error{kind: :invalid_config}} = Config.new([{:local, local}, {key, value}])
    end

    all = Map.to_list(Map.from_struct(defaults))
    assert {:ok, ^defaults} = Config.new(all)

    assert {:error, %Error{kind: :invalid_config}} =
             Config.new([{:max_group_sends_per_second, 1} | all])

    assert {:ok, nil} = GroupRate.new(make_ref(), defaults)
    assert :ok = GroupRate.close(nil)
  end

  test "a sliding window expires exact timestamps without refunding or charging denials" do
    {:ok, socket} = Backend.open(config(3, 5))
    charge = &GroupRate.charge(socket.group_rate, socket.handle, &1, &2)

    assert :ok = charge.(2, -1_000_000)
    assert :ok = charge.(2, -500_000)
    assert @limit = charge.(2, -1)
    assert :ok = charge.(1, -1)
    assert @limit = charge.(0, -1)
    assert @limit = charge.(3, 0)
    assert :ok = charge.(2, 0)
    assert @limit = charge.(0, 499_999)
    assert :ok = charge.(2, 500_000)
    assert @limit = charge.(2, 999_999)
    assert :ok = charge.(1, 999_999)
    assert :ok = charge.(5, 1_999_999)
    assert :ok = Backend.close(socket)
  end

  test "empty packets fill the full attempt cap in a single tick" do
    {:ok, socket} = Backend.open(config(256, 4_194_304))
    charge = &GroupRate.charge(socket.group_rate, socket.handle, 0, &1)

    for _ <- 1..256, do: assert(:ok = charge.(0))
    assert @limit = charge.(999_999)
    assert :ok = charge.(1_000_000)
    assert :ok = Backend.close(socket)
  end

  test "both dispatch paths share the original limits and only accept the owner" do
    {:ok, socket} = Backend.open(config(1, 5))
    {:ok, dest} = Endpoint.multicast(@group, 5000)
    {:ok, broadcast} = Endpoint.broadcast({127, 0, 0, 255}, 5001)

    assert {:error, %Error{kind: :permission}} =
             Task.await(Task.async(fn -> Backend.send(socket, dest, <<>>, 50) end))

    assert {:error, %Error{kind: :permission}} =
             Task.await(Task.async(fn -> Backend.close(socket) end))

    assert {:error, %Error{kind: :permission}} = GroupRate.charge(nil, socket.handle, 1, 0)

    assert {:error, %Error{kind: :permission}} =
             GroupRate.charge(socket.group_rate, make_ref(), 1, 0)

    assert {:error, %Error{kind: :datagram_too_large}} = Backend.send(socket, dest, <<0::48>>, 50)
    assert :ok = Backend.send(socket, dest, <<>>, 50)
    assert @limit = Backend.send_nowait(socket, broadcast, <<>>)
    assert @limit = Backend.send(%{socket | config: config(2, 6)}, dest, <<>>, 50)
    assert :ok = Backend.close(socket)
    assert :undefined = :ets.info(socket.group_rate)
    assert {:error, %Error{kind: :closed}} = Backend.send(socket, dest, <<>>, 50)
    assert {:error, %Error{kind: :closed}} = Backend.close(socket)
  end

  test "an attempted socket call spends its allowance even on failure" do
    {:ok, socket} = Backend.open(config(1, 5))
    {:ok, dest} = Endpoint.multicast(@group, 5000)
    assert :ok = :socket.close(socket.handle)
    assert {:error, %Error{kind: :closed}} = Backend.send_nowait(socket, dest, <<1>>)
    assert @limit = Backend.send(socket, dest, <<>>, 50)
    assert :ok = GroupRate.close(socket.group_rate)
  end

  test "concurrent callers cannot multiply the window and a fresh owner gets its own" do
    config = config(4, 5)
    {:ok, sender} = UDP.open(config)
    {:ok, dest} = Endpoint.multicast(@group, 5000)

    results =
      1..24
      |> Task.async_stream(fn n -> UDP.send(sender, %{dest | port: 5000 + n}, <<n>>, 500) end,
        max_concurrency: 8
      )
      |> Enum.frequencies()

    assert results == %{{:ok, :ok} => 4, {:ok, @limit} => 20}
    assert :ok = UDP.close(sender)
    {:ok, replacement} = UDP.open(config)
    assert :ok = UDP.send(replacement, dest, <<0>>, 500)
    assert :ok = UDP.close(replacement)
  end

  defp config(count, bytes) do
    {:ok, local} = Endpoint.bind(@loopback, 0)

    {:ok, config} =
      Config.new(
        local: local,
        broadcast: true,
        multicast: true,
        multicast_interface: @loopback,
        max_datagram_bytes: 5,
        max_group_sends_per_second: count,
        max_group_bytes_per_second: bytes
      )

    config
  end
end
