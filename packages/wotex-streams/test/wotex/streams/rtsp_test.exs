defmodule Wotex.Streams.RTSPTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Streams.{Registration, RTP, RTSP}

  @sample JSON.decode!(File.read!("priv/vectors/session.json"))
  @fixture JSON.decode!(File.read!("priv/vectors/rtsp.json"))
  @pin RTSP.registration()
  @limits %{@sample["limits"] | "max_frame_bytes" => 2048}
  @track %{
    "id" => String.duplicate("2", 32),
    "role" => "urn:wotex:streams:rtsp-control",
    "format_ref" => hd(@pin["format_contracts"]),
    "clock" => nil,
    "maximum_frame_bytes" => 2048
  }
  @descriptor %{
    @sample["descriptor"]
    | "direction" => "receive",
      "profile" => @pin["profile"],
      "requires" => [],
      "tracks" => [@track]
  }
  @approval @fixture["approval"]
  @capture @fixture["capture"]
  @exchanges @capture["exchanges"]
  @result {:ok, @fixture["report"]}
  @canary "private-value-987"

  test "only the complete paused path or an uninterrupted play terminates the review" do
    assert review(@capture) == @result
    refute inspect(@result) =~ @approval["uri"]

    [setup, play, pause, stop] = @exchanges

    direct =
      Map.new(stop, fn
        {k, v} when is_binary(v) -> {k, String.replace(v, "CSeq: 94", "CSeq: 93")}
        field -> field
      end)

    assert review(pairs([setup, play, direct])) ==
             {:ok, %{@fixture["report"] | "commands" => ~w(SETUP PLAY TEARDOWN)}}

    for broken <- [
          [],
          [setup],
          [setup, play],
          [setup, play, pause],
          [setup, play, stop],
          [setup, play, play, stop],
          [setup, play, pause, stop, stop],
          [setup, pause, play, stop]
        ] do
      refused(pairs(broken), "protocol_error")
    end

    assert review(@capture) == @result
  end

  test "compares the pin, role and capture format before reading private evidence" do
    assert {:ok, @pin} = Registration.new(@pin, @limits)

    for {pin, descriptor, reason} <- [
          {nil, @descriptor, "unsupported_profile"},
          {RTP.registration(), @descriptor, "unsupported_profile"},
          {Map.delete(@pin, "vector_ref"), @descriptor, "invalid_input"},
          {put_in(@pin, ["vector_ref", "sha256"], String.duplicate("2", 64)), @descriptor,
           "stale_basis"},
          {@pin, %{@descriptor | "direction" => "send"}, "unsupported_profile"},
          {@pin, %{@descriptor | "requires" => [@pin["vector_ref"]]}, "unsupported_format"},
          {@pin, tracks([%{@track | "role" => "urn:example:different"}]), "unsupported_format"},
          {@pin, tracks([%{@track | "maximum_frame_bytes" => 2047}]), "unsupported_format"},
          {@pin,
           tracks([
             %{
               @track
               | "clock" => %{"epoch" => @approval["clock_epoch"], "rate_n" => 1, "rate_d" => 1}
             }
           ]), "unsupported_format"},
          {@pin, tracks([@track, %{@track | "id" => String.duplicate("3", 32)}]),
           "unsupported_format"}
        ] do
      assert RTSP.review(pin, descriptor, @limits, :unavailable, :unavailable) == error(reason)
    end
  end

  test "binds the private token and destination to one observed service and approved descriptor" do
    for field <- ~w(id custody_ref revision) do
      assert review(@capture, Map.put(@approval, field, @canary)) == error("stale_basis")
    end

    for field <- ~w(profile_token uri) do
      refused(put_in(@capture, ["media", field], @canary), "stale_basis")
    end

    refused(%{@capture | "media" => nil}, "unsupported_profile")

    for {field, replacement} <- [
          {"service", "onvif.media@25.12"},
          {"protocol", "RtspUnicast"},
          {"protocol", "RtspOverHttp"},
          {"protocol", "RtspsUnicast"}
        ] do
      refused(put_in(@capture, ["media", field], replacement), "unsupported_profile")
    end

    for {i, side} <- [
          {0, "request"},
          {1, "request"},
          {1, "response"},
          {2, "request"},
          {3, "request"}
        ] do
      refused(change(i, side, "sample", @canary), "stale_basis")
    end
  end

  test "each input is closed, including the service and all receipts" do
    for bad <- [
          nil,
          :unknown,
          %{__struct__: __MODULE__},
          %{},
          Map.put(@capture, "extra", @canary),
          pairs(nil),
          pairs([nil | tl(@exchanges)]),
          pairs([hd(@exchanges) | :bad_tail]),
          update_in(@capture, ["media"], &Map.delete(&1, "profile_token")),
          update_in(@capture, ["exchanges", Access.at(2)], &Map.put(&1, "other", @canary)),
          put_in(@capture, ["exchanges", Access.at(1), "sent_at", "monotonic_us"], "-0"),
          put_in(
            @capture,
            ["exchanges", Access.at(1), "received_at", "monotonic_us"],
            "9223372036854775808"
          )
        ] do
      refused(bad, "invalid_input")
    end

    for bad <- [
          nil,
          %{},
          %{"__struct__" => @canary},
          %{__struct__: __MODULE__},
          Map.delete(@approval, "uri"),
          Map.put(@approval, "extra", @canary)
        ] do
      assert review(@capture, bad) == error("invalid_input")
    end

    for {field, value} <- [
          {"track", ".."},
          {"track", "a/b"},
          {"clock_epoch", String.duplicate("A", 32)},
          {"profile_token", false},
          {"track", String.duplicate("x", 65)}
        ] do
      assert review(@capture, Map.put(@approval, field, value)) == error("invalid_input")
    end
  end

  test "admits only a canonical private presentation with complete path segments" do
    for uri <- [
          nil,
          "rtsp://192.0.2.1:8554/",
          "rtsp://192.0.2.1:8554/sample",
          "rtsps://192.0.2.1:8554/sample/",
          "rtsp://192.0.2.1:8554/a//b/",
          "rtsp://192.0.2.1:8554/./",
          "rtsp://192.0.2.1:8554/%2f/",
          "rtsp://user:#{@canary}@192.0.2.1:8554/sample/",
          @approval["uri"] <> "?q",
          @approval["uri"] <> "#tag",
          "rtsp://192.0.2:8554/sample/",
          "rtsp://192.0.2.999:8554/sample/",
          "rtsp://192..2.1:8554/sample/",
          "rtsp://0192.0.2.1:8554/sample/",
          "rtsp://192.0.2.1:00/sample/",
          "rtsp://192.0.2.1:0/sample/",
          "rtsp://192.0.2.1:65536/sample/"
        ] do
      assert review(@capture, %{@approval | "uri" => uri}) == error("invalid_input")
    end

    base = "rtsp://192.0.2.1:65535/" <> String.duplicate("x", 64) <> "/"
    exact = String.pad_trailing(base, 127, "a") <> "/"
    assert byte_size(exact) == 128
    assert reroute(exact) == @result
    assert reroute(String.slice(exact, 0, 127) <> "b/") == error("invalid_input")
  end

  test "refuses a second protocol, UDP or another channel even if both peers agree" do
    for i <- 0..3, side <- ~w(request response) do
      refused(change(i, side, "RTSP/1.0", "RTSP/2.0"), "unsupported_profile")
    end

    for other <- [
          "RTP/AVP;unicast;client_port=9000-9001",
          "RTP/AVP/TCP;unicast;interleaved=2-3",
          "RTP/AVP/TCP;multicast;interleaved=0-1"
        ] do
      expected = "RTP/AVP/TCP;unicast;interleaved=0-1"

      for side <- ~w(request response) do
        refused(change(0, side, expected, other), "unsupported_profile")
      end

      refused(replace_all(@capture, expected, other), "unsupported_profile")
    end
  end

  test "refuses authentication fields and non-successes without echo or retry" do
    for header <- ~w(Authorization Proxy-Authorization WWW-Authenticate Proxy-Authenticate),
        side <- ~w(request response) do
      refused(add_header(1, side, header <> ": " <> @canary), "unauthorized")
    end

    for status <- [401, 403, 407] do
      refused(change(2, "response", "200 OK", "#{status} #{@canary}"), "unauthorized")
    end

    for status <- [301, 302, 404, 454, 461, 500] do
      refused(change(1, "response", "200 OK", "#{status} #{@canary}"), "protocol_error")
    end

    assert review(@capture) == @result
  end

  test "rejects duplicate or folded fields, bodies, unknown extensions and incomplete framing" do
    for extra <- [
          "CsEq: 92",
          "CSeq: 92",
          "Session: a1b2c3",
          "Range: npt=0.000-",
          "Content-Length: 1",
          "Content-Length: 00",
          "X-Extension: " <> @canary,
          " User-Agent: folded",
          "User-Agent:",
          "User-Agent:  space",
          "User-Agent: b\tad",
          "User-Agent: ü",
          "broken"
        ] do
      refused(add_header(1, "request", extra), "protocol_error")
    end

    assert review(add_header(1, "request", "User-Agent: " <> String.duplicate("x", 128))) == @result

    refused(
      add_header(1, "request", "User-Agent: " <> String.duplicate("x", 129)),
      "protocol_error"
    )

    refused(add_header(1, "response", "User-Agent: client"), "protocol_error")

    for bad <- [
          "no start line",
          "rtsp\r\n\r\n",
          "a b c\r\n\r\n",
          "RTSP/1.0 200 OK\r\n\r\n",
          String.replace(hd(@exchanges)["request"], "\r\n", "\n"),
          hd(@exchanges)["request"] <> @canary,
          hd(@exchanges)["request"] <> hd(@exchanges)["request"]
        ] do
      refused(set(0, "request", bad), "protocol_error")
    end

    refused(set(0, "response", "invalid\r\n\r\n"), "protocol_error")
    refused(set(0, "response", "RTSP/1.0 200 OK\r\nCSeq: 91\r\n\r\n"), "protocol_error")
    refused(add_header(3, "request", "Transport: x"), "protocol_error")
  end

  test "checks each message byte ceiling before the wire grammar" do
    for side <- ~w(request response) do
      refused(set(1, side, String.duplicate("a", 2048)), "protocol_error")

      for bad <- ["", 0, nil, <<255>>, "a\0b", String.duplicate("x", 2049)] do
        refused(set(1, side, bad), "invalid_input")
      end
    end
  end

  test "sequence numbers agree, advance exactly once and never wrap" do
    for side <- ~w(request response) do
      refused(change(2, side, "CSeq: 93", "CSeq: 97"), "protocol_error")
      refused(change(0, side, "CSeq: 91\r\n", ""), "protocol_error")
    end

    for bad <- ["0", "091", "91x", "+91", "2147483648", "12345678901234567890"] do
      refused(replace_all(@capture, "CSeq: 91", "CSeq: " <> bad), "protocol_error")
    end

    refused(change(1, "response", "cseq: 92", "cseq: 91"), "protocol_error")
    assert review(renumber(1)) == @result
    assert review(renumber(2_147_483_644)) == @result
    refused(renumber(2_147_483_645), "protocol_error")
  end

  test "correlates session, range, RTP source and canonical counters" do
    for i <- 1..3, side <- ~w(request response) do
      refused(change(i, side, "a1b2c3", @canary), "protocol_error")
    end

    for bad <- ["", "a;timeout=3", "a*b", String.duplicate("s", 65)] do
      refused(replace_all(@capture, "a1b2c3", bad), "protocol_error")
    end

    assert review(replace_all(@capture, "a1b2c3", String.duplicate("a", 64))) == @result

    for timeout <- ["0", "01", "3601", "-1", "1;timeout=2"] do
      refused(change(0, "response", "timeout=15", "timeout=" <> timeout), "protocol_error")
    end

    assert {:ok, %{"timeout_seconds" => 3600}} =
             review(change(0, "response", "timeout=15", "timeout=3600"))

    for {original, bad} <- [
          {"npt=0.000-", "npt=2-"},
          {"seq=65535", "seq=65536"},
          {"rtptime=4294967295", "rtptime=4294967296"},
          {"rtptime=4294967295", "rtptime=+7"},
          {";rtptime=4294967295", ""},
          {";seq=65535", ";seq=00"}
        ] do
      refused(change(1, "response", original, bad), "protocol_error")
    end
  end

  test "compares every request and response instant with one epoch and its predecessor" do
    for i <- 0..3, field <- ~w(sent_at received_at) do
      lost =
        put_in(
          @capture,
          ["exchanges", Access.at(i), field, "clock_epoch"],
          String.duplicate("e", 32)
        )

      refused(lost, "clock_lost")
    end

    refused(stamp(@capture, 0, "received_at", -1001), "clock_lost")
    refused(stamp(@capture, 1, "sent_at", -1), "clock_lost")
    assert review(stamp(@capture, 1, "sent_at", 0)) == @result
  end

  test "each method, the lease and the negotiated timeout have exclusive microsecond deadlines" do
    for {i, window} <- [{0, "startup_ms"}, {1, "control_ms"}, {2, "control_ms"}, {3, "cleanup_ms"}] do
      start = String.to_integer(Enum.at(@exchanges, i)["sent_at"]["monotonic_us"])
      limit = start + @limits[window] * 1000
      later = shift_after(i, limit)
      assert review(stamp(later, i, "received_at", limit - 1)) == @result
      refused(stamp(later, i, "received_at", limit), "deadline")
    end

    lease = Map.put(@limits, "max_lease_ms", 5)
    assert review(stamp(@capture, 3, "received_at", 3999), @approval, lease) == @result
    assert review(stamp(@capture, 3, "received_at", 4000), @approval, lease) == error("deadline")

    late = stamp(@capture, 3, "sent_at", 15_001_900)
    assert review(stamp(late, 3, "received_at", 15_001_999)) == @result
    refused(stamp(late, 3, "received_at", 15_002_000), "deadline")
  end

  test "private metadata fits the exact byte, node and depth limits" do
    c = add_header(2, "request", "User-Agent: " <> String.duplicate("x", 128))
    bytes = byte_size(JSON.encode!(c))
    assert bytes > byte_size(JSON.encode!(@pin))

    for {axis, limit} <- [{"max_control_bytes", bytes}, {"max_depth", 5}, {"max_nodes", 44}] do
      assert review(c, @approval, Map.put(@limits, axis, limit)) == @result
      assert review(c, @approval, Map.put(@limits, axis, limit - 1)) == error("invalid_input")
    end
  end

  defp review(capture, approval \\ @approval, limits \\ @limits) do
    RTSP.review(@pin, @descriptor, limits, approval, capture)
  end

  defp refused(capture, code), do: assert(review(capture) == error(code))
  defp error(code), do: {:error, %{"code" => code, "path" => []}}
  defp tracks(values), do: %{@descriptor | "tracks" => values}
  defp pairs(values), do: %{@capture | "exchanges" => values}
  defp set(i, field, value), do: put_in(@capture, ["exchanges", Access.at(i), field], value)

  defp change(i, field, from, to) do
    update_in(@capture, ["exchanges", Access.at(i), field], fn value ->
      assert String.contains?(value, from)
      String.replace(value, from, to)
    end)
  end

  defp add_header(i, side, field), do: change(i, side, "\r\n\r\n", "\r\n" <> field <> "\r\n\r\n")

  defp replace_all(value, from, to) do
    value
    |> JSON.encode!()
    |> String.replace(from, to)
    |> JSON.decode!()
  end

  defp reroute(uri) do
    review(replace_all(@capture, @approval["uri"], uri), %{@approval | "uri" => uri})
  end

  defp renumber(start) do
    Enum.reduce(0..3, @capture, fn i, capture ->
      capture
      |> replace_all("CSeq: #{91 + i}", "CSeq: #{start + i}")
      |> replace_all("cseq: #{91 + i}", "cseq: #{start + i}")
    end)
  end

  defp stamp(capture, i, field, us) do
    put_in(capture, ["exchanges", Access.at(i), field, "monotonic_us"], Integer.to_string(us))
  end

  defp shift_after(i, limit) do
    Enum.reduce((i + 1)..3//1, @capture, fn j, capture ->
      capture
      |> stamp(j, "sent_at", limit)
      |> stamp(j, "received_at", limit)
    end)
  end
end
