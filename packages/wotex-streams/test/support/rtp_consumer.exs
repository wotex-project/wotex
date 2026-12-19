defmodule WotexStreamsArchiveConsumer.RTPTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.Streams.{Registration, RTP, Session}

  @peer <<12::128>>
  @clock String.duplicate("a", 32)
  @stream String.duplicate("b", 32)
  @session String.duplicate("c", 32)
  @track String.duplicate("d", 32)
  @id String.duplicate("e", 32)
  @inputs JSON.decode!(File.read!(Path.join(__DIR__, "inputs.json")))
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

  test "an independent offline sender crosses rollover without admitting a changed source or type" do
    {ramp, captures} = captures()
    {report, packets} = Map.fetch!(captures, "accepted")
    {identity, collisions} = Map.fetch!(captures, "other_ssrc")
    {other_name, _} = Map.fetch!(captures, "other_cname")
    {_, unsupported} = Map.fetch!(captures, "other_payload_type")

    pid = start_supervised!(Session.child_spec(options("test")))
    assert {:ok, _} = command(pid, 1, "open")
    assert {:ok, _} = command(pid, 2, "start")
    receipt = %{"clock_epoch" => @clock, "monotonic_us" => "0"}
    offer = fn kind, packet -> RTP.ingest(pid, kind, packet, @peer, @stream, receipt) end

    assert {:ok, mapping} = offer.(:rtcp, report)

    assert mapping == %{
             "ntp" => "17208499251762513838",
             "rtp_ticks" => "2902113183",
             "packet_count" => "0",
             "octet_count" => "0",
             "clock_trust" => "unknown"
           }

    for candidate <- [identity, other_name] do
      assert {:error, %{"code" => "stale_basis"}} = offer.(:rtcp, candidate)
    end

    chunks =
      for {packet, i} <- Enum.with_index(packets) do
        assert {:error, %{"code" => "stale_basis"}} = offer.(:rtp, Enum.fetch!(collisions, i))

        assert {:error, %{"code" => "unsupported_format"}} =
                 offer.(:rtp, Enum.fetch!(unsupported, i))

        refute_received {:wotex_frame, _, _, _}

        assert {:ok, %{"report" => ^mapping, "marker" => false, "missing" => 0}} =
                 offer.(:rtp, packet)

        assert_receive {:wotex_frame, ^pid, token, frame}
        assert frame["sequence"] == Integer.to_string(65_534 + i)
        assert frame["source_ticks"] == Integer.to_string(2_902_113_135 + i * 594)
        assert frame["flags"] == []
        assert :ok = Session.release(pid, token)
        frame["payload"]
      end

    assert IO.iodata_to_binary(chunks) == ramp
    assert {:ok, %{"status" => %{"streams" => [stream]}}} = command(pid, 3, "status")
    assert stream["clock_correlation_ref"] == nil
    assert stream["accepted_bytes"] == "4752"
    assert stream["last_sequence"] == "65537"
    assert stream["lost_frames"] == "0"
    assert stream["queued_bytes"] == 0
    assert {:ok, _} = command(pid, 4, "close")
  end

  test "delivery and credit survive absent, refused and successful consumer processing" do
    {_, %{"accepted" => {report, packets}}} = captures()

    outcomes =
      for {samples, bytes} <- [{nil, nil}, {2375, 4796}, {2376, nil}, {2376, 4795}, {2376, 4796}] do
        consume_capture(report, packets, samples, bytes)
      end

    assert [
             {:no_decoder, history},
             {:sample_limit, history},
             {:no_renderer, history},
             {:render_limit, history},
             {{:wave, wave}, history}
           ] = outcomes

    assert byte_size(wave) == 4796
    assert sha256(wave) == "218a9a6653017ae7b243ee50c638f6097b09746f615e9414b52897eb703368ed"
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

  test "other protocol identities and private setup cannot select the offline reader" do
    expected = pin()
    %{descriptor: descriptor} = options()
    bytes = byte_size(JSON.encode!(expected))
    assert {:ok, ^expected} = Registration.new(expected, %{@limits | "max_control_bytes" => bytes})

    assert {:error, %{"code" => "invalid_input"}} =
             Registration.new(expected, %{@limits | "max_control_bytes" => bytes - 1})

    for field <- ~w(roles directions operations format_contracts) do
      changed = Map.delete(RTP.registration(), field)

      assert {:error, %{"code" => "stale_basis"}} =
               Registration.check(expected, changed, descriptor, "open", @limits)
    end

    for altered <- [
          %{descriptor | "direction" => "send"},
          %{descriptor | "requires" => [expected["profile"]]}
        ] do
      assert {:error, %{"code" => "unsupported_profile"}} =
               Registration.check(expected, RTP.registration(), altered, "open", @limits)
    end

    for cell <- ~w(rtsp-1 rtsp-2 onvif-media onvif-media2 webrtc sendspin srtp) do
      foreign = put_in(expected, ["profile", "id"], "urn:example:" <> cell)
      selected = Map.put(descriptor, "profile", foreign["profile"])

      assert {:error, %{"code" => "unsupported_profile", "path" => []}} =
               Registration.check(foreign, RTP.registration(), selected, "open", @limits)

      for registration <- [foreign, expected] do
        assert {:error, %{"code" => "unsupported_profile", "path" => []}} =
                 RTP.install(registration, selected, @limits, %{"setup" => "private"})
      end
    end

    for field <-
          ~w(implementation_ref security_contract timing_contract parameter_schema lifecycle_contract resource_contract vector_ref) do
      changed = put_in(expected, [field, "sha256"], String.duplicate("0", 64))

      assert {:error, %{"code" => "stale_basis", "path" => []}} =
               Registration.check(changed, RTP.registration(), descriptor, "open", @limits)

      assert {:error, %{"code" => "stale_basis", "path" => []}} =
               RTP.install(changed, descriptor, @limits, nil)
    end

    assert {:error, %{"code" => "unsupported_operation"}} =
             Registration.check(expected, RTP.registration(), descriptor, "pause", @limits)

    [track] = descriptor["tracks"]
    format = put_in(track, ["format_ref", "sha256"], String.duplicate("0", 64))

    for changed <- [format, %{track | "role" => "urn:example:other"}] do
      altered = %{descriptor | "tracks" => [changed]}

      assert {:error, %{"code" => "unsupported_format"}} =
               Registration.check(expected, RTP.registration(), altered, "start", @limits)

      assert {:error, %{"code" => "unsupported_format"}} =
               RTP.install(expected, altered, @limits, nil)
    end

    # Only the selected binding knows its exact tick rate.
    clock = put_in(track, ["clock", "rate_n"], 44_100)
    changed = %{descriptor | "tracks" => [clock]}
    assert :ok = Registration.check(expected, RTP.registration(), changed, "open", @limits)

    assert {:error, %{"code" => "unsupported_format"}} =
             RTP.install(expected, changed, @limits, nil)

    refute_received {:wotex_frame, _, _, _}
  end

  test "independent extended counters cross three sequence rollovers under one delivery slot" do
    pid = start_supervised!(Session.child_spec(options()))
    assert {:ok, _} = command(pid, 1, "open")
    assert {:ok, _} = command(pid, 2, "start")
    receipt = %{"clock_epoch" => @clock, "monotonic_us" => "0"}

    for index <- 0..50 do
      # Count in the sender's unwrapped domain. Only the wire fields truncate.
      sequence = 65_533 + index * 3000
      ticks = 4_294_967_200 + index * 480_000
      marker = rem(index, 2)
      packet = <<128, marker::1, 96::7, sequence::16, ticks::32, 47::32, index>>
      missing = if index == 0, do: 0, else: 2999
      assert {:ok, result} = RTP.ingest(pid, :rtp, packet, @peer, @stream, receipt)
      assert result == %{"marker" => marker == 1, "missing" => missing, "report" => nil}
      assert_receive {:wotex_frame, ^pid, token, frame}
      assert frame["sequence"] == Integer.to_string(sequence)
      assert frame["source_ticks"] == Integer.to_string(ticks)
      assert frame["payload"] == <<index>>
      assert frame["flags"] == if(index == 0, do: [], else: ["discontinuity"])
      assert :ok = Session.release(pid, token)

      for {step, delta} <- [{3001, 1}, {1, 480_001}] do
        bad = <<128, 96, sequence + step::16, ticks + delta::32, 47::32, 0>>

        assert {:error, %{"code" => "protocol_error"}} =
                 RTP.ingest(pid, :rtp, bad, @peer, @stream, receipt)
      end

      refute_received {:wotex_frame, ^pid, _, _}
    end

    assert {:ok, %{"status" => %{"streams" => [stream]}}} = command(pid, 3, "status")
    assert stream["lost_frames"] == "149950"
    assert stream["last_sequence"] == "215533"
    assert stream["accepted_bytes"] == "51"
    assert stream["queued_bytes"] == 0
    assert {:ok, _} = command(pid, 4, "close")
  end

  test "all admitted CNAME sizes bind a single aligned report and preserve the prior clock" do
    receipt = %{"clock_epoch" => @clock, "monotonic_us" => "0"}

    for size <- 1..64 do
      name = String.duplicate("p", size)
      pid = start_supervised!(Session.child_spec(options(name)))
      assert {:ok, _} = command(pid, 1, "open")
      assert {:ok, _} = command(pid, 2, "start")
      packet = report(name, 100)
      assert {:ok, accepted} = RTP.ingest(pid, :rtcp, packet, @peer, @stream, receipt)
      assert accepted["ntp"] == "100"
      assert accepted["clock_trust"] == "unknown"

      for {bytes, code} <- [
            {report(name, 99), "original_retired"},
            {report(String.duplicate("q", size), 101), "stale_basis"},
            {report(name, 102) <> <<0::32>>, "protocol_error"}
          ] do
        assert {:error, %{"code" => ^code, "path" => []}} =
                 RTP.ingest(pid, :rtcp, bytes, @peer, @stream, receipt)
      end

      refute_received {:wotex_frame, ^pid, _, _}
      packet = <<128, 96, 1::16, 200::32, 47::32, 0>>

      assert {:ok, %{"report" => ^accepted}} =
               RTP.ingest(pid, :rtp, packet, @peer, @stream, receipt)

      assert_receive {:wotex_frame, ^pid, token, _}
      assert :ok = Session.release(pid, token)
      assert {:ok, _} = command(pid, 3, "close")
    end
  end

  defp report(name, ntp) do
    body = <<47::32, 1, byte_size(name), name::binary, 0>>
    words = div(byte_size(body) + 3, 4)
    remaining = words * 32 - bit_size(body)

    <<128, 200, 6::16, 47::32, ntp::64, 81::32, 1::32, 1::32, 129, 202, words::16, body::binary,
      0::size(remaining)>>
  end

  defp pin do
    ref = fn suffix, input ->
      %{
        "id" => "urn:wotex:streams:rtp:offline" <> suffix,
        "version" => "1.0.1",
        "sha256" => Map.fetch!(@inputs, input)
      }
    end

    %{
      "profile" => ref.("", "schema"),
      "directions" => ["receive"],
      "operations" => ~w(close open renew start status),
      "roles" => ["urn:wotex:streams:media"],
      "implementation_ref" => ref.(":implementation", "implementation"),
      "vector_ref" => ref.(":vectors", "vectors"),
      "format_contracts" => [ref.(":opaque", "schema")],
      "parameter_schema" => ref.(":parameter_schema", "schema"),
      "security_contract" => ref.(":security_contract", "schema"),
      "timing_contract" => ref.(":timing_contract", "schema"),
      "resource_contract" => ref.(":resource_contract", "schema"),
      "lifecycle_contract" => ref.(":lifecycle_contract", "schema")
    }
  end

  # The muxer passed the signed sample ramp through byte for byte. Only
  # its headers and compound report need storage. Check the original file
  # digest before handing any packet to the reader.
  defp captures do
    bytes = File.read!(Path.join(__DIR__, "rtp_sender.json"))
    assert sha256(bytes) == @inputs["sender"]
    data = JSON.decode!(bytes)
    assert data["format"] == "wotex.streams.offline-sender@1"
    assert data["sender"] == "FFmpeg 9.1"
    assert data["muxer"] == "libavformat 63.16.100"
    ramp = for value <- -1188..1187, into: <<>>, do: <<value::signed-16>>
    assert sha256(ramp) == data["source_sha256"]

    {ramp, Map.new(data["captures"], fn {name, item} -> {name, capture(item, ramp)} end)}
  end

  defp consume_capture(report, packets, samples, bytes) do
    pid = start_supervised!(Session.child_spec(options("test")))
    monitor = Process.monitor(pid)
    assert {:ok, opened} = command(pid, 1, "open")
    assert {:ok, started} = command(pid, 2, "start")
    receipt = %{"clock_epoch" => @clock, "monotonic_us" => "0"}

    assert {:ok, %{"clock_trust" => "unknown"} = mapping} =
             RTP.ingest(pid, :rtcp, report, @peer, @stream, receipt)

    decoder = if samples, do: {samples, []}, else: :no_decoder

    {delivered, final} =
      packets
      |> Enum.with_index()
      |> Enum.map_reduce(decoder, fn {packet, i}, state ->
        assert {:ok, delivery} = RTP.ingest(pid, :rtp, packet, @peer, @stream, receipt)
        assert_receive {:wotex_frame, ^pid, token, frame}
        next = decode_samples(state, frame["payload"])
        held = sample_status(pid, i * 2 + 3, 1188, i)
        assert :ok = Session.release(pid, token)
        released = sample_status(pid, i * 2 + 4, 0, i)
        {{delivery, frame, held, released}, next}
      end)

    rendered = render(final, bytes)
    assert {:ok, closed} = command(pid, 11, "close")
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}, 1000
    {rendered, {opened, started, mapping, delivered, closed}}
  end

  defp sample_status(pid, n, queued, i) do
    assert {:ok, %{"status" => %{"streams" => [stream]}} = result} =
             command(pid, n, "status", "status-#{n}")

    assert stream["queued_bytes"] == queued
    assert stream["accepted_bytes"] == Integer.to_string(1188 * (i + 1))
    assert stream["last_sequence"] == Integer.to_string(65_534 + i)
    assert stream["clock_correlation_ref"] == nil
    result
  end

  # Only this consumer knows the signed mono sample layout of the synthetic input.
  defp decode_samples(:no_decoder, _), do: :no_decoder
  defp decode_samples(:sample_limit, _), do: :sample_limit

  defp decode_samples({remaining, chunks}, payload) do
    count = div(byte_size(payload), 2)
    assert byte_size(payload) == 2 * count

    if count <= remaining do
      samples = for <<sample::signed-16 <- payload>>, do: sample
      {remaining - count, [samples | chunks]}
    else
      :sample_limit
    end
  end

  defp render(reason, _) when is_atom(reason), do: reason

  defp render({0, chunks}, limit) do
    samples = List.flatten(Enum.reverse(chunks))
    assert samples == Enum.to_list(-1188..1187)
    size = 2 * length(samples)

    cond do
      is_nil(limit) ->
        :no_renderer

      size + 44 > limit ->
        :render_limit

      true ->
        pcm = for sample <- samples, into: <<>>, do: <<sample::little-signed-16>>

        wave =
          <<"RIFF", size + 36::little-32, "WAVEfmt ", 16::little-32, 1::little-16, 1::little-16,
            48_000::little-32, 96_000::little-32, 2::little-16, 16::little-16, "data",
            size::little-32, pcm::binary>>

        {:wave, wave}
    end
  end

  defp capture(item, ramp) do
    report = Base.decode16!(item["report"])
    assert byte_size(report) == 44
    assert length(item["media_headers"]) == 4

    packets =
      for {hex, i} <- Enum.with_index(item["media_headers"]) do
        <<header::binary-size(12)>> = Base.decode16!(hex)
        header <> binary_part(ramp, i * 1188, 1188)
      end

    assert sha256([report, packets]) == item["sha256"]
    {report, packets}
  end

  defp sha256(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  defp options(cname \\ "x") do
    registration = pin()
    assert RTP.registration() === registration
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

    assert :ok = Registration.check(registration, RTP.registration(), descriptor, "open", @limits)
    source = %{"peer" => @peer, "ssrc" => 47, "cname" => cname}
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

  defp command(pid, n, op), do: command(pid, n, op, op)

  defp command(pid, n, op, id) do
    Session.control(pid, %{
      "request_id" => id,
      "request_sequence" => Integer.to_string(n),
      "expected_session_epoch" => @session,
      "operation" => op,
      "payload" => %{},
      "deadline_us" => "500000"
    })
  end
end
