defmodule WotexLabWorkbench.MixedRoomsTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Test.HttpServer
  alias Wotex.ThingDescription
  alias WotexLabWorkbench.{Experiments, MixedSamples, Room, RoomProfiles, Seeds, Sessions}
  alias WotexLabWorkbench.Test.{MixedPeers, ScriptedModbusPeer}

  @zone %{
    id: "zone",
    title: "Zone",
    http_port: 8001,
    mqtt_port: 1883,
    modbus_port: 5020,
    unit_id: 1
  }
  @other %{
    id: "annex",
    title: "Annex",
    http_port: 8002,
    mqtt_port: 1884,
    modbus_port: 5021,
    unit_id: 1
  }
  @now 1_800_000_000_000

  test "all three fixed descriptions match the independent fixtures" do
    {:ok, %{"zone" => profile}} = RoomProfiles.from_options(options([@zone]))
    {:ok, seeds} = Seeds.room()
    {:ok, specs} = RoomProfiles.specs(profile, seeds)
    assert length(specs) == 3

    for spec <- specs do
      path = Path.expand("../support/mixed_room/#{spec.key}.json", __DIR__)
      {:ok, expected} = ThingDescription.from_map(Jason.decode!(File.read!(path)))
      assert ThingDescription.to_map(spec.td) == ThingDescription.to_map(expected)
    end
  end

  test "mixed profiles share a closed admission budget with Modbus" do
    other = %{host: {127, 0, 0, 1}, port: 1883, id: "third", title: "Third", unit_id: 2}

    for opts <- [
          [mixed_rooms: [@zone]],
          options([Map.put(@zone, :host, other.host)]),
          options([%{@zone | http_port: 1883}]),
          options([%{@zone | mqtt_port: 0}]),
          options([@zone, %{@other | modbus_port: 8001}]),
          options([@zone, %{@other | id: "zone"}]),
          [room_profiles: [other]] ++ options([@zone]),
          options(List.duplicate(@zone, 5))
        ] do
      assert {:error, %{code: :invalid_room_profiles}} = RoomProfiles.from_options(opts)
    end
  end

  test "race leases, isolate generations, release and restart without reads" do
    registry = registry(options([@zone, @other]))
    {:ok, one} = Sessions.open(registry)
    {:ok, two} = Sessions.open(registry)
    assert {:ok, [_, _, _]} = Sessions.room_profiles(registry, one.token)

    results =
      [one, two]
      |> Task.async_stream(fn session ->
        {session, Sessions.admit(registry, session.token, {:start_room, "zone"})}
      end)
      |> Enum.map(fn {:ok, pair} -> pair end)

    assert {_, {:ok, started}} = Enum.find(results, &match?({_, {:ok, _}}, &1))

    assert {other, {:error, %{code: :room_profile_busy}}} =
             Enum.find(results, &match?({_, {:error, _}}, &1))

    room = started.room
    assert {:ok, %{room: ^room}} = Sessions.admit(registry, started.token, {:start_room, "zone"})
    assert {:ok, annex} = Sessions.admit(registry, other.token, {:start_room, "annex"})
    assert Enum.all?(Room.things(room), &(&1.stats.handler_calls == 0))
    refute inspect(Room.things(room)) =~ "127.0.0.1"
    old = Room.owned_children(room)
    assert {:ok, _} = Sessions.end_room(registry, started.token, room)
    assert Enum.all?(old, fn {_, pid} -> not Process.alive?(pid) end)
    assert Process.alive?(annex.room)
    assert {:ok, next} = Sessions.admit(registry, started.token, {:start_room, "zone"})
    assert Enum.all?(Room.things(next.room), &(&1.stats.samples == []))
  end

  test "room setup failing after the three actors leaves no children or lease" do
    lab = start_supervised!({Wotex.Lab, id: "short", max_children: 3})
    registry = sessions(lab, options([@zone]))
    {:ok, session} = Sessions.open(registry)

    assert {:error, %{code: :room_unavailable}} =
             Sessions.admit(registry, session.token, {:start_room, "zone"})

    {:things, things, _, _} = List.keyfind(Supervisor.which_children(lab), :things, 0)
    assert DynamicSupervisor.count_children(things).active == 0
    assert {:ok, [_, %{available: true}]} = Sessions.room_profiles(registry, session.token)
  end

  test "meter rejects malformed, old, conflicting, future and restarted data, and preserves gaps" do
    initial = MixedSamples.new("r", "urn:meter", "meter")

    raw = %{
      "watts" => 420,
      "sequence" => 1,
      "boot_id" => String.duplicate("a", 32),
      "observed_at" => @now
    }

    assert {:ok, first, ledger} = MixedSamples.admit(initial, raw, :read, @now)
    assert {:duplicate, ^first, ^ledger} = MixedSamples.admit(ledger, raw, :read, @now + 50)

    for invalid <- [
          Map.put(raw, "extra", 1),
          %{raw | "watts" => 421},
          %{raw | "sequence" => 0},
          %{raw | "observed_at" => @now + 101},
          %{raw | "watts" => -1},
          %{raw | "boot_id" => "x"}
        ] do
      assert {:error, _, _} = MixedSamples.admit(ledger, invalid, :stream, @now)
    end

    assert {:error, %{code: :stale_retained_sample}, _} =
             MixedSamples.admit(ledger, raw, :read, @now + 31_000)

    assert {:ok, %{gap_before: true}, %{gap: true} = gap} =
             MixedSamples.admit(ledger, %{raw | "sequence" => 3}, :stream, @now)

    assert {:duplicate, _, %{gap: false}} =
             MixedSamples.admit(gap, %{raw | "sequence" => 3}, :read, @now)

    assert {:error, _, retired} =
             MixedSamples.admit(
               ledger,
               %{raw | "boot_id" => String.duplicate("b", 32)},
               :read,
               @now
             )

    assert {:error, %{code: :meter_restarted}, _} = MixedSamples.admit(retired, raw, :read, @now)
  end

  test "the chart evicts oldest readings and expires by receipt time" do
    ledger =
      Enum.reduce(1..121, MixedSamples.new("r", "urn:t", "thermostat"), fn i, l ->
        {:ok, _, next} = MixedSamples.admit(l, 21, :stream, @now + i)
        next
      end)

    assert length(ledger.samples) == 120
    assert List.last(ledger.samples).sequence == 2
    assert [%{fresh: false} | _] = MixedSamples.view(ledger, @now + 31_000).samples
    assert {:error, _, _} = MixedSamples.admit(ledger, 126, :read, @now)
  end

  @tag simulator: true, timeout: 90_000
  test "SSE, retained reads, live MQTT and the independent register wire log agree" do
    peers = MixedPeers.start(ScriptedModbusPeer.start(lose_ack: false))
    {registry, session} = start_room(peers)
    room = session.room
    assert {:ok, %{value: 21.5}} = Room.read_property(room, "thermostat", "temperature")
    assert_receive {:http_get, "/temperature"}
    assert {:ok, %{value: 420}} = Room.read_property(room, "meter", "power")
    assert {:ok, watch} = Room.observe_property(room, "thermostat", "temperature", self())
    assert_receive {:http_get, "/temperature/events"}, 2_000
    assert_receive {:stream_opened, []}, 2_000
    HttpServer.push(peers.http.controller, "data: 23\n\n")
    id = watch.id
    assert_receive {:wotex_runtime, ^id, {:ok, 23, _}}, 2_000
    assert {:ok, meter} = Room.observe_property(room, "meter", "power", self())
    id = meter.id
    MixedPeers.publish(peers, 1)
    assert_receive {:wotex_runtime, ^id, {:ok, 460, _}}, 2_000
    MixedPeers.publish(peers, 2)
    assert_receive {:wotex_runtime, ^id, {:ok, 410, %{sample: %{gap_before: true}}}}, 2_000
    run = run(room)
    assert run.decision["input"] == peers.wire["proposed"]
    read = Base.decode16!(peers.wire["read_pdu"], case: :mixed)
    write = Base.decode16!(peers.wire["write_pdu"], case: :mixed)
    assert_received {:scripted_modbus, <<1, ^read::binary>>}
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
    assert {:ok, %{status: :dispatched, effect: 22.5}} = approve(room, run)
    assert_received {:scripted_modbus, <<1, ^write::binary>>}
    assert_received {:scripted_modbus, <<1, ^read::binary>>}
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
    assert {:ok, _} = Sessions.end_room(registry, session.token, room)
    refute Process.alive?(watch.pid)
    refute Process.alive?(meter.pid)
  end

  @tag simulator: true, timeout: 90_000
  test "changed review, cancellation and lost acknowledgement cannot send twice" do
    peers = MixedPeers.start(ScriptedModbusPeer.start())
    {_, %{room: room}} = start_room(peers)
    changed = run(room)
    assert {:ok, _} = Room.read_property(room, "thermostat", "temperature")
    assert {:error, %{code: :stale_inputs}} = approve(room, changed)
    assert {:error, %{code: :not_approvable}} = approve(room, changed)
    cancelled = run(room)
    assert {:ok, _} = Room.cancel_run(room, cancelled.id)
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
    expired = run(room, ttl_ms: 1)
    Process.sleep(5)
    assert {:error, %{code: :expired}} = approve(room, expired)
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
    lost = run(room)

    assert {:ok, %{status: :failed, effect: nil, dispatch: ["error", %{"effect" => "unknown"}]}} =
             approve(room, lost)

    assert_received {:scripted_modbus, <<1, 16, _::binary>>}
    assert {:error, %{code: :not_approvable}} = approve(room, lost)
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}

    Agent.update(
      peers.http.controller,
      &Map.put(&1, :temperature, String.duplicate(" ", 1024) <> "1")
    )

    assert {:error, _} = Room.read_property(room, "thermostat", "temperature")
  end

  @tag simulator: true, timeout: 90_000
  test "independent TLS peers support reads and streams and a new boot ends the review" do
    peers = MixedPeers.start(ScriptedModbusPeer.start(lose_ack: false), true)
    {registry, session} = start_room(peers)
    room = session.room
    assert {:ok, %{value: 21.5} = reading} = Room.read_property(room, "thermostat", "temperature")
    assert {:ok, %{value: 420} = retained} = Room.read_property(room, "meter", "power")
    refute inspect({reading, retained}) =~ "127.0.0.1"
    assert {:ok, watch} = Room.observe_property(room, "thermostat", "temperature", self())
    assert_receive {:stream_opened, []}, 2_000
    HttpServer.push(peers.http.controller, "data: 23\n\n")
    id = watch.id
    assert_receive {:wotex_runtime, ^id, {:ok, 23, _}}, 2_000
    assert {:ok, meter} = Room.observe_property(room, "meter", "power", self())
    id = meter.id
    MixedPeers.publish(peers, 1)
    assert_receive {:wotex_runtime, ^id, {:ok, 460, _}}, 2_000
    review = run(room)
    MixedPeers.publish(put_in(peers.wire["boot_id"], String.duplicate("c", 32)), 2)
    assert {:error, _} = Room.read_property(room, "meter", "power")
    assert {:error, %{code: :stale_inputs}} = approve(room, review)
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}

    assert {:ok, _} = Sessions.end_room(registry, session.token, room)
    refute Process.alive?(watch.pid)
    refute Process.alive?(meter.pid)
    assert {:ok, %{room: next}} = Sessions.admit(registry, session.token, {:start_room, "zone"})
    refute room == next
    assert Enum.all?(Room.things(next), &(&1.stats.samples == []))
    assert {:error, _} = approve(next, review)
    assert {:ok, %{value: 410}} = Room.read_property(next, "meter", "power")
    fresh = run(next)
    assert {:ok, %{status: :dispatched, effect: 22.5}} = approve(next, fresh)
    assert_received {:scripted_modbus, <<1, 16, _::binary>>}
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
  end

  for mode <- [:crossed, :missing, :wrong_name] do
    @tag simulator: true, timeout: 90_000, capture_log: true, mode: mode
    test "TLS trust failure #{inspect(mode)} stops reads and streams without any plaintext retry",
         %{mode: mode} do
      peers =
        MixedPeers.start(ScriptedModbusPeer.start(), if(mode == :wrong_name, do: mode, else: true))

      %{thermostat: {:https, ip, http, sensor}, meter: {:mqtts, ip, mqtt, broker}} = peers.profile

      {http_ca, mqtt_ca} =
        case mode do
          :crossed -> {broker, sensor}
          :missing -> {sensor <> ".missing", broker <> ".missing"}
          :wrong_name -> {sensor, broker}
        end

      profile = %{
        peers.profile
        | thermostat: {:https, ip, http, http_ca},
          meter: {:mqtts, ip, mqtt, mqtt_ca}
      }

      {_, %{room: room}} = start_room(put_in(peers.options[:routed_rooms], [profile]))

      for {thing, property} <- [{"thermostat", "temperature"}, {"meter", "power"}] do
        assert {:error, reason} = Room.read_property(room, thing, property)
        refute inspect(reason) =~ ".pem"
        refute inspect(reason) =~ "127.0.0.1"
        assert {:ok, watch} = Room.observe_property(room, thing, property, self())
        id = watch.id
        ref = Process.monitor(watch.pid)
        assert_receive {:wotex_runtime, ^id, {:error, _}}, 2_000
        assert_receive {:DOWN, ^ref, :process, _, _}, 2_000
        refute_received {:wotex_runtime, ^id, {:ok, _, _}}
      end

      refute_received {:http_get, _}
      refute_received {:stream_opened, _}
      refute_received {:scripted_modbus, _}
      assert Enum.all?(Room.things(room), &(&1.stats.samples == []))
    end
  end

  for fault <- [:missing, {:different, 19.25}] do
    @tag simulator: true, timeout: 90_000, feedback: fault
    test "one acknowledgement with #{inspect(fault)} readback confirms no effect", %{
      feedback: fault
    } do
      peer = ScriptedModbusPeer.start(lose_ack: false, feedback: fault)
      {_, %{room: room}} = start_room(MixedPeers.start(peer))
      review = run(room)
      assert_received {:scripted_modbus, <<1, 3, _::binary>>}

      assert {:ok, %{status: :failed, effect: nil, dispatch: ["ok", _]} = result} =
               approve(room, review)

      assert {"Dispatch", "Write acknowledged"} in result.summary
      assert {"Effect", "Unconfirmed"} in result.summary

      case fault do
        :missing ->
          assert {"Readback", "Unavailable"} in result.summary

        {:different, _} ->
          assert {"Readback", "19.25 Cel differs from the requested target"} in result.summary
      end

      assert_received {:scripted_modbus, <<1, 16, _::binary>>}
      assert_received {:scripted_modbus, <<1, 3, _::binary>>}
      refute_received {:scripted_modbus, _}
      assert {:error, %{code: :not_approvable}} = approve(room, review)
      refute_received {:scripted_modbus, _}
    end
  end

  test "a slow receiver loses its stream without replay" do
    {:ok, http} = HttpServer.start(self())
    registry = registry(options([%{@zone | http_port: http.port}]))
    {:ok, session} = Sessions.open(registry)
    {:ok, %{room: room}} = Sessions.admit(registry, session.token, {:start_room, "zone"})
    receiver = start_supervised!({Task, fn -> Process.sleep(:infinity) end})
    for _ <- 1..32, do: send(receiver, :pending)
    {:ok, watch} = Room.observe_property(room, "thermostat", "temperature", receiver)
    monitor = Process.monitor(watch.pid)
    assert_receive {:stream_opened, []}, 2_000
    HttpServer.push(http.controller, "data: 23\n\n")
    assert_receive {:DOWN, ^monitor, :process, _, {:shutdown, :overloaded}}, 2_000
    assert Enum.find(Room.things(room), &(&1.key == "thermostat")).stats.gap
    refute_received {:stream_opened, _}
  end

  defp options(profiles),
    do: [mixed_rooms: profiles, mixed_credentials: fn _ -> raise "unexpected lookup" end]

  defp registry(opts),
    do: sessions(start_supervised!({Wotex.Lab, id: "mixed", max_children: 128}), opts)

  defp sessions(lab, opts) do
    start_supervised!(
      {Sessions,
       [lab: lab, ttl_ms: 60_000, sweep_ms: 50, max_sessions: 8, name: __MODULE__.Registry] ++ opts}
    )
  end

  defp start_room(peers) do
    registry = registry(peers.options)
    {:ok, session} = Sessions.open(registry)
    assert {:ok, session} = Sessions.admit(registry, session.token, {:start_room, "zone"})
    {registry, session}
  end

  defp run(room, opts \\ []) do
    {:ok, experiment} = Experiments.fetch("smart_room")
    {:ok, params} = Experiments.admit(experiment, %{})
    assert {:ok, run} = Room.start_run(room, experiment.id, Keyword.merge(params, opts))
    assert run.status == :awaiting_approval, inspect(run.error)
    run
  end

  defp approve(room, run) do
    d = run.decision

    Room.approve(room, run.id, %{
      "decision_id" => d["id"],
      "proposal_digest" => d["proposal_digest"],
      "revision" => to_string(d["state_revision"]),
      "expires_at" => to_string(d["expires_at"])
    })
  end
end
