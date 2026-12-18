defmodule WotexStreamsArchiveConsumer.RTPTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.Streams.{RTP, Session}

  @peer <<12::128>>
  @clock String.duplicate("a", 32)
  @stream String.duplicate("b", 32)
  @session String.duplicate("c", 32)
  @track String.duplicate("d", 32)
  @id String.duplicate("e", 32)
  @ticks %{"epoch" => String.duplicate("f", 32), "rate_n" => 48_000, "rate_d" => 1}
  @limits %{
    "max_sessions" => 1,
    "max_streams" => 1,
    "max_control_bytes" => 4096,
    "max_depth" => 12,
    "max_nodes" => 512,
    "max_frame_bytes" => 1188,
    "max_stream_queue_bytes" => 1188,
    "max_total_queue_bytes" => 1188,
    "max_pending_controls" => 1,
    "max_retained_originals" => 2,
    "max_pending_events" => 1,
    "max_lease_ms" => 3000,
    "startup_ms" => 500,
    "control_ms" => 400,
    "cleanup_ms" => 150,
    "guard_poll_ms" => 100,
    "guard_ttl_ms" => 500
  }

  test "a literal sender report and a full packet survive independent receiver outcomes" do
    reports =
      for decoder <- [nil, fn _ -> :ok end, fn _ -> :error end] do
        pid = start_supervised!(Session.child_spec(options()))
        assert {:ok, _} = command(pid, 1, "open")
        assert {:ok, _} = command(pid, 2, "start")
        receipt = %{"clock_epoch" => @clock, "monotonic_us" => "0"}

        packet =
          <<128, 200, 6::16, 47::32, 1::64, 81::32, 1::32, 1188::32, 129, 202, 2::16, 47::32, 1, 1,
            ?x, 0>>

        assert {:ok, %{"clock_trust" => "unknown"} = report} =
                 RTP.ingest(pid, :rtcp, packet, @peer, @stream, receipt)

        payload = :binary.copy(<<0, 255>>, 594)
        bytes = <<128, 224, 29::16, 81::32, 47::32, payload::binary>>

        assert {:ok, %{"report" => ^report, "marker" => true}} =
                 RTP.ingest(pid, :rtp, bytes, @peer, @stream, receipt)

        assert_receive {:wotex_frame, ^pid, token, %{"payload" => ^payload, "sequence" => "29"}}
        processed = if decoder, do: decoder.(payload), else: :absent
        assert :ok = Session.release(pid, token)
        assert {:ok, %{"status" => status}} = command(pid, 3, "status")
        assert {:ok, _} = command(pid, 4, "close")
        {processed, status}
      end

    assert [{:absent, status}, {:ok, status}, {:error, status}] = reports
    assert [%{"accepted_bytes" => "1188", "clock_correlation_ref" => nil}] = status["streams"]
  end

  test "a repeated sequence is counted once while pressure, late packets and collisions stay distinct" do
    pid = start_supervised!(Session.child_spec(options()))
    assert {:ok, _} = command(pid, 1, "open")
    assert {:ok, _} = command(pid, 2, "start")
    receipt = %{"clock_epoch" => @clock, "monotonic_us" => "0"}
    offer = fn hex -> RTP.ingest(pid, :rtp, Base.decode16!(hex), @peer, @stream, receipt) end

    # These synthetic packets straddle both rollovers. The receiver has one slot.
    first = "8060FFFFFFFFFFF00000002F01"
    assert {:ok, %{"missing" => 0}} = offer.(first)
    assert_receive {:wotex_frame, ^pid, first_token, %{"sequence" => "65535"}}
    assert {:error, %{"code" => "original_retired"}} = offer.(first)
    assert {:error, %{"code" => "stale_basis"}} = offer.("8060FFFFFFFFFFF00000003001")
    assert {:error, %{"code" => "unsupported_format"}} = offer.("8061FFFFFFFFFFF00000002F01")
    assert {:error, %{"code" => "capacity"}} = offer.("80600000000000000000002F02")
    refute_received {:wotex_frame, _, _, _}
    assert :ok = Session.release(pid, first_token)

    assert {:ok, %{"missing" => 1}} = offer.("80600001000000100000002F03")
    assert_receive {:wotex_frame, ^pid, last_token, frame}
    assert frame["sequence"] == "65537"
    assert frame["source_ticks"] == "4294967312"
    assert frame["flags"] == ["discontinuity"]
    assert frame["payload"] == <<3>>
    assert :ok = Session.release(pid, last_token)
    assert {:error, %{"code" => "original_retired"}} = offer.(first)
    refute_received {:wotex_frame, _, _, _}
    assert {:ok, %{"status" => %{"streams" => [stream]}}} = command(pid, 3, "status")
    assert stream["lost_frames"] == "1"
    assert stream["duplicate_frames"] == "1"
    assert stream["continuity"] == "gap"
    assert stream["accepted_bytes"] == "2"
    assert stream["queued_bytes"] == 0
    assert {:ok, _} = command(pid, 4, "close")
  end

  defp options do
    registration = RTP.registration()
    profile = registration["profile"]
    [format] = registration["format_contracts"]

    track = %{
      "id" => @track,
      "role" => "urn:wotex:streams:media",
      "format_ref" => format,
      "clock" => @ticks,
      "maximum_frame_bytes" => 1188
    }

    descriptor = %{
      "format" => "wotex.stream@1",
      "id" => @id,
      "revision" => "1",
      "profile" => profile,
      "direction" => "receive",
      "custody_ref" => "offline-1",
      "requires" => [],
      "tracks" => [track]
    }

    source = %{"peer" => @peer, "ssrc" => 47, "cname" => "x"}
    assert {:ok, binding} = RTP.install(registration, descriptor, @limits, source)

    stream = %{
      "stream_id" => @track,
      "stream_epoch" => @stream,
      "delivery" => "not_established",
      "format_ref" => format,
      "source_clock" => @ticks,
      "clock_correlation_ref" => nil,
      "continuity" => "unknown",
      "queued_bytes" => 0,
      "accepted_bytes" => "0",
      "lost_frames" => "0",
      "duplicate_frames" => "0",
      "last_sequence" => nil,
      "remote_tail" => %{"bound_us" => nil, "ownership" => "unknown"}
    }

    status = %{
      "session_id" => @id,
      "session_epoch" => @session,
      "profile" => profile,
      "state" => "ready",
      "streams" => [stream],
      "error" => nil
    }

    Map.merge(binding, %{
      owner: self(),
      receiver: self(),
      producer: self(),
      restart: :temporary,
      descriptor: descriptor,
      initial_status: status,
      limits: @limits,
      basis: "test",
      clock: fn -> {@clock, 0} end,
      clock_epoch: @clock,
      lease_ms: 1000,
      guard: fn _ -> {:ok, "test", 2_000_000} end,
      next_epochs: fn _ -> :unsupported end
    })
  end

  defp command(pid, n, op) do
    Session.control(pid, %{
      "request_id" => op,
      "request_sequence" => Integer.to_string(n),
      "expected_session_epoch" => @session,
      "operation" => op,
      "payload" => %{},
      "deadline_us" => "500000"
    })
  end
end
