defmodule WotexLabWorkbench.RoutedRoomsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.ThingDescription
  alias WotexLabWorkbench.{Room, RoomProfiles, Seeds, Sessions}

  @local {127, 0, 0, 1}
  @zone %{
    id: "zone",
    title: "Zone",
    unit_id: 1,
    thermostat: {:https, {10, 0, 0, 2}, 2443, "/test/http-ca.pem"},
    meter: {:mqtts, {10, 0, 0, 3}, 2443, "/test/mqtt-ca.pem"},
    actuator: {:isolated_tcp, @local, 5020}
  }
  @legacy %{id: "wired", title: "Wired", host: @local, port: 5021, unit_id: 1}
  @mixed %{id: "desk", title: "Desk", http_port: 80, mqtt_port: 1883, modbus_port: 502, unit_id: 2}

  test "independent hosts and equal port numbers produce three exact descriptions" do
    assert {:ok, %{"zone" => profile}} = admit(@zone)
    {:ok, seeds} = Seeds.room()
    {:ok, specs} = RoomProfiles.specs(profile, seeds)
    documents = Map.new(specs, &{&1.key, ThingDescription.to_map(&1.td)})

    assert Enum.map(documents["thermostat"]["properties"]["temperature"]["forms"], & &1["href"]) ==
             ["https://10.0.0.2:2443/temperature", "https://10.0.0.2:2443/temperature/events"]

    for form <- documents["meter"]["properties"]["power"]["forms"] do
      assert form["href"] == "mqtts://10.0.0.3:2443"
      assert form["mqv:filter"] == "lab/zone/power"
    end

    assert [form] = documents["actuator"]["actions"]["setTarget"]["forms"]
    assert form["href"] == "modbus+tcp://127.0.0.1:5020/1/1?quantity=2"
    refute inspect(documents) =~ ".pem"
  end

  test "admission accepts only explicit private ranges, bounded ports and canonical paths" do
    long = "/" <> String.duplicate("x", 1_023)

    valid = [@local, {10, 255, 255, 255}, {172, 16, 0, 0}, {172, 31, 255, 255}, {192, 168, 0, 1}]

    for ip <- valid do
      assert {:ok, _} =
               admit(%{
                 @zone
                 | thermostat: {:https, ip, 1, long},
                   actuator: {:isolated_tcp, ip, 65_535}
               })
    end

    for ip <- [
          {127, 0, 0, 2},
          {172, 15, 1, 1},
          {172, 32, 1, 1},
          {192, 169, 0, 1},
          {10, 0, 0, 256},
          {10, -1, 0, 1},
          {10, 0, 0, 1.0},
          {0, 0, 0, 0},
          {10, 1},
          "localhost"
        ] do
      reject(%{@zone | thermostat: {:https, ip, 443, "/ca"}})
      reject(%{@zone | meter: {:mqtts, ip, 8883, "/ca"}})
      reject(%{@zone | actuator: {:isolated_tcp, ip, 502}})
    end

    for path <- [
          nil,
          "",
          "/",
          "./x",
          "/x//y",
          "/x/./y",
          "/x/../y",
          "/x/",
          "/x\0",
          "/x\n",
          <<?/, 255>>,
          long <> "x"
        ] do
      reject(%{@zone | thermostat: {:https, @local, 443, path}})
      reject(%{@zone | meter: {:mqtts, @local, 8883, path}})
    end

    for port <- [0, -1, "443", 1.0, 65_536] do
      reject(%{@zone | thermostat: {:http, @local, port}})
      reject(%{@zone | meter: {:mqtts, @local, port, "/ca"}})
      reject(%{@zone | actuator: {:isolated_tcp, @local, port}})
    end
  end

  test "plaintext, tuple roles and old input shapes stay closed" do
    assert {:ok, _} =
             admit(%{@zone | thermostat: {:http, @local, 80}, meter: {:mqtt, @local, 1883}})

    for invalid <- [
          @legacy,
          @mixed,
          Map.put(@zone, :unknown, true),
          Map.put(@zone, :__struct__, __MODULE__),
          Map.delete(@zone, :meter),
          %{@zone | meter: @zone.thermostat},
          %{@zone | thermostat: @zone.meter},
          %{@zone | thermostat: {:http, {10, 0, 0, 2}, 80}},
          %{@zone | meter: {:mqtt, {10, 0, 0, 3}, 1883}},
          %{@zone | meter: {:mqtts, @local, 8883}},
          %{@zone | actuator: {:tcp, @local, 5020}},
          %{@zone | id: "loopback"},
          %{@zone | unit_id: 0},
          %{@zone | title: "  "}
        ],
        do: reject(invalid)

    for options <- [
          nil,
          %{},
          [:bad],
          [routed_rooms: [@zone]],
          [routed_rooms: [@zone | 4]],
          [mixed_rooms: [@zone]],
          [room_profiles: [@zone]],
          [routed_rooms: %{}],
          [routed_rooms: [], routed_rooms: []],
          [mixed_credentials: nil, mixed_credentials: nil]
        ] do
      assert {:error, %{code: :invalid_room_profiles}} = RoomProfiles.from_options(options)
    end
  end

  test "one budget and one address space cover all three room types" do
    extra = %{@legacy | id: "other", port: 5022}
    assert {:ok, profiles} = admit(@zone, room_profiles: [@legacy, extra], mixed_rooms: [@mixed])
    assert map_size(profiles) == 4

    for opts <- [
          [
            room_profiles: [@legacy, extra, %{extra | id: "last", port: 5023}],
            mixed_rooms: [@mixed]
          ],
          [room_profiles: [%{@legacy | id: "zone"}]],
          [room_profiles: [%{@legacy | host: {10, 0, 0, 2}, port: 2443}]],
          [mixed_rooms: [%{@mixed | http_port: 5020}]]
        ] do
      assert {:error, %{code: :invalid_room_profiles}} = admit(@zone, opts)
    end

    reject(%{@zone | meter: {:mqtts, {10, 0, 0, 2}, 2443, "/other"}})
    reject(%{@zone | actuator: {:isolated_tcp, {10, 0, 0, 3}, 2443}})
  end

  test "starting reserves the whole room without looking up credentials or exposing routes" do
    lab = start_supervised!({Wotex.Lab, id: "routed", max_children: 128})
    parent = self()

    lookup = fn _ ->
      send(parent, :lookup)
      :error
    end

    opts = [
      lab: lab,
      ttl_ms: 60_000,
      sweep_ms: 50,
      max_sessions: 8,
      name: __MODULE__.Registry,
      routed_rooms: [@zone],
      mixed_credentials: lookup
    ]

    registry = start_supervised!({Sessions, opts})
    {:ok, first} = Sessions.open(registry)
    {:ok, second} = Sessions.open(registry)
    assert {:ok, [_, %{id: "zone"}] = choices} = Sessions.room_profiles(registry, first.token)
    assert {:ok, %{room: room}} = Sessions.admit(registry, first.token, {:start_room, "zone"})

    assert {:error, %{code: :room_profile_busy}} =
             Sessions.admit(registry, second.token, {:start_room, "zone"})

    things = Room.things(room)
    assert Enum.all?(things, &(&1.stats.samples == []))
    text = inspect({choices, things}, limit: :infinity, printable_limit: :infinity)

    for private <- ~w(10.0.0.2 10.0.0.3 127.0.0.1 :2443 :5020 .pem lab/zone/power),
        do: refute(text =~ private)

    refute_received :lookup
  end

  defp admit(zone, extra \\ []) do
    RoomProfiles.from_options(
      [routed_rooms: [zone], mixed_credentials: fn _ -> :error end] ++ extra
    )
  end

  defp reject(zone) do
    assert {:error, %{code: :invalid_room_profiles} = reason} = admit(zone)
    refute inspect(reason) =~ ".pem"
  end
end
