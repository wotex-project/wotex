Code.require_file("../../support/peer.exs", __DIR__)

defmodule Wotex.Streams.RTPTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{RTP, Session}

  @sample JSON.decode!(File.read!("priv/vectors/session.json"))
  @packets JSON.decode!(File.read!("priv/vectors/rtp.json"))
  @source %{"ssrc" => @packets["ssrc"], "peer" => <<123::128>>, "cname" => @packets["cname"]}
  @pin RTP.registration()
  @epoch @sample["frame"]["stream_epoch"]
  @clock @sample["frame"]["received_at"]["clock_epoch"]
  @compound Base.decode16!(@packets["compound"])
  @first Base.decode16!(hd(@packets["media"])["hex"])
  @limits Map.merge(@sample["limits"], %{
            "max_frame_bytes" => 1188,
            "max_stream_queue_bytes" => 1188,
            "max_total_queue_bytes" => 1188
          })
  @track hd(@sample["descriptor"]["tracks"])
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
  @stream Map.put(hd(@sample["status"]["streams"]), "format_ref", @track["format_ref"])
  @status Map.merge(@sample["status"], %{"profile" => @pin["profile"], "streams" => [@stream]})

  defp configuration do
    {:ok, config} = RTP.install(@pin, @descriptor, @limits, @source)

    Map.merge(config, %{
      owner: self(),
      receiver: self(),
      producer: self(),
      restart: :temporary,
      descriptor: @descriptor,
      limits: @limits,
      initial_status: @status,
      basis: "approved",
      lease_ms: 10_000,
      clock: fn -> {@clock, 0} end,
      clock_epoch: @clock,
      guard: fn _ -> {:ok, "approved", 20_000_000} end,
      next_epochs: fn _ -> raise "no restart" end
    })
  end

  defp control(pid, n, op) do
    Session.control(
      pid,
      Map.merge(@sample["control"], %{
        "operation" => op,
        "request_id" => "packet-#{n}",
        "request_sequence" => to_string(n),
        "deadline_us" => "15000000"
      })
    )
  end

  defp active(opts \\ configuration()) do
    pid = start_supervised!(Session.child_spec(opts))
    assert {:ok, _} = control(pid, 1, "open")
    assert {:ok, _} = control(pid, 2, "start")
    pid
  end

  defp receipt(time), do: %{"clock_epoch" => @clock, "monotonic_us" => to_string(time)}

  defp offer(pid, packet, time \\ 0),
    do: RTP.ingest(pid, :rtp, packet, @source["peer"], @epoch, receipt(time))

  defp report(pid, packet), do: RTP.ingest(pid, :rtcp, packet, @source["peer"], @epoch, receipt(0))

  test "public registration binds the exact contracts, reader and independent packet bytes" do
    assert @pin["profile"]["version"] == "1.0.1"
    previous = put_in(@pin, ["profile", "version"], "1.0.0")

    assert {:error, %{"code" => "stale_basis"}} =
             RTP.install(previous, @descriptor, @limits, @source)

    assert Enum.sort(Map.keys(@pin)) ==
             ~w(directions format_contracts implementation_ref lifecycle_contract operations parameter_schema profile resource_contract roles security_contract timing_contract vector_ref)

    for {field, file} <- [{"profile", "schemas"}, {"vector_ref", "vectors"}] do
      expected =
        :crypto.hash(:sha256, File.read!("priv/#{file}/rtp.json")) |> Base.encode16(case: :lower)

      assert @pin[field]["sha256"] == expected
    end

    for key <- Map.keys(@pin) do
      assert {:error, _} = RTP.install(Map.delete(@pin, key), @descriptor, @limits, @source)
    end

    changed = put_in(@pin, ["implementation_ref", "sha256"], String.duplicate("0", 64))

    assert {:error, %{"code" => "stale_basis"}} =
             RTP.install(changed, @descriptor, @limits, @source)

    assert {:error, %{"code" => "unsupported_profile"}} =
             RTP.install(@pin, @sample["descriptor"], @limits, @source)

    for params <- [
          nil,
          Map.put(@source, "uri", "private"),
          %{@source | "ssrc" => -1},
          %{@source | "peer" => ""},
          %{@source | "cname" => String.duplicate("x", 65)}
        ] do
      assert {:error, %{"code" => "invalid_input"}} =
               RTP.install(@pin, @descriptor, @limits, params)
    end
  end

  test "role, direction, format, clock and binding are checked again at admission" do
    for d <- [
          %{@descriptor | "direction" => "send"},
          %{@descriptor | "tracks" => [%{@track | "role" => "urn:other"}]},
          %{@descriptor | "tracks" => [put_in(@track, ["clock", "rate_n"], 1)]},
          %{@descriptor | "tracks" => [%{@track | "maximum_frame_bytes" => 20}]}
        ] do
      assert {:error, %{"code" => "unsupported_format"}} = RTP.install(@pin, d, @limits, @source)
    end

    o = configuration()
    {binding, _} = o.binding

    for forged <- [
          %{o | binding: {binding, nil}},
          %{o | binding: {binding, {%{}, @source}}},
          put_in(o, [:profile, :flags], []),
          %{o | binding: {Wotex.Streams.Peer, nil}}
        ] do
      assert {:error, %{"code" => "unsupported_profile"}} = Session.start_link(forged)
    end
  end

  test "wire vectors wrap both counters and preserve missing frames independently of processing" do
    pid = active()

    for v <- @packets["media"] do
      assert {:ok, result} = offer(pid, Base.decode16!(v["hex"]))
      assert result == %{"missing" => v["missing"], "marker" => v["marker"], "report" => nil}
      assert_receive {:wotex_frame, ^pid, token, frame}
      assert frame["sequence"] == v["sequence"]
      assert frame["source_ticks"] == v["ticks"]
      assert frame["payload"] == Base.decode16!(v["payload"])
      assert frame["flags"] == if(v["missing"] > 0, do: ["discontinuity"], else: [])
      assert :ok == Session.release(pid, token)
    end

    assert {:ok, %{"status" => %{"streams" => [s]}}} = control(pid, 3, "status")
    assert s["lost_frames"] == "1"
    assert s["continuity"] == "gap"
    assert s["accepted_bytes"] == "6"
    assert is_nil(s["clock_correlation_ref"])
    assert s["remote_tail"] == %{"bound_us" => nil, "ownership" => "unknown"}
    assert {:ok, %{"disposition" => "closed"}} = control(pid, 4, "close")
  end

  test "only a current source repeating its last accepted sequence increments the counter" do
    pid = active()

    for v <- @packets["media"] do
      assert {:ok, _} = offer(pid, Base.decode16!(v["hex"]))
      assert_receive {:wotex_frame, ^pid, token, _}
      assert :ok = Session.release(pid, token)
    end

    for {v, n} <- Enum.with_index(@packets["after_media"], 3) do
      assert {:error, error} = offer(pid, Base.decode16!(v["hex"]))
      assert error["code"] == v["code"]
      assert {:ok, %{"status" => %{"streams" => [stream]}}} = control(pid, n, "status")
      assert stream["duplicate_frames"] == v["duplicates"]
      assert stream["lost_frames"] == "1"
      assert stream["last_sequence"] == "65538"
      assert stream["accepted_bytes"] == "6"
      assert stream["queued_bytes"] == 0
      refute_received {:wotex_frame, _, _, _}
    end
  end

  test "malformed packets, unsupported payloads, collision, stale clocks and aliases refuse without delivery" do
    pid = active()

    for v <- @packets["invalid"] do
      code = v["code"]
      assert {:error, %{"code" => ^code, "path" => []}} = offer(pid, Base.decode16!(v["hex"]))
    end

    for {kind, peer, epoch, at, code} <- [
          {:rtp, <<0::128>>, @epoch, receipt(0), "stale_basis"},
          {:rtp, @source["peer"], @clock, receipt(0), "stale_epoch"},
          {:rtp, @source["peer"], @epoch, receipt(-250_001), "deadline"},
          {:rtp, @source["peer"], @epoch, receipt(1), "deadline"},
          {:rtp, @source["peer"], @epoch, Map.put(receipt(0), "clock_epoch", @epoch), "clock_lost"},
          {:srtp, @source["peer"], @epoch, receipt(0), "invalid_input"}
        ] do
      assert {:error, %{"code" => ^code}} = RTP.ingest(pid, kind, @first, peer, epoch, at)
    end

    assert {:error, _} = offer(pid, :binary.copy(<<0>>, 1201))
    assert {:error, _} = Session.ingest(pid, Map.put(@sample["frame"], "payload", <<0>>))
    assert {:error, _} = control(pid, 3, "pause")
    assert {:error, _} = Session.send_frame(pid, Map.put(@sample["frame"], "payload", <<0>>))
    refute_received {:wotex_frame, _, _, _}
    assert {:ok, _} = offer(pid, @first)
  end

  test "reorder, duplicate, ambiguous jumps and clock regressions preserve the accepted baseline" do
    pid = active()
    assert {:ok, _} = offer(pid, @first)
    assert {:error, %{"code" => "original_retired"}} = offer(pid, @first)

    for {seq, ticks, code} <- [
          {65_533, 0, "original_retired"},
          {32_766, 0, "protocol_error"},
          {2999, 0, "protocol_error"},
          {65_535, 480_000, "protocol_error"},
          {65_535, 0xFFFFFF00, "protocol_error"}
        ] do
      packet = <<128, 96, seq::16, ticks::32, 1, 2, 3, 4, 8>>
      assert {:error, %{"code" => ^code}} = offer(pid, packet)
    end

    assert {:error, %{"code" => "original_retired"}} = offer(pid, @first, -1)
    assert {:ok, %{"status" => %{"streams" => [stream]}}} = control(pid, 3, "status")
    assert stream["duplicate_frames"] == "1"
    assert {:ok, %{"missing" => 0}} = offer(pid, <<128, 96, 65_535::16, 0::32, 1, 2, 3, 4, 0>>)
    assert {:error, %{"code" => "capacity"}} = offer(pid, <<128, 96, 0::16, 0::32, 1, 2, 3, 4, 1>>)
    assert_receive {:wotex_frame, ^pid, token, _}
    assert :ok = Session.release(pid, token)
    assert {:ok, %{"missing" => 1}} = offer(pid, <<128, 96, 1::16, 0::32, 1, 2, 3, 4, 1>>)
  end

  test "compound reports bind both SSRC fields, word counts and exact private CNAME padding" do
    pid = active()

    for i <- [0, 1, 3, 4, 28, 29, 31, 32, 36, 37, 38, 42, 43] do
      <<before::binary-size(^i), octet, rest::binary>> = @compound
      changed = <<before::binary, octet + 1, rest::binary>>
      assert {:error, %{"path" => []}} = report(pid, changed)
    end

    assert {:error, _} = report(pid, @compound <> <<0, 0, 0, 0>>)
    assert {:error, _} = report(pid, binary_part(@compound, 0, 28))
    assert {:ok, info} = report(pid, @compound)

    assert info == %{
             "ntp" => @packets["ntp"],
             "rtp_ticks" => "96",
             "packet_count" => "4",
             "octet_count" => "6",
             "clock_trust" => "unknown"
           }

    assert {:error, %{"code" => "original_retired"}} = report(pid, @compound)
    refute_received {:wotex_frame, _, _, _}
    assert {:ok, %{"report" => ^info}} = offer(pid, @first)
  end

  test "sender reports expire on local time even while the lease remains valid" do
    clock = :atomics.new(1, [])
    pid = active(%{configuration() | clock: fn -> {@clock, :atomics.get(clock, 1)} end})
    assert {:ok, _} = report(pid, @compound)
    :atomics.put(clock, 1, 5_000_000)
    assert {:ok, %{"report" => nil}} = offer(pid, @first, 5_000_000)
  end

  test "authority loss retires the session before publishing a datagram" do
    opts = configuration()

    pid =
      start_supervised!(
        Session.child_spec(%{
          opts
          | guard: fn
              "receive" -> :denied
              _ -> {:ok, "approved", 20_000_000}
            end
        })
      )

    assert {:error, %{"code" => "unsupported_operation"}} = offer(pid, @first)
    assert {:ok, _} = control(pid, 1, "open")
    assert {:ok, _} = control(pid, 2, "start")
    mon = Process.monitor(pid)
    assert {:error, %{"code" => "unauthorized"}} = offer(pid, @first)
    assert_receive {:DOWN, ^mon, :process, ^pid, :normal}
    refute_received {:wotex_frame, _, _, _}
  end
end
