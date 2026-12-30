Code.require_file("../support/secure_camera.exs", __DIR__)
Code.require_file("../support/secure_camera_client.exs", __DIR__)

defmodule Wotex.Streams.SecureCameraTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Wotex.Streams.SecureCameraClient, only: [control: 3]

  alias Wotex.Streams.{SecureCamera, Session}
  alias Wotex.Streams.SecureCameraClient, as: Client
  alias Wotex.Streams.SecureCameraPeer, as: Peer

  @vector JSON.decode!(
            File.read!(Application.app_dir(:wotex_streams, "priv/vectors/secure-camera.json"))
          )
  @packets Enum.map(@vector["packets"], &Base.decode16!/1)
  @report Base.decode16!(@vector["report"])

  defp configuration(route) do
    opts = %{owner: self(), id: Client.descriptor()["id"]}
    producer = start_supervised!(SecureCamera.child_spec(opts))
    Client.configuration(route, producer)
  end

  defp start(config) do
    pid = start_supervised!(Session.child_spec(config))
    {pid, config.initial_status["session_epoch"]}
  end

  test "WST04-T1 route, profile and grant refusals open no socket" do
    {route, peer} = Peer.listen()
    pin = SecureCamera.registration()

    if File.exists?("test/inputs.json") do
      pins = JSON.decode!(File.read!("test/inputs.json"))
      assert pin["implementation_ref"]["sha256"] == pins["implementation"]
      assert pin["profile"]["sha256"] == pins["schema"]
      assert pin["vector_ref"]["sha256"] == pins["vectors"]

      for {role, file} <- [{"peer", "secure_camera.exs"}, {"client", "secure_camera_client.exs"}] do
        bytes = File.read!(Path.expand("../support/" <> file, __DIR__))
        assert Base.encode16(:crypto.hash(:sha256, bytes), case: :lower) == pins[role]
      end
    end

    descriptor = Client.descriptor()
    limits = Client.limits()

    assert {:error, %{"code" => "unsupported_profile"}} =
             SecureCamera.install(%{}, descriptor, limits, route)

    assert {:error, %{"code" => "stale_basis"}} =
             SecureCamera.install(Map.delete(pin, "roles"), descriptor, limits, route)

    wrong_profile =
      put_in(descriptor, ["profile"], Wotex.Streams.LiveCamera.registration()["profile"])

    assert {:error, %{"code" => "unsupported_profile"}} =
             SecureCamera.install(pin, wrong_profile, limits, route)

    altered = put_in(descriptor, ["tracks", Access.at(0), "clock", "rate_n"], 48_000)

    assert {:error, %{"code" => "unsupported_format"}} =
             SecureCamera.install(pin, altered, limits, route)

    for uri <- [
          "rtsp://127.0.0.1:8554/test",
          "rtsps://localhost:554/a",
          "rtsps://[::1]:554/a",
          "rtsps://1.2.3.4:00080/p",
          "rtsps://127.1:80/test",
          "rtsps://127.0.0.1:0/test",
          "rtsps://224.0.0.1:554/path",
          "rtsps://user@192.0.2.1:554/test",
          "rtsps://127.0.0.1:65536/x",
          route["uri"] <> "/..",
          route["uri"] <> "/",
          route["uri"] <> "?q=1",
          route["uri"] <> "#frag",
          route["uri"] <> "\r\n",
          route["uri"] <> "%2Ftest",
          route["uri"] <> String.duplicate("x", 256)
        ] do
      assert {:error, %{"code" => "invalid_input"}} =
               SecureCamera.install(pin, descriptor, limits, %{route | "uri" => uri})
    end

    for bad <- [
          nil,
          Map.delete(route, "credentials"),
          Map.put(route, "extra", true),
          %{route | "ca_der" => <<0>>},
          %{route | "ca_der" => route["ca_der"] <> <<1>>},
          %{route | "ca_der" => :binary.copy("a", 16_385)},
          %{route | "track" => "../path"},
          %{route | "track" => "x\r\n"},
          %{route | "certificate_sha256" => String.duplicate("F", 64)},
          %{route | "credentials" => fn _ -> nil end},
          %{route | "offer" => "udp"}
        ] do
      assert {:error, %{"code" => "invalid_input"}} =
               SecureCamera.install(pin, descriptor, limits, bad)
    end

    config = configuration(route)
    assert {:error, _} = Session.start_link(%{config | basis: <<1>>})

    assert {:error, _} =
             Session.start_link(%{config | profile: Map.put(config.profile, :flags, [])})

    assert {:error, _} =
             Session.start_link(%{config | binding: {Wotex.Streams.LiveCamera.Receiver, :wrong}})

    {binding, {:secure, pin, internal}} = config.binding
    forged = {binding, {:secure, pin, %{internal | port: internal.port + 1}}}
    assert {:error, _} = Session.start_link(%{config | binding: forged})
    assert {:error, _} = Session.start_link(%{config | producer: self()})
    refute inspect(config.binding) =~ route["uri"]
    camera = start(%{config | guard: fn _ -> :refuse end})
    assert {:error, %{"code" => "unauthorized"}} = control(camera, 1, "open")
    refute_receive {:connected, ^peer}, 20
    refute_received {:resolve, ^peer}
  end

  test "WST04-T1 trust, IP address and leaf checks must all precede resolution" do
    for reason <- [:ca, :ip, :leaf] do
      opts = if reason == :ip, do: [ip: <<127, 0, 0, 2>>], else: []
      {route, peer} = Peer.listen(opts)

      route =
        case reason do
          :ca -> %{route | "ca_der" => Peer.identity().ca}
          :leaf -> %{route | "certificate_sha256" => String.duplicate("0", 64)}
          :ip -> route
        end

      camera = start(configuration(route))
      assert {:error, %{"code" => "source_lost"}} = control(camera, 1, "open")
      assert_receive {:connected, ^peer}
      assert_receive {:closed, ^peer}, 1500
      refute_received {:resolve, ^peer}
      refute_received {:request, ^peer, _}
    end
  end

  test "WST04-T2 malformed or revoked credentials cannot start a request" do
    for supplied <- [
          :error,
          {:ok, "a:b", "secret"},
          {:ok, "u", "\n"},
          {:ok, "u", ""},
          {:ok, "u", String.duplicate("a", 129)},
          :throw,
          :revoke
        ] do
      {route, peer} = Peer.listen()
      owner = self()
      valid = :atomics.new(1, [])

      resolve = fn ->
        send(owner, {:called, peer})

        case supplied do
          :throw ->
            raise "private resolution failed"

          :revoke ->
            :atomics.put(valid, 1, 1)
            route["credentials"].()

          _ ->
            supplied
        end
      end

      config = configuration(%{route | "credentials" => resolve})
      guard = fn op -> if :atomics.get(valid, 1) == 0, do: config.guard.(op), else: :revoked end
      camera = start(%{config | guard: guard})
      assert {:error, %{"code" => "unauthorized"}} = control(camera, 1, "open")
      assert_receive {:called, ^peer}
      assert_receive {:closed, ^peer}, 1000
      refute_received {:request, ^peer, _}
    end
  end

  test "WST04-T2 challenge is terminal and does not resolve a second credential" do
    {route, peer} = Peer.listen(challenge: 1)
    camera = start(configuration(route))
    assert {:error, %{"code" => "unauthorized"}} = control(camera, 1, "open")
    assert_receive {:resolve, ^peer}
    assert_receive {:request, ^peer, 1}
    assert_receive {:closed, ^peer}
    refute_received {:resolve, ^peer}
  end

  test "WST04-T2 a stalled TLS handshake cannot outlive a short authority window" do
    {route, peer} = Peer.listen(hold_handshake: true)
    config = put_in(configuration(route), [:limits, "guard_poll_ms"], 100)
    monitor = Process.monitor(config.producer)
    camera = start(config)
    assert {:error, %{"code" => code}} = control(camera, 1, "open")
    assert code in ["unknown_handoff", "source_lost", "deadline"]
    assert_receive {:connected, ^peer}
    refute_received {:resolve, ^peer}
    refute_received {:request, ^peer, _}
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
  end

  test "WST04-T4 authenticated PLAY binds one source and releases every opaque payload" do
    media = [Peer.frame(@report, 1) | Enum.map(@packets, &Peer.frame/1)]
    {route, peer} = Peer.listen(media: media, tail: [Peer.frame(@report, 1)])
    config = configuration(route)
    {pid, _} = camera = start(config)
    refute_received {:connected, ^peer}
    assert {:ok, _} = control(camera, 1, "open")
    assert_receive {:connected, ^peer}

    for n <- 1..2 do
      assert_receive {:resolve, ^peer}
      assert_receive {:request, ^peer, ^n}
    end

    refute_received {:wotex_frame, ^pid, _, _}
    assert {:ok, _} = control(camera, 2, "start")
    assert_receive {:request, ^peer, 3}

    for {seq, time, hex} <-
          Enum.zip([@vector["sequences"], @vector["timestamps"], @vector["payloads"]]) do
      assert_receive {:wotex_frame, ^pid, token, frame}, 500
      assert frame["sequence"] == seq
      assert frame["source_ticks"] == time
      assert frame["payload"] == Base.decode16!(hex)
      assert frame["flags"] == if(seq == "65538", do: ["discontinuity"], else: [])
      assert :ok = Session.release(pid, token)
    end

    assert {:ok, status} = control(camera, 3, "status")

    assert [%{"duplicate_frames" => "1", "lost_frames" => "1", "queued_bytes" => 0}] =
             status["status"]["streams"]

    refute inspect(status) =~ route["uri"]
    assert {:ok, _} = control(camera, 4, "stop")
    assert_receive {:request, ^peer, 4}
    assert_receive {:closed, ^peer}, 1000
    assert {:ok, _} = control(camera, 5, "close")
  end

  defp opened(opts) do
    {route, peer} = Peer.listen(opts)
    config = configuration(route)
    camera = start(config)
    assert {:ok, _} = control(camera, 1, "open")
    {camera, peer}
  end

  defp video(n) do
    Peer.frame(<<0x80, 96, n::16, n::32, 0x1234ABCD::32, 0x61, n::16>>)
  end

  test "WST04-T2 session replacement requires fresh epochs, grants and handoffs" do
    {{pid, old_epoch} = first, old} = opened(media: video(1))
    assert {:ok, _} = control(first, 2, "start")
    assert_receive {:wotex_frame, ^pid, old_token, old_frame}
    assert :ok = Session.release(pid, old_token)
    assert {:ok, _} = control(first, 3, "close")
    assert_receive {:closed, ^old}
    refute_received {:request, ^old, 4}

    {route, peer} =
      Peer.listen(offer: "tls-interleaved", media: video(7), baseline: ";seq=7;rtptime=7")

    config = configuration(route)
    {next, epoch} = replacement = start(config)
    assert old_epoch != epoch
    assert {:error, %{"code" => "stale_epoch"}} = control({next, old_epoch}, 1, "open")
    refute_received {:connected, ^peer}
    assert {:ok, _} = control(replacement, 1, "open")
    assert {:ok, _} = control(replacement, 2, "start")
    assert_receive {:wotex_frame, ^next, token, frame}
    assert frame["stream_epoch"] != old_frame["stream_epoch"]
    assert frame["sequence"] == "7"
    assert {:error, _} = Session.release(next, old_token)
    assert :ok = Session.release(next, token)

    for target <- [next, config.producer] do
      status = inspect(:sys.get_status(target), limit: :infinity)
      refute status =~ route["uri"]
      refute status =~ route["certificate_sha256"]
    end

    assert {:ok, _} = control(replacement, 3, "stop")
    assert {:ok, _} = control(replacement, 4, "close")
    assert_receive {:closed, ^peer}

    for seq <- 1..4 do
      assert_receive {:request, ^peer, ^seq}
      assert_receive {:resolve, ^peer}
    end

    refute_received {:resolve, ^peer}
    refute_received {:request, ^peer, _}
  end

  test "WST04-T3 an altered response ends the session at the matching operation" do
    for seq <- 1..4 do
      {route, peer} = Peer.listen(wrong_seq: seq)
      camera = start(configuration(route))
      if seq >= 3, do: assert({:ok, _} = control(camera, 1, "open"))
      if seq == 4, do: assert({:ok, _} = control(camera, 2, "start"))
      {n, op} = Enum.at([{1, "open"}, {1, "open"}, {2, "start"}, {3, "stop"}], seq - 1)
      assert {:error, %{"code" => "protocol_error"}} = control(camera, n, op)
      assert_receive {:closed, ^peer}
      for i <- 1..seq, do: assert_receive({:request, ^peer, ^i})
      refute_received {:request, ^peer, _}
      refute_received {:unexpected, ^peer}
    end
  end

  test "WST04-T4 credit stops reads, resumes on release and expires on a second stall" do
    {{pid, _} = camera, peer} = opened(media: Enum.map(1..20, &video/1))
    assert {:ok, _} = control(camera, 2, "start")

    tokens =
      for n <- 1..16 do
        assert_receive {:wotex_frame, ^pid, token, frame}, 500
        assert frame["sequence"] == to_string(n)
        token
      end

    refute_receive {:wotex_frame, ^pid, _, _}, 25

    assert {:ok, %{"status" => %{"streams" => [%{"queued_bytes" => 48}]}}} =
             control(camera, 3, "status")

    assert {:error, %{"code" => "capacity"}} = control(camera, 4, "stop")
    refute_received {:request, ^peer, 4}
    assert :ok = Session.release(pid, hd(tokens))
    assert_receive {:wotex_frame, ^pid, _, %{"sequence" => "17"}}
    assert {:error, _} = Session.release(pid, hd(tokens))
    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "capacity"}}, 1800
    assert_receive {:closed, ^peer}, 500
    refute_received {:request, ^peer, 4}
    refute_received {:wotex_frame, ^pid, _, _}
  end

  test "WST04-T4 source, timing, framing and negotiated baseline are enforced before delivery" do
    <<report::binary-size(4), _::32, rest::binary>> = @report
    wrong_report = Peer.frame(<<report::binary, 2::32, rest::binary>>, 1)
    wrong_source = Peer.frame(<<0x80, 96, 7::16, 7::32, 2::32, 0x67>>)

    for opts <- [
          [media: wrong_source],
          [media: wrong_report],
          [media: Peer.frame(<<1, 2>>, 1)],
          [media: <<36, 1, 1501::16>>],
          [media: <<36, 0, 0>>, truncate: true],
          [media: video(5), baseline: ";seq=5;rtptime=900006"],
          [media: video(5), baseline: ";seq=4;rtptime=5"]
        ] do
      {{pid, _} = camera, peer} = opened(opts)
      assert {:ok, _} = control(camera, 2, "start")
      assert_receive {:wotex_stream_lost, ^pid, %{"code" => "protocol_error"}}, 600
      assert_receive {:closed, ^peer}, 600
      refute_received {:request, ^peer, 4}
      refute_received {:wotex_frame, ^pid, _, _}
    end
  end

  test "WST04-T4 old sender reports do not replace newer observations or survive a fresh packet after five seconds" do
    <<first::binary-size(8), _::64, data::binary>> = @report
    newer = <<first::binary, 2::32, 0::32, data::binary>>
    media = [Peer.frame(newer, 1), Peer.frame(@report, 1), video(1)]
    {route, peer} = Peer.listen(media: media, later: video(2))
    config = configuration(route)
    offset = :atomics.new(1, [])

    clock = fn ->
      {epoch, us} = config.clock.()
      {epoch, us + :atomics.get(offset, 1)}
    end

    {pid, _} = camera = start(%{config | clock: clock})
    assert {:ok, _} = control(camera, 1, "open")
    assert {:ok, _} = control(camera, 2, "start")
    assert_receive {:wotex_frame, ^pid, first_token, _}
    assert :ok = Session.release(pid, first_token)
    assert %{ntp: 8_589_934_592, packet_count: 6, octets: 25} = :sys.get_state(pid).handle.report
    :atomics.put(offset, 1, 5_000_000)
    send(peer, :continue)
    assert_receive {:wotex_frame, ^pid, next_token, _}
    assert :ok = Session.release(pid, next_token)
    assert :sys.get_state(pid).handle.report == nil
    assert {:ok, _} = control(camera, 3, "stop")
    assert {:ok, _} = control(camera, 4, "close")
    assert_receive {:closed, ^peer}
  end

  test "WST04-T4 no handoff is repeated after the peer disappears" do
    {{other, _} = good, independent} = opened(later: video(8))
    assert {:ok, _} = control(good, 2, "start")

    for seq <- [3, 4] do
      {{pid, _} = camera, peer} = opened(drop: seq)
      if seq == 4, do: assert({:ok, _} = control(camera, 2, "start"))
      op = if seq == 3, do: "start", else: "stop"
      assert {:error, %{"code" => "unknown_handoff"}} = control(camera, seq - 1, op)
      assert_receive {:request, ^peer, ^seq}
      assert_receive {:closed, ^peer}
      refute_received {:request, ^peer, ^seq}
      refute_received {:wotex_frame, ^pid, _, _}
    end

    send(independent, :continue)
    assert_receive {:wotex_frame, ^other, token, %{"sequence" => "8"}}
    assert :ok = Session.release(other, token)
    assert {:ok, _} = control(good, 3, "stop")
    assert {:ok, _} = control(good, 4, "close")
    assert_receive {:closed, ^independent}
  end

  test "WST04-T4 closing mid-packet or losing a role releases the socket without TEARDOWN" do
    for role <- [:close, :producer, :receiver, :session] do
      {route, peer} = Peer.listen(media: <<36, 0, 0>>)
      config = configuration(route)

      receiver =
        spawn_link(fn ->
          receive do
            :done -> :ok
          end
        end)

      {pid, _} = camera = start(%{config | receiver: receiver})
      assert {:ok, _} = control(camera, 1, "open")
      assert {:ok, _} = control(camera, 2, "start")
      session_ref = Process.monitor(pid)
      producer_ref = Process.monitor(config.producer)

      case role do
        :close -> assert {:ok, _} = control(camera, 3, "close")
        :producer -> Process.exit(config.producer, :kill)
        :receiver -> send(receiver, :done)
        :session -> Process.exit(pid, :kill)
      end

      assert_receive {:DOWN, ^session_ref, :process, ^pid, _}, 1000
      assert_receive {:DOWN, ^producer_ref, :process, _, _}, 1000
      assert_receive {:closed, ^peer}, 1000
      refute_received {:request, ^peer, 4}
      refute_received {:wotex_frame, ^pid, _, _}
      send(receiver, :done)
    end
  end

  test "WST04-T4 expiry of permission or clock blocks the next delivery" do
    for {role, code} <- [{:clock, "clock_lost"}, {:guard, "unauthorized"}] do
      {route, peer} = Peer.listen(later: video(8))
      config = configuration(route)
      revoked = :atomics.new(1, [])
      lost? = fn key -> role == key and :atomics.get(revoked, 1) == 1 end
      guard = fn op -> if lost?.(:guard), do: :denied, else: config.guard.(op) end
      clock = fn -> if lost?.(:clock), do: :lost, else: config.clock.() end
      {pid, _} = camera = start(%{config | guard: guard, clock: clock})
      assert {:ok, _} = control(camera, 1, "open")
      assert {:ok, _} = control(camera, 2, "start")
      :atomics.put(revoked, 1, 1)
      send(peer, :continue)
      assert_receive {:wotex_stream_lost, ^pid, %{"code" => ^code}}, 1000
      assert_receive {:closed, ^peer}, 500
      refute_received {:request, ^peer, 4}
      refute_received {:wotex_frame, ^pid, _, _}
    end
  end

  test "WST04-T3 PLAY anchors the sequence while the first packet carries its actual timestamp" do
    for origin <- [1, 900_005, 4_294_967_295] do
      {{pid, _} = camera, peer} = opened(media: video(5), baseline: ";seq=5;rtptime=#{origin}")
      assert {:ok, _} = control(camera, 2, "start")
      assert_receive {:wotex_frame, ^pid, token, %{"sequence" => "5", "source_ticks" => "5"}}
      assert :ok = Session.release(pid, token)
      assert {:ok, _} = control(camera, 3, "stop")
      assert {:ok, _} = control(camera, 4, "close")
      assert_receive {:closed, ^peer}
    end
  end

  test "WST04-T2 stalled authentication after handoff retires locally before the reply" do
    {route, peer} = Peer.listen(hold_reply: 1)
    config = put_in(configuration(route), [:limits, "guard_poll_ms"], 250)
    ref = Process.monitor(config.producer)
    camera = start(config)
    assert {:error, %{"code" => "unknown_handoff"}} = control(camera, 1, "open")
    assert_receive {:request, ^peer, 1}
    assert_receive {:DOWN, ^ref, :process, _, :normal}, 500
    refute_received {:closed, ^peer}
    refute_received {:request, ^peer, _}
    send(peer, :finish)
    assert_receive {:closed, ^peer}, 500
  end
end
