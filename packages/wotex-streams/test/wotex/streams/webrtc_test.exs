Code.require_file("../../support/peer.exs", __DIR__)

defmodule Wotex.Streams.WebRTCTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{Peer, Registration, Session, WebRTC}
  alias Wotex.Streams.WebRTC.Receiver

  @pin WebRTC.registration()
  @sample JSON.decode!(File.read!("priv/vectors/session.json"))
  @vector JSON.decode!(File.read!("priv/vectors/webrtc.json"))
  @approved @vector["approval"]
  @seen @vector["observation"]
  @basis @approved["basis"]
  @clock @approved["clock_epoch"]
  @connection @approved["association"]["connection_ref"]
  @other String.duplicate("7", 32)
  @until 20_000_000
  @limits Map.merge(@sample["limits"], %{
            "max_frame_bytes" => 2048,
            "max_stream_queue_bytes" => 1024,
            "max_total_queue_bytes" => 1024,
            "guard_poll_ms" => 500
          })
  @track Map.merge(hd(@sample["descriptor"]["tracks"]), %{
           "clock" => nil,
           "role" => hd(@pin["roles"]),
           "maximum_frame_bytes" => 1024,
           "format_ref" => hd(@pin["format_contracts"])
         })
  @descriptor Map.merge(@sample["descriptor"], %{
                "direction" => "receive",
                "profile" => @pin["profile"],
                "tracks" => [@track]
              })
  @stream Map.merge(hd(@sample["status"]["streams"]), %{
            "source_clock" => nil,
            "format_ref" => @track["format_ref"]
          })
  @status Map.merge(@sample["status"], %{"profile" => @pin["profile"], "streams" => [@stream]})
  @exclude {:error, %{"code" => "unsupported_profile", "path" => []}}
  @stale {:error, %{"code" => "stale_basis", "path" => []}}
  @deny {:error, %{"code" => "unauthorized", "path" => []}}
  @invalid {:error, %{"code" => "invalid_input", "path" => []}}

  defp ports(sample \\ fn _ -> {:ok, @seen, @until} end, result \\ :ok) do
    owner = self()

    %{
      observe: fn session, op ->
        send(owner, {:observed, session, op})
        sample.(op)
      end,
      release: fn ref, context ->
        send(owner, {:release, ref, context})
        result
      end
    }
  end

  defp configuration(ports \\ ports()) do
    {:ok, config} = WebRTC.install(@pin, @descriptor, @limits, @approved, ports)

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
        "request_id" => "channel-#{n}",
        "request_sequence" => to_string(n),
        "payload" => payload,
        "deadline_us" => "15000000"
      })
    )
  end

  defp frame(n, data \\ <<0, 255>>) do
    Map.merge(@sample["frame"], %{
      "source_ticks" => nil,
      "sequence" => to_string(n),
      "payload" => data
    })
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

    assert deadline > 0
    assert_receive {:DOWN, ^ref, :process, ^pid, _}, 1000
    refute_received {:release, _, %{session: ^pid}}
  end

  defp digest(paths) do
    :crypto.hash(:sha256, Enum.map(paths, &File.read!/1)) |> Base.encode16(case: :lower)
  end

  test "the registration pins the installed sources, wire fixture and contracts" do
    assert {:ok, @pin} = Registration.new(@pin, @limits)

    assert @pin["implementation_ref"]["sha256"] ==
             digest(~w(lib/wotex/streams/webrtc.ex lib/wotex/streams/webrtc/receiver.ex))

    assert @pin["vector_ref"]["sha256"] == digest(["priv/vectors/webrtc.json"])
    schema = digest(["priv/schemas/webrtc.json"])

    for key <-
          ~w(profile parameter_schema security_contract timing_contract resource_contract lifecycle_contract) do
      assert @pin[key]["sha256"] == schema
    end

    assert @pin["operations"] == ~w(close open renew start status)
    assert @pin["directions"] == ["receive"]
    assert hd(@pin["format_contracts"])["sha256"] == schema
  end

  test "installation prescreens the registration and one track before private inputs" do
    assert @exclude = WebRTC.install(nil, @descriptor, @limits, nil, nil)
    pin = put_in(@pin, ["vector_ref", "version"], "2.0.0")
    assert @stale = WebRTC.install(pin, @descriptor, @limits, nil, nil)

    assert @exclude =
             WebRTC.install(@pin, %{@descriptor | "direction" => "send"}, @limits, nil, nil)

    for d <- [
          %{@descriptor | "requires" => [@pin["security_contract"]]},
          %{@descriptor | "tracks" => [@track, %{@track | "id" => @other}]},
          %{@descriptor | "tracks" => [%{@track | "maximum_frame_bytes" => 1023}]},
          %{
            @descriptor
            | "tracks" => [%{@track | "clock" => hd(@sample["descriptor"]["tracks"])["clock"]}]
          }
        ] do
      assert {:error, %{"code" => "unsupported_format"}} =
               WebRTC.install(@pin, d, @limits, nil, nil)
    end
  end

  test "approval is closed, typed, bounded and scoped to one descriptor" do
    for a <- [
          nil,
          %{},
          Map.put(@approved, "extra", nil),
          %{@approved | "revision" => "01"},
          %{@approved | "revision" => "18446744073709551616"},
          %{@approved | "revision" => 9},
          %{@approved | "custody_ref" => ""},
          %{@approved | "custody_ref" => String.duplicate("x", 4097)},
          %{@approved | "basis" => @basis <> "\n"},
          %{@approved | "association" => %{}},
          put_in(@approved, ["association", "peer_ref"], String.duplicate("A", 32))
        ] do
      assert @invalid = WebRTC.install(@pin, @descriptor, @limits, a, ports())
    end

    for p <- [
          nil,
          %{},
          Map.put(ports(), :extra, true),
          %{ports() | observe: fn _ -> nil end},
          %{ports() | release: nil}
        ] do
      assert @invalid = WebRTC.install(@pin, @descriptor, @limits, @approved, p)
    end

    for k <- ~w(descriptor_id stream_id custody_ref revision) do
      a = Map.put(@approved, k, if(k == "revision", do: "10", else: @other))
      assert @stale = WebRTC.install(@pin, @descriptor, @limits, a, ports())
    end

    refute_received {:observed, _, _}
  end

  test "a forged attachment cannot bypass profile, approval, epoch or port checks" do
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

  test "only an explicit open observes a peer, and release is local and correlated" do
    pid = start_supervised!(Session.child_spec(configuration()))
    refute_received {:observed, _, _}
    assert {:ok, ready} = command(pid, 1, "open")
    for _ <- 1..3, do: assert_received({:observed, ^pid, "open"})
    assert {:ok, ^ready} = command(pid, 1, "open")
    refute_received {:observed, ^pid, "open"}
    assert {:ok, _} = command(pid, 2, "start")
    assert {:ok, _} = command(pid, 3, "renew")
    assert_received {:observed, ^pid, "renew"}
    assert {:error, %{"code" => "unsupported_operation"}} = command(pid, 4, "pause")
    assert {:error, %{"code" => "unsupported_operation"}} = Session.send_frame(pid, frame(1))
    assert {:error, %{"code" => "unsupported_operation"}} = Receiver.send_frame(nil, nil, nil)
    assert {:ok, %{"disposition" => "closed"}} = command(pid, 5, "close")
    released(pid)
  end

  test "the exact payload uses all credit and leaves delivery independent of processing" do
    pid = active()

    for {m, n} <- Enum.with_index(@vector["messages"], 1) do
      payload = for i <- 0..1023, into: <<>>, do: <<rem(i + n, 256)>>
      assert Base.encode16(:crypto.hash(:sha256, payload), case: :lower) == m["sha256"]
      f = frame(n * 2, payload)
      assert :ok = Session.ingest(pid, f)
      assert_received {:observed, ^pid, "receive"}
      assert_receive {:wotex_frame, ^pid, token, ^f}
      assert {:error, %{"code" => "original_retired"}} = Session.ingest(pid, f)
      assert {:error, %{"code" => "capacity"}} = Session.ingest(pid, frame(n * 2 + 1))
      assert :ok = Session.release(pid, token)
    end

    assert {:ok, %{"status" => %{"streams" => [stream]}}} = command(pid, 3, "status")
    assert stream["continuity"] == "gap"
    assert stream["lost_frames"] == "1"
    assert stream["accepted_bytes"] == "2048"
    assert stream["queued_bytes"] == 0
    assert stream["remote_tail"] == %{"bound_us" => nil, "ownership" => "unknown"}
    assert is_nil(stream["clock_correlation_ref"])
    refute inspect(stream) =~ @connection
    assert {:ok, _} = command(pid, 4, "close")
    released(pid)
  end

  test "unsupported flags, old epochs, clocks and message overrun never reach the receiver" do
    pid = active()

    for {frame, code} <- [
          {frame(1, :binary.copy(<<0>>, 1025)), "capacity"},
          {%{frame(1) | "flags" => ["end"]}, "unsupported_format"},
          {%{frame(1) | "source_ticks" => "32"}, "clock_lost"},
          {%{frame(1) | "stream_epoch" => @other}, "stale_epoch"},
          {frame(1, nil), "invalid_input"}
        ] do
      assert {:error, %{"code" => ^code}} = Session.ingest(pid, frame)
    end

    refute_received {:wotex_frame, _, _, _}
    assert :ok = Session.ingest(pid, frame(1, <<>>))
    assert_receive {:wotex_frame, ^pid, token, %{"payload" => <<>>}}
    assert :ok = Session.release(pid, token)
    assert {:ok, _} = command(pid, 3, "close")
    released(pid)
  end

  test "missing fields, foreign records and expired observations refuse before preparation" do
    missing =
      for {key, fields} <- @seen, {field, _} <- fields do
        {:ok, Map.update!(@seen, key, &Map.delete(&1, field)), @until}
      end

    bad = [
      :error,
      {:ok, @seen},
      {:ok, @seen, 0},
      {:ok, @seen, 9_999_999},
      {:ok, @seen, 1.0e8},
      {:ok, @seen, 9_223_372_036_854_775_808},
      {:ok, Map.put(@seen, "extra", nil), @until},
      {:ok, put_in(@seen, ["channel", "id"], 1.0), @until}
    ]

    for result <- missing ++ bad do
      pid = start_supervised!(Session.child_spec(configuration(ports(fn _ -> result end))))
      assert @deny = command(pid, 1, "open")
    end

    refute_received {:release, _, _}
  end

  test "transport evidence cannot substitute for or extend the session guard" do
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

      if result in [:error, {:ok, @other, @until}, {:ok, @basis, 9_223_372_036_854_775_808}],
        do: refute_received({:observed, ^pid, _})
    end

    refute_received {:release, _, _}
  end

  test "substitutions at handoff retire the exact attachment before any frame" do
    for [key, field, value] <- @vector["refusals"] do
      altered = put_in(@seen, [key, field], value)

      p =
        ports(fn
          "receive" -> {:ok, altered, @until}
          _ -> {:ok, @seen, @until}
        end)

      pid = active(configuration(p))
      assert @deny = Session.ingest(pid, frame(1))
      released(pid)
    end

    refute_received {:wotex_frame, _, _, _}
  end

  test "a completed path stays valid until the consumer loses the selected pair" do
    path = put_in(@seen, ["path", "ice"], "completed")

    p =
      ports(fn
        "poll" -> {:ok, put_in(path, ["path", "nominated"], 0), @until}
        _ -> {:ok, path, @until}
      end)

    pid = active(configuration(p))
    send(pid, :poll)
    assert_receive {:wotex_stream_lost, ^pid, %{"code" => "unauthorized"}}, 1000
    released(pid)
  end

  test "failed release after preparation never supplies a successful close receipt" do
    p = ports(fn _ -> {:ok, @seen, @until} end, :error)
    pid = active(configuration(p))
    assert {:error, %{"code" => "cleanup_unconfirmed"}} = command(pid, 3, "close")
    released(pid)
  end
end
