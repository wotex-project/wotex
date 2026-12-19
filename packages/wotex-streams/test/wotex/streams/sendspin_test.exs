Code.require_file("../../support/peer.exs", __DIR__)

defmodule Wotex.Streams.SendspinTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{Peer, Registration, Sendspin, Session}
  alias Wotex.Streams.Sendspin.Receiver

  @pin Sendspin.registration()
  @sample JSON.decode!(File.read!("priv/vectors/session.json"))
  @vector JSON.decode!(File.read!("priv/vectors/sendspin.json"))
  @approved @vector["approval"]
  @seen @vector["observation"]
  @basis @approved["basis"]
  @clock @approved["clock_epoch"]
  @connection @approved["association"]["connection_ref"]
  @filter @approved["association"]["clock_ref"]
  @epoch @approved["stream_epoch"]
  @other String.duplicate("7", 32)
  @until 20_000_000
  @limits Map.merge(@sample["limits"], %{
            "max_frame_bytes" => 4800,
            "max_stream_queue_bytes" => 4800,
            "max_total_queue_bytes" => 4800,
            "guard_poll_ms" => 500
          })
  @descriptor @approved["descriptor"]
  @track hd(@descriptor["tracks"])
  @stream Map.merge(hd(@sample["status"]["streams"]), %{
            "source_clock" => @track["clock"],
            "format_ref" => @track["format_ref"]
          })
  @status Map.merge(@sample["status"], %{"profile" => @pin["profile"], "streams" => [@stream]})
  @exclude {:error, %{"code" => "unsupported_profile", "path" => []}}
  @stale {:error, %{"code" => "stale_basis", "path" => []}}
  @deny {:error, %{"code" => "unauthorized", "path" => []}}
  @invalid {:error, %{"code" => "invalid_input", "path" => []}}
  @retired {:error, %{"code" => "original_retired", "path" => []}}
  @late {:error, %{"code" => "deadline", "path" => []}}
  @clock_lost {:error, %{"code" => "clock_lost", "path" => []}}
  @unsupported {:error, %{"code" => "unsupported_operation", "path" => []}}

  defp ports do
    owner = self()

    %{
      observe: fn session, op ->
        send(owner, {:observed, session, op})
        {:ok, @seen, @until}
      end,
      project: fn session, clock, ticks ->
        send(owner, {:project, session, clock, ticks})
        {:ok, clock, ticks, ticks - 800_000}
      end,
      release: fn ref, context ->
        send(owner, {:release, ref, context})
        :ok
      end
    }
  end

  defp configuration(overrides \\ %{}) do
    ports = Map.merge(ports(), overrides)
    {:ok, config} = Sendspin.install(@pin, @descriptor, @limits, @approved, ports)

    Map.merge(config, %{
      owner: self(),
      receiver: self(),
      producer: self(),
      restart: :temporary,
      descriptor: @descriptor,
      limits: @limits,
      initial_status: @status,
      basis: @basis,
      lease_ms: 10_000,
      clock: fn -> {@clock, 0} end,
      clock_epoch: @clock,
      guard: fn _ -> {:ok, @basis, @until} end,
      next_epochs: fn _ -> raise "no in-place reconnection" end
    })
  end

  defp command(pid, n, op) do
    payload = if op == "renew", do: %{"lease_ms" => 4000}, else: %{}

    Session.control(
      pid,
      Map.merge(@sample["control"], %{
        "operation" => op,
        "request_id" => "player-#{n}",
        "request_sequence" => to_string(n),
        "payload" => payload,
        "deadline_us" => "15000000"
      })
    )
  end

  defp active(options \\ configuration()) do
    pid = start_supervised!(Session.child_spec(options))
    assert {:ok, _} = command(pid, 1, "open")
    assert {:ok, _} = command(pid, 2, "start")
    pid
  end

  defp released(pid) do
    ref = Process.monitor(pid)

    assert_receive {:release, @connection,
                    %{session: ^pid, local_only: true, operation: "close", deadline_us: deadline}},
                   1000

    assert is_integer(deadline)
    assert_receive {:DOWN, ^ref, :process, ^pid, _}, 1000
    refute_received {:release, _, %{session: ^pid}}
  end

  defp digest(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

  defp packet(ticks \\ 1_000_000, ahead \\ 300_000),
    do: <<4, ticks::signed-64, ahead::32, 0::size(4800)-unit(8)>>

  defp receipt(at), do: %{"clock_epoch" => @clock, "monotonic_us" => to_string(at)}

  defp offer(pid, body \\ packet(), at \\ 0),
    do: Sendspin.ingest(pid, body, @connection, @epoch, receipt(at))

  defp free(pid, sequence) do
    assert_receive {:wotex_frame, ^pid, token, %{"sequence" => ^sequence}}
    assert :ok = Session.release(pid, token)
  end

  test "registration pins exact contracts, vectors and receiver sources" do
    assert {:ok, @pin} = Registration.new(@pin, @limits)
    assert @pin["profile"] == @descriptor["profile"]
    assert @pin["format_contracts"] == [@track["format_ref"]]
    schema = digest(File.read!("priv/schemas/sendspin.json"))

    for field <-
          ~w(profile security_contract timing_contract parameter_schema resource_contract lifecycle_contract) do
      assert @pin[field]["sha256"] == schema
    end

    sources =
      for name <- ~w(sendspin.ex sendspin/packet.ex sendspin/receiver.ex),
          do: File.read!("lib/wotex/streams/#{name}")

    assert @pin["implementation_ref"]["sha256"] == digest(sources)
    assert @pin["vector_ref"]["sha256"] == digest(File.read!("priv/vectors/sendspin.json"))
  end

  test "selection and format fail before any private port is needed" do
    assert @exclude = Sendspin.install(nil, @descriptor, @limits, nil, nil)
    pin = put_in(@pin, ["vector_ref", "version"], "1.0.1")
    assert @stale = Sendspin.install(pin, @descriptor, @limits, nil, nil)

    for changed <- [
          %{@descriptor | "requires" => [@pin["security_contract"]]},
          %{@descriptor | "tracks" => [%{@track | "clock" => nil}]},
          %{@descriptor | "tracks" => [put_in(@track, ["clock", "rate_n"], 48_000)]},
          %{@descriptor | "tracks" => [put_in(@track, ["clock", "rate_d"], 3)]},
          %{@descriptor | "tracks" => [%{@track | "maximum_frame_bytes" => 4799}]},
          %{@descriptor | "tracks" => [@track, %{@track | "id" => @other}]}
        ] do
      assert {:error, %{"code" => "unsupported_format"}} =
               Sendspin.install(@pin, changed, @limits, nil, nil)
    end
  end

  test "private approval uses distinct references, exact shapes and independent descriptor bytes" do
    association = @approved["association"]

    bad = [
      Map.delete(@approved, "descriptor"),
      Map.put(@approved, "extra", nil),
      %{@approved | "descriptor" => %{}},
      %{@approved | "basis" => @basis <> "0"},
      put_in(@approved, ["association", "clock_ref"], @connection),
      put_in(@approved, ["association", "source_ref"], String.duplicate("A", 32)),
      put_in(@approved, ["association", "source_ref"], nil)
    ]

    missing =
      for ref <- Map.keys(association),
          do: %{@approved | "association" => Map.delete(association, ref)}

    for a <- missing ++ bad,
        do: assert(@invalid = Sendspin.install(@pin, @descriptor, @limits, a, ports()))

    for p <- [
          nil,
          Map.delete(ports(), :observe),
          Map.put(ports(), :send, nil),
          %{ports() | project: fn _ -> :error end},
          %{ports() | release: nil}
        ] do
      assert @invalid = Sendspin.install(@pin, @descriptor, @limits, @approved, p)
    end

    for a <- [
          put_in(@approved, ["descriptor", "revision"], "10"),
          put_in(@approved, ["descriptor", "custody_ref"], "another"),
          put_in(@approved, ["association", "server_clock_epoch"], @other)
        ] do
      assert @stale = Sendspin.install(@pin, @descriptor, @limits, a, ports())
    end

    refute_received {:observed, _, _}
  end

  test "admission repeats checks and reserves this binding and profile" do
    o = configuration()

    for b <- [{Peer, nil}, {Receiver, nil}] do
      assert @exclude = Session.start_link(%{o | binding: b})
    end

    assert @exclude = Session.start_link(put_in(o, [:profile, :flags], ["end"]))
    assert @invalid = Session.start_link(%{o | binding: {Receiver, {@pin, @approved, %{}}}})

    for changed <- [
          %{o | basis: @other},
          %{o | clock_epoch: @other},
          put_in(o, [:initial_status, "session_epoch"], @other),
          put_in(o, [:initial_status, "streams"], [%{@stream | "stream_epoch" => @other}])
        ] do
      assert @stale = Session.start_link(changed)
    end

    refute_received {:observed, _, _}
    refute_received {:release, _, _}
  end

  test "start is local, replay is historical and only active packet receipt is enabled" do
    pid = start_supervised!(Session.child_spec(configuration()))
    refute_received {:observed, _, _}
    assert @unsupported = offer(pid)
    assert {:ok, _} = command(pid, 1, "open")
    assert @unsupported = offer(pid)
    assert {:ok, start} = command(pid, 2, "start")
    for _ <- 1..3, do: assert_received({:observed, ^pid, "start"})
    assert {:ok, ^start} = command(pid, 2, "start")
    refute_received {:observed, ^pid, "start"}
    assert @unsupported = command(pid, 3, "start")
    assert @unsupported = command(pid, 4, "pause")
    assert {:ok, _} = command(pid, 5, "renew")
    frame = Map.put(@sample["frame"], "payload", <<1>>)
    assert @invalid = Session.ingest(pid, frame)
    assert @unsupported = Session.send_frame(pid, frame)
    assert @unsupported = Receiver.send_frame(nil, nil, nil)
    assert @deny = Task.async(fn -> offer(pid) end) |> Task.await()
    assert {:ok, %{"disposition" => "closed"}} = command(pid, 6, "close")
    released(pid)
  end

  test "independent little-endian pairs survive delivery and release only local credit" do
    pid = active()

    for %{"index" => n} = vector <- @vector["chunks"] do
      payload =
        for i <- (1200 * n)..(1200 * n + 1199),
            into: <<>>,
            do: <<i::signed-little-16, -i::signed-little-16>>

      assert digest(payload) == vector["payload_sha256"]
      packet = Base.decode16!(vector["header_hex"], case: :lower) <> payload
      assert digest(packet) == vector["body_sha256"]
      ticks = 1_000_000 + n * 25_000
      at = -250_000 + n

      assert {:ok, timing} = offer(pid, packet, at)

      assert timing == %{
               "timestamp_us" => to_string(ticks),
               "play_time_us" => to_string(ticks - 800_000),
               "send_ahead_us" => to_string(ticks - 700_000)
             }

      assert_received {:project, ^pid, @filter, ^ticks}
      for _ <- 1..2, do: assert_received({:observed, ^pid, "receive"})
      assert_receive {:wotex_frame, ^pid, token, frame}

      assert frame == %{
               "stream_id" => @track["id"],
               "stream_epoch" => @epoch,
               "sequence" => to_string(n + 1),
               "received_at" => receipt(at),
               "source_ticks" => to_string(ticks),
               "flags" => [],
               "payload" => payload
             }

      assert :binary.referenced_byte_size(frame["payload"]) == 4800
      assert {:error, %{"code" => "capacity"}} = offer(pid, packet(ticks + 25_000))
      refute_received {:project, ^pid, _, _}
      assert :ok = Session.release(pid, token)
      assert {:error, %{"code" => "stale_epoch"}} = Session.release(pid, token)
    end

    assert {:ok, %{"status" => %{"streams" => [stream]}}} = command(pid, 3, "status")

    assert stream ==
             Map.merge(@stream, %{
               "accepted_bytes" => "9600",
               "last_sequence" => "2",
               "continuity" => "continuous",
               "delivery" => "reported"
             })

    refute_received {:wotex_frame, _, _, _}
  end

  test "one-over, malformed and stale offers cannot reach the local projection port" do
    pid = active()

    for {body, connection, epoch, at} <- [
          {packet() <> <<0>>, @connection, @epoch, receipt(0)},
          {<<0::1>>, @connection, @epoch, receipt(0)},
          {packet(), @connection <> "0", @epoch, receipt(0)},
          {packet(), String.duplicate("Z", 32), @epoch, receipt(0)},
          {packet(), @connection, :bad, receipt(0)},
          {packet(), @connection, @epoch, Map.put(receipt(0), "extra", 0)},
          {packet(), @connection, @epoch, receipt("00")}
        ] do
      assert @invalid = Sendspin.ingest(pid, body, connection, epoch, at)
    end

    refute_received {:observed, ^pid, "receive"}
    assert @stale = Sendspin.ingest(pid, packet(), @other, @epoch, receipt(0))

    assert {:error, %{"code" => "stale_epoch"}} =
             Sendspin.ingest(pid, packet(), @connection, @other, receipt(0))

    assert @clock_lost =
             Sendspin.ingest(pid, packet(), @connection, @epoch, %{
               receipt(0)
               | "clock_epoch" => @other
             })

    assert @late = offer(pid, packet(), -250_001)
    assert @late = offer(pid, packet(), 1)
    <<4, rest::binary>> = packet()

    for body <- [<<>>, <<3, rest::binary>>, packet(-1), binary_part(packet(), 0, 4812)] do
      assert {:error, %{"code" => "protocol_error"}} = offer(pid, body)
    end

    refute_received {:project, ^pid, _, _}
    refute_received {:wotex_frame, ^pid, _, _}
    assert {:ok, _} = offer(pid)
    free(pid, "1")
  end

  test "only the latest current repeat counts and missing intervals survive refusal" do
    pid = active()
    assert {:ok, _} = offer(pid, packet(), -2)
    free(pid, "1")
    assert @retired = offer(pid, packet(), -3)
    assert @retired = offer(pid, packet(1_025_000), -3)
    assert @retired = offer(pid, packet(), -2)
    assert @retired = offer(pid, packet(999_999))

    for tick <- [1_000_001, 1_024_999, 1_025_001, 2_025_000] do
      assert {:error, %{"code" => "protocol_error"}} = offer(pid, packet(tick))
    end

    assert {:ok, _} = offer(pid, packet(2_000_000))
    free(pid, "41")
    assert @retired = offer(pid)
    assert {:ok, %{"status" => %{"streams" => [stream]}}} = command(pid, 3, "status")
    assert stream["duplicate_frames"] == "1"
    assert stream["lost_frames"] == "39"
    assert stream["accepted_bytes"] == "9600"
    assert stream["continuity"] == "gap"
    refute_received {:wotex_frame, ^pid, _, _}
  end

  test "both saturation limits are missing measurements and cannot influence projection" do
    for {ahead, expected} <- [
          {0, nil},
          {1, "1"},
          {4_294_967_294, "4294967294"},
          {4_294_967_295, nil}
        ] do
      pid = active()

      assert {:ok, %{"send_ahead_us" => ^expected, "play_time_us" => "200000"}} =
               offer(pid, packet(1_000_000, ahead))

      assert_received {:project, ^pid, @filter, 1_000_000}
      free(pid, "1")
    end
  end

  test "signed local times and the last forward instant are valid" do
    for {now, ticks, play} <- [{-2, 0, -1}, {0, 9_223_372_036_854_775_807, 2_000_000}] do
      project = fn _, ref, t -> {:ok, ref, t, play} end
      pid = active(%{configuration(%{project: project}) | clock: fn -> {@clock, now} end})
      assert {:ok, result} = offer(pid, packet(ticks), now)
      assert result["timestamp_us"] == to_string(ticks)
      assert result["play_time_us"] == to_string(play)
      free(pid, "1")
    end

    pid = active()
    assert @late = offer(pid, packet(800_000))
    assert {:ok, _} = offer(pid, packet(800_001))
    free(pid, "1")
  end

  test "no handoff occurs if the receipt expires during a valid projection" do
    clock = :atomics.new(1, [])

    project = fn _, ref, ticks ->
      :atomics.put(clock, 1, 2)
      {:ok, ref, ticks, 500_000}
    end

    pid =
      active(%{
        configuration(%{project: project})
        | clock: fn -> {@clock, :atomics.get(clock, 1)} end
      })

    assert @late = offer(pid, packet(), -249_999)
    refute_received {:wotex_frame, ^pid, _, _}
    assert {:ok, _} = offer(pid, packet(), 2)
    free(pid, "1")
  end

  test "an independent guard and live observation must both cover the lease" do
    for result <- [
          :error,
          {:ok, @other, @until},
          {:ok, @basis, 0},
          {:ok, @basis, 9_999_999},
          {:ok, @basis, 9_223_372_036_854_775_808}
        ] do
      o = %{configuration() | guard: fn _ -> result end}
      pid = start_supervised!(Session.child_spec(o))
      assert @deny = command(pid, 1, "open")
      if result == :error, do: refute_received({:observed, ^pid, _})
    end

    for result <- [
          :error,
          {:ok, @seen, 9_999_999},
          {:ok, @seen, 20_000_000.0},
          {:ok, @seen, 9_223_372_036_854_775_808},
          {:ok, Map.put(@seen, "extra", nil), @until}
        ] do
      o = configuration(%{observe: fn _, _ -> result end})
      pid = start_supervised!(Session.child_spec(o))
      assert @deny = command(pid, 1, "open")
    end

    refute_received {:release, _, _}
  end

  test "every association and negotiated field must be present at handoff" do
    for {section, fields} <- @seen, {field, _} <- fields do
      changed = Map.update!(@seen, section, &Map.delete(&1, field))

      observer = fn
        _, "receive" -> {:ok, changed, @until}
        _, _ -> {:ok, @seen, @until}
      end

      pid = active(configuration(%{observe: observer}))
      assert @deny = offer(pid)
      released(pid)
    end

    refute_received {:project, _, _, _}
    refute_received {:wotex_frame, _, _, _}
  end

  test "loss during projection fences the stream even if first observed as playing" do
    for {section, field, changed} <-
          [
            {"connection", "helper", "aiosendspin-10.0.1"},
            {"connection", "core", 1.0},
            {"connection", "pairing", "temporary"},
            {"connection", "suite", "25519_AESGCM_SHA256"},
            {"connection", "state", "closed"},
            {"connection", "active_roles", ["player@v1", "source@v1"]},
            {"connection", "activities", ["playback", "pairing"]},
            {"player", "availability", "unavailable"},
            {"player", "clock", "acquiring"},
            {"player", "output_delay_ms", 1},
            {"player", "buffer_capacity", 131_071},
            {"group", "state", "stopped"},
            {"group", "source", "shared"},
            {"group", "takeover", "external"},
            {"group", "members", [@other]},
            {"group", "members", [@other | @seen["group"]["members"]]},
            {"stream", "codec", "opus"},
            {"stream", "starts", 2},
            {"stream", "clears", 1},
            {"stream", "ends", 1}
          ] ++ Enum.map(Map.keys(@seen["association"]), &{"association", &1, @other}) do
      state = :atomics.new(1, [])
      later = put_in(@seen, [section, field], changed)

      observer = fn _, _ ->
        {:ok, if(:atomics.get(state, 1) == 1, do: later, else: @seen), @until}
      end

      projector = fn _, ref, ticks ->
        :atomics.put(state, 1, 1)
        {:ok, ref, ticks, 1000}
      end

      pid = active(configuration(%{observe: observer, project: projector}))
      assert @deny = offer(pid)
      assert :atomics.get(state, 1) == 1
      released(pid)
    end

    refute_received {:wotex_frame, _, _, _}
  end

  test "stale mappings and unbounded or noninteger play times retire before delivery" do
    for result <- [
          :error,
          {:ok, @other, 1_000_000, 1},
          {:ok, @filter, 1_000_001, 1},
          {:ok, @filter, 1_000_000.0, 1},
          {:ok, @filter, 1_000_000, 1.0},
          {:ok, @filter, 1_000_000, -9_223_372_036_854_775_809},
          {:ok, @filter, 1_000_000, 2_000_001}
        ] do
      pid = active(configuration(%{project: fn _, _, _ -> result end}))
      assert @clock_lost = offer(pid)
      released(pid)
    end

    refute_received {:wotex_frame, _, _, _}
  end

  test "regressing and equal projections cannot be accepted under one clock reference" do
    for next <- [99, 100] do
      project = fn _, ref, ticks ->
        {:ok, ref, ticks, if(ticks == 1_000_000, do: 100, else: next)}
      end

      pid = active(configuration(%{project: project}))
      assert {:ok, _} = offer(pid)
      free(pid, "1")
      assert @clock_lost = offer(pid, packet(1_025_000))
      released(pid)
    end

    refute_received {:wotex_frame, _, _, _}
  end

  test "a blocked projection worker exits before local retirement" do
    owner = self()

    project = fn _, _, _ ->
      send(owner, {:worker, self()})

      receive do
        :finish -> :error
      end
    end

    options = configuration(%{project: project})
    pid = active(put_in(options, [:limits, "guard_poll_ms"], 120))
    assert @late = offer(pid)
    assert_received {:worker, worker}
    released(pid)
    refute Process.alive?(worker)
    refute_received {:wotex_frame, _, _, _}
  end

  test "monitored receiver loss during projection cancels the offered packet" do
    sink =
      spawn_link(fn ->
        receive do
          :finish -> :ok
        end
      end)

    project = fn _, _, _ ->
      send(sink, :finish)

      receive do
        :never -> :error
      end
    end

    pid = active(%{configuration(%{project: project}) | receiver: sink})
    assert {:error, %{"code" => "source_lost"}} = offer(pid)
    released(pid)
  end

  test "the session polls between chunks and reports an unconfirmed release" do
    observer = fn
      _, "poll" -> :error
      _, _ -> {:ok, @seen, @until}
    end

    pid = active(configuration(%{observe: observer}))
    send(pid, :poll)
    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "unauthorized"}}, 1000
    released(pid)

    callback = ports().release

    release = fn ref, context ->
      callback.(ref, context)
      :error
    end

    second = active(configuration(%{release: release}))
    assert {:error, %{"code" => "cleanup_unconfirmed"}} = command(second, 3, "close")
    released(second)
  end
end
