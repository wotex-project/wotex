defmodule Wotex.Zigbee.ReadmeTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee
  alias Wotex.Zigbee.{Config, ReadmeSerial, Routes, ZCL}

  @readme Path.expand("../../../README.md", __DIR__)

  test "the README examples run in order against a coordinator that answers them" do
    [connect, interview, read] = examples()

    connect = String.replace(connect, "Wotex.Zigbee.Serial.CircuitsUART", inspect(ReadmeSerial))
    {:ok, binding} = Code.eval_string(connect)
    assert %Config{} = binding[:config]

    # The first example closes its handle, and the interview needs an address
    # that has not been queried, so the remaining examples share a new handle.
    {:ok, config} =
      Config.new(
        serial: ReadmeSerial,
        device_id: "readme",
        expected_version: {2, 0, 3, 2, 0}
      )

    {:ok, handle} = Zigbee.open(config)
    on_exit(fn -> Zigbee.close(handle) end)

    binding = [handle: handle, peer_ieee: ReadmeSerial.peer_ieee()]
    {_, binding} = Code.eval_string(interview, binding)
    {_, binding} = Code.eval_string(read, binding)

    {:ok, %{events: events, dropped: 0}} = Zigbee.drain_events(handle, 32)
    event = Enum.find(events, &(&1.kind == :af_incoming))
    now = System.monotonic_time(:millisecond)

    assert {:ok, %{entry: %{peer_ieee: peer}}} = Routes.resolve(binding[:routes], event, now)
    assert peer == ReadmeSerial.peer_ieee()

    assert {:ok, %{sequence: 7, attributes: [%{id: 4, value: "Acme"}]}} =
             ZCL.decode_attributes(event.payload, 8, [])
  end

  test "an address that was already queried cannot be interviewed on the same connection" do
    {:ok, config} =
      Config.new(serial: ReadmeSerial, device_id: "readme", expected_version: {2, 0, 3, 2, 0})

    {:ok, handle} = Zigbee.open(config)
    on_exit(fn -> Zigbee.close(handle) end)

    {:ok, request} =
      Zigbee.Interview.new(
        peer_ieee: ReadmeSerial.peer_ieee(),
        route_address: 0x1234,
        source_endpoint: 1
      )

    assert {:ok, _} = Zigbee.active_endpoints(handle, 0x1234, 1_000)

    assert {:error, %{kind: :correlation_exhausted}} =
             Zigbee.interview(handle, request, 1_000)
  end

  defp examples do
    ~r/```elixir\n(.*?)```/s
    |> Regex.scan(File.read!(@readme), capture: :all_but_first)
    |> List.flatten()
  end
end
