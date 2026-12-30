Code.require_file("../support/live_camera.exs", __DIR__)

defmodule Wotex.Streams.LiveCameraTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{LiveCamera, Session}
  alias Wotex.Streams.LiveCamera.Wire

  @sample JSON.decode!(File.read!(Application.app_dir(:wotex_streams, "priv/vectors/session.json")))
  @vector JSON.decode!(
            File.read!(Application.app_dir(:wotex_streams, "priv/vectors/live-camera.json"))
          )
  @route Map.take(@vector, ~w(uri track ssrc cname))
  @frames Enum.map(@vector["frames"], &Base.decode16!/1)
  @pin LiveCamera.registration()
  @clock @sample["frame"]["received_at"]["clock_epoch"]
  @limits Map.merge(@sample["limits"], %{
            "max_frame_bytes" => 1188,
            "max_pending_events" => 16,
            "max_stream_queue_bytes" => 19_008,
            "max_total_queue_bytes" => 19_008
          })
  @track hd(@sample["descriptor"]["tracks"])
         |> put_in(["clock", "rate_n"], 90_000)
         |> Map.merge(%{
           "role" => hd(@pin["roles"]),
           "format_ref" => hd(@pin["format_contracts"]),
           "maximum_frame_bytes" => 1188
         })
  @descriptor Map.merge(@sample["descriptor"], %{
                "profile" => @pin["profile"],
                "direction" => "receive",
                "tracks" => [@track]
              })
  @stream Map.merge(hd(@sample["status"]["streams"]), %{
            "format_ref" => @track["format_ref"],
            "source_clock" => @track["clock"]
          })
  @status Map.merge(@sample["status"], %{"profile" => @pin["profile"], "streams" => [@stream]})

  defp configuration(route, owner \\ self()) do
    {:ok, config} = LiveCamera.install(@pin, @descriptor, @limits, route)
    basis = LiveCamera.basis(@descriptor, route)
    producer = start_supervised!(LiveCamera.child_spec(%{owner: owner, id: @descriptor["id"]}))

    Map.merge(config, %{
      owner: owner,
      receiver: self(),
      producer: producer,
      restart: :temporary,
      descriptor: @descriptor,
      limits: @limits,
      initial_status: @status,
      basis: basis,
      lease_ms: 10_000,
      clock: fn -> {@clock, 0} end,
      clock_epoch: @clock,
      guard: fn _ -> {:ok, basis, 20_000_000} end,
      next_epochs: fn _ -> [String.duplicate("a", 32)] end
    })
  end

  defp control(pid, n, op) do
    Session.control(
      pid,
      Map.merge(@sample["control"], %{
        "operation" => op,
        "request_id" => "camera-#{n}",
        "request_sequence" => to_string(n),
        "deadline_us" => "15000000"
      })
    )
  end

  defp open(opts \\ [], change \\ &Function.identity/1) do
    {route, peer} = CameraPeer.listen(self(), opts)
    options = change.(configuration(route))
    pid = start_supervised!(Session.child_spec(options))
    assert {:ok, _} = control(pid, 1, "open")
    assert_receive {:connected, ^peer, socket}
    uri = route["uri"]
    assert_receive {:request, ^peer, 1, describe}
    assert describe == "DESCRIBE #{uri} RTSP/1.0\r\nCSeq: 1\r\nAccept: application/sdp\r\n\r\n"
    assert_receive {:request, ^peer, 2, setup}

    assert setup ==
             "SETUP #{uri}video RTSP/1.0\r\nCSeq: 2\r\nTransport: RTP/AVP/TCP;unicast;interleaved=0-1\r\n\r\n"

    refute_received {:request, ^peer, 3, _}
    refute_received {:wotex_frame, ^pid, _, _}
    {pid, peer, socket}
  end

  test "WST03-T1 invalid registration, route, track and grant cannot connect" do
    if File.exists?("test/inputs.json") do
      pins = JSON.decode!(File.read!("test/inputs.json"))
      assert @pin["implementation_ref"]["sha256"] == pins["implementation"]
      assert @pin["profile"]["sha256"] == pins["schema"]
      assert @pin["vector_ref"]["sha256"] == pins["vectors"]

      assert Base.encode16(:crypto.hash(:sha256, File.read!("support/live_camera.exs")),
               case: :lower
             ) ==
               pins["peer"]
    end

    {route, peer} = CameraPeer.listen(self())

    assert {:error, _} =
             LiveCamera.install(Map.delete(@pin, "vector_ref"), @descriptor, @limits, route)

    for uri <- ["rtsp://localhost:55/a/", "rtsp://127.0.0.1:0/a/", route["uri"] <> "../"] do
      assert {:error, _} =
               LiveCamera.install(@pin, @descriptor, @limits, Map.put(route, "uri", uri))
    end

    d = Map.put(@descriptor, "tracks", [Map.put(@track, "role", "urn:bad")])
    assert {:error, _} = LiveCamera.install(@pin, d, @limits, route)
    opts = configuration(route)
    assert {:error, _} = Session.start_link(%{opts | basis: "wrong"})
    pid = start_supervised!(Session.child_spec(%{opts | guard: fn _ -> :denied end}))
    assert {:error, _} = control(pid, 1, "open")
    refute_receive {:connected, ^peer, _}
  end

  test "WST03-T2 every partial response and interleaved prefix needs more bytes" do
    for {bytes, n} <- Enum.with_index(@vector["responses"], 1) do
      session = if n > 2, do: "sess-1"

      for split <- 0..(byte_size(bytes) - 1) do
        assert :more = Wire.response(binary_part(bytes, 0, split), n, @route, session)
      end

      assert {:ok, _, ""} = Wire.response(bytes, n, @route, session)

      assert {:error, _} =
               Wire.response(String.replace(bytes, "CSeq: ", "CSeq: 9"), n, @route, session)
    end

    [desc, setup, play, teardown] = @vector["responses"]
    assert {:error, _} = Wire.response(String.replace(desc, "H264", "H265"), 1, @route, nil)
    assert {:error, _} = Wire.response(setup <> hd(@frames), 2, @route, nil)
    assert {:error, _} = Wire.response(play, 3, Map.put(@route, "track", "other"), "sess-1")
    assert {:error, _} = Wire.response(teardown, 4, @route, "other")

    for bytes <- @frames, split <- 0..(byte_size(bytes) - 1) do
      assert :more = Wire.packet(binary_part(bytes, 0, split))
    end

    for hex <- Enum.drop(@vector["invalid"], -1),
        do: assert({:error, _} = Wire.packet(Base.decode16!(hex)))
  end

  test "WST03-T3 coalesced PLAY, sequence and clock wrap, duplicate, gap and late packet" do
    {pid, peer, _} = open(frames: [Base.decode16!(@vector["report"]) | @frames])
    assert {:ok, _} = control(pid, 2, "start")
    assert_receive {:request, ^peer, 3, "PLAY " <> _}

    for [seq, ticks, payload] <- @vector["expected"] do
      assert_receive {:wotex_frame, ^pid, token, frame}, 500
      assert frame["sequence"] == seq
      assert frame["source_ticks"] == ticks
      assert frame["payload"] == Base.decode16!(payload)
      assert frame["flags"] == if(seq == "65538", do: ["discontinuity"], else: [])
      assert :ok = Session.release(pid, token)
    end

    refute_receive {:wotex_frame, ^pid, _, _}, 20
    assert {:ok, result} = control(pid, 3, "status")

    assert [%{"duplicate_frames" => "1", "lost_frames" => "1", "queued_bytes" => 0}] =
             result["status"]["streams"]

    assert {:ok, _} = control(pid, 4, "stop")
    assert_receive {:request, ^peer, 4, "TEARDOWN " <> _}
    assert {:ok, _} = control(pid, 5, "close")
    assert_receive {:closed, ^peer}
  end

  test "WST03-T4 withheld credit stalls, release restarts, and a second stall closes" do
    {pid, peer, _} = open([frames: @frames], &put_in(&1, [:limits, "max_pending_events"], 1))
    assert {:ok, _} = control(pid, 2, "start")
    assert_receive {:wotex_frame, ^pid, token, _}
    refute_receive {:wotex_frame, ^pid, _, _}, 30

    assert {:ok, %{"status" => %{"streams" => [%{"queued_bytes" => 2}]}}} =
             control(pid, 3, "status")

    assert {:error, %{"code" => "capacity"}} = control(pid, 4, "stop")
    assert :ok = Session.release(pid, token)
    assert_receive {:wotex_frame, ^pid, _, %{"sequence" => "65535"}}
    assert {:error, _} = Session.release(pid, token)
    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "capacity"}}, 1600
    assert_receive {:closed, ^peer}, 500
    refute_received {:wotex_frame, ^pid, _, _}
  end

  test "WST03-T4 local close when framing is incomplete issues no command" do
    {pid, peer, _} = open(frames: <<36, 0, 0>>)
    assert {:ok, _} = control(pid, 2, "start")
    assert {:ok, _} = control(pid, 3, "close")
    assert_receive {:closed, ^peer}
    refute_received {:request, ^peer, 4, _}
  end

  test "WST03-T5 a lost response never retries or affects the other socket" do
    {other, good, sock} = open()
    assert {:ok, _} = control(other, 2, "start")

    for n <- [3, 4] do
      {pid, peer, _} = open(drop: n)
      if n == 4, do: assert({:ok, _} = control(pid, 2, "start"))

      assert {:error, %{"code" => "unknown_handoff"}} =
               control(pid, n - 1, if(n == 3, do: "start", else: "stop"))

      assert_receive {:request, ^peer, ^n, _}
      refute_received {:request, ^peer, ^n, _}
    end

    for <<b <- hd(@frames)>>, do: :ok = :gen_tcp.send(sock, <<b>>)
    assert_receive {:wotex_frame, ^other, token, _}, 500
    assert :ok = Session.release(other, token)
    assert {:ok, _} = control(other, 3, "close")
    assert_receive {:closed, ^good}
  end

  test "WST03-T5 a revoked guard and dead roles retire their camera" do
    for role <- [:producer, :receiver, :guard, :session] do
      denied = :atomics.new(1, [])
      receiver = spawn(fn -> Process.sleep(:infinity) end)

      {pid, peer, _} =
        open([], fn o ->
          %{
            o
            | receiver: receiver,
              guard: fn op -> if :atomics.get(denied, 1) == 0, do: o.guard.(op), else: :denied end
          }
        end)

      assert {:ok, _} = control(pid, 2, "start")
      mon = Process.monitor(pid)

      case role do
        :guard -> :atomics.put(denied, 1, 1)
        :producer -> Process.exit(:sys.get_state(pid).options.producer, :kill)
        :receiver -> Process.exit(receiver, :kill)
        :session -> Process.exit(pid, :kill)
      end

      assert_receive {:DOWN, ^mon, :process, ^pid, _}, 500
      assert_receive {:closed, ^peer}, 500
      refute_received {:request, ^peer, 4, _}
      Process.exit(receiver, :kill)
    end
  end

  test "WST03-T5 killing a separate owner shuts down the connection" do
    {route, peer} = CameraPeer.listen(self())
    parent = self()

    owner =
      spawn(fn ->
        receive do
          {:start, pid} ->
            {:ok, _} = control(pid, 1, "open")
            {:ok, _} = control(pid, 2, "start")
            send(parent, :started)
            Process.sleep(:infinity)
        end
      end)

    opts = configuration(route, owner)
    pid = start_supervised!(Session.child_spec(opts))
    mon = Process.monitor(pid)
    send(owner, {:start, pid})
    assert_receive :started, 500
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^mon, :process, ^pid, _}, 500
    assert_receive {:closed, ^peer}, 500
  end

  test "WST03-T3 report expires on the receipt clock even across a sequence wrap" do
    time = :atomics.new(1, [])

    {pid, peer, socket} =
      open(
        [frames: [Base.decode16!(@vector["report"]), hd(@frames)]],
        fn opts -> %{opts | clock: fn -> {@clock, :atomics.get(time, 1)} end} end
      )

    assert {:ok, _} = control(pid, 2, "start")
    assert_receive {:wotex_frame, ^pid, token, _}
    assert :ok = Session.release(pid, token)
    assert :sys.get_state(pid).handle.report.data["clock_trust"] == "unknown"
    :atomics.put(time, 1, 5_000_000)
    assert :ok = :gen_tcp.send(socket, Enum.at(@frames, 1))
    assert_receive {:wotex_frame, ^pid, token, %{"received_at" => %{"monotonic_us" => "5000000"}}}
    assert :ok = Session.release(pid, token)
    assert :sys.get_state(pid).handle.report == nil
    assert {:ok, _} = control(pid, 3, "close")
    assert_receive {:closed, ^peer}
  end

  test "WST03-T1 only an unused producer and exact installation may bind" do
    assert {:error, _} = LiveCamera.install(nil, @descriptor, @limits, @route)
    assert {:error, _} = LiveCamera.install(@pin, @descriptor, @limits, %{})
    assert {:error, _} = LiveCamera.install(@pin, @sample["descriptor"], @limits, @route)
    assert {:error, _} = start_supervised(LiveCamera.child_spec(%{}))

    assert {:error, _} =
             start_supervised(
               LiveCamera.child_spec(%{owner: self(), id: String.duplicate("x", 32)})
             )

    options = configuration(@route)
    assert {:error, _} = Session.start_link(%{options | binding: {elem(options.binding, 0), nil}})
    pid = start_supervised!(Session.child_spec(options))
    assert {:error, _} = start_supervised(Session.child_spec(options))
    assert {:ok, _} = control(pid, 1, "close")
  end

  test "WST03-T2 unexpected EOF distinguishes incomplete framing" do
    for {frame, code} <- [{"", "source_lost"}, {<<36, 0>>, "protocol_error"}] do
      {pid, _, socket} = open(frames: frame)
      assert {:ok, _} = control(pid, 2, "start")
      :ok = :gen_tcp.close(socket)
      assert_receive {:wotex_stream_lost, ^pid, %{"code" => ^code}}, 500
    end
  end

  test "WST03-T3 rejects jumps and ambiguous sequence numbers" do
    for {seq, ticks} <- [{32_766, 0}, {3000, 0}, {65_535, 900_000}] do
      next = <<36, 0, 0, 13, 128, 96, seq::16, ticks::32, 16_909_060::32, 1>>
      {pid, peer, _} = open(frames: [hd(@frames), next])
      assert {:ok, _} = control(pid, 2, "start")
      assert_receive {:wotex_frame, ^pid, _, _}
      assert_receive {:wotex_stream_lost, ^pid, %{"code" => "protocol_error"}}
      assert_receive {:closed, ^peer}
    end
  end

  test "WST03-T3 malformed media and invalid setup fail closed" do
    for frames <- [
          <<36, 2, 0, 0>>,
          Base.decode16!(List.last(@vector["invalid"])),
          <<36, 0, 0, 13, 128, 96, 65_534::16, 4_294_967_280::32, 7::32, 1>>,
          <<36, 0, 0, 13, 128, 96, 65_535::16, 4_294_967_280::32, 16_909_060::32, 1>>
        ] do
      {pid, peer, _} = open(frames: frames)
      assert {:ok, _} = control(pid, 2, "start")
      assert_receive {:wotex_stream_lost, ^pid, %{"code" => "protocol_error"}}
      assert_receive {:closed, ^peer}
      refute_received {:wotex_frame, ^pid, _, _}
    end

    for seq <- [1, 2] do
      {route, peer} = CameraPeer.listen(self(), replace: seq)
      pid = start_supervised!(Session.child_spec(configuration(route)))
      assert {:error, _} = control(pid, 1, "open")
      assert_receive {:closed, ^peer}
    end
  end
end
