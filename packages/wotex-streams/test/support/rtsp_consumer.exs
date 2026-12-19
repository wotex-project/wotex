defmodule WotexStreamsArchiveConsumer.RTSPTest do
  @moduledoc false

  use ExUnit.Case

  alias Wotex.Streams.{Registration, RTSP}

  @inputs JSON.decode!(File.read!(Path.join(__DIR__, "inputs.json")))
  @base "urn:wotex:streams:rtsp:review"
  @role "urn:wotex:streams:rtsp-control"
  @uri "rtsp://127.0.0.1:54128/offline/"
  @token "sample-only"
  @epoch String.duplicate("f", 32)

  setup do
    pin = approved_pin()
    assert RTSP.registration() == pin
    assert {:ok, ^pin} = Registration.new(pin, limits())

    for directory <- ~w(schemas vectors) do
      key = if directory == "schemas", do: "schema", else: "vectors"
      bytes = File.read!(Application.app_dir(:wotex_streams, "priv/#{directory}/rtsp.json"))
      assert digest(bytes) == @inputs[key]
    end

    approved = %{
      "id" => String.duplicate("a", 32),
      "revision" => "12",
      "custody_ref" => "private-reference",
      "clock_epoch" => @epoch,
      "profile_token" => @token,
      "uri" => @uri,
      "track" => "trackID=1"
    }

    descriptor =
      Map.merge(Map.take(approved, ~w(id revision custody_ref)), %{
        "format" => "wotex.stream@1",
        "profile" => pin["profile"],
        "direction" => "receive",
        "tracks" => [
          %{
            "id" => String.duplicate("b", 32),
            "role" => @role,
            "format_ref" => hd(pin["format_contracts"]),
            "clock" => nil,
            "maximum_frame_bytes" => 2048
          }
        ],
        "requires" => []
      })

    assert :ok = Registration.check(pin, pin, descriptor, "status", limits())
    bytes = File.read!(Path.join(__DIR__, "rtsp_client.json"))
    assert digest(bytes) == @inputs["client"]

    capture = %{
      "media" => %{
        "service" => "onvif.media2@25.12",
        "protocol" => "RTSP",
        "profile_token" => "sample-only",
        "uri" => "rtsp://127.0.0.1:54128/offline/"
      },
      "exchanges" => JSON.decode!(bytes)["exchanges"]
    }

    %{pin: pin, descriptor: descriptor, approval: approved, capture: capture}
  end

  test "an independent client uses the same destination through teardown", c do
    assert review(c, c.capture) == accepted()

    assert Enum.map(c.capture["exchanges"], &hd(String.split(&1["request"], " "))) ==
             ~w(SETUP PLAY TEARDOWN)

    refute List.keymember?(Application.started_applications(), :wotex_streams, 0)
  end

  test "checks independent pins before inspecting service or credential input", c do
    for field <- ~w(implementation_ref lifecycle_contract parameter_schema profile resource_contract
                    security_contract timing_contract vector_ref) do
      pin = put_in(c.pin, [field, "sha256"], String.duplicate("1", 64))
      assert RTSP.review(pin, c.descriptor, limits(), nil, nil) == refused("stale_basis")
    end

    for replacement <- [
          nil,
          %{
            "service" => "onvif.media2@25.12",
            "protocol" => "RtspMulticast",
            "profile_token" => @token,
            "uri" => @uri
          }
        ] do
      assert review(c, Map.put(c.capture, "media", replacement)) == refused("unsupported_profile")
    end

    for field <- ~w(profile_token uri) do
      assert review(c, put_in(c.capture, ["media", field], "unapproved")) == refused("stale_basis")
    end
  end

  test "neither an alternate protocol nor a redirect can supply the missing exchange", c do
    alternative = %{
      "request" =>
        "SETUP rtsp://192.0.2.1:8554/control RTSP/2.0\r\nCSeq: 30\r\nUser-Agent: test\r\nTransport: RTP/AVP/TCP;unicast;interleaved=0-1\r\n\r\n",
      "response" =>
        "RTSP/2.0 200 OK\r\nCSeq: 30\r\nServer: example\r\nSession: sample;timeout=30\r\nTransport: RTP/AVP/TCP;unicast;interleaved=0-1\r\n\r\n"
    }

    changed = update_in(c.capture, ["exchanges", Access.at(0)], &Map.merge(&1, alternative))
    assert review(c, changed) == refused("unsupported_profile")

    for side <- ~w(request response) do
      unsupported =
        modify(
          c,
          0,
          side,
          "RTP/AVP/TCP;unicast;interleaved=0-1",
          "RTP/AVP;unicast;client_port=4000-4001"
        )

      assert review(c, unsupported) == refused("unsupported_profile")
    end

    redirect = "RTSP/1.0 302 Found\r\nCSeq: 4\r\nLocation: rtsp://127.0.0.1:9876/other/\r\n\r\n"

    assert review(c, put_in(c.capture, ["exchanges", Access.at(1), "response"], redirect)) ==
             refused("protocol_error")

    assert review(c, modify(c, 1, "request", "offline/", "other/")) == refused("stale_basis")
  end

  test "challenge, substituted session, credentials and reply loss leave no accepted prefix", c do
    challenge = "RTSP/1.0 401 Unauthorized\r\nCSeq: 4\r\nWWW-Authenticate: test\r\n\r\n"

    assert review(c, put_in(c.capture, ["exchanges", Access.at(1), "response"], challenge)) ==
             refused("unauthorized")

    assert review(c, modify(c, 2, "request", "CSeq: 5", "Authorization: canary\r\nCSeq: 5")) ==
             refused("unauthorized")

    assert review(c, modify(c, 1, "response", "DemoSession10", "different")) ==
             refused("protocol_error")

    assert review(c, modify(c, 2, "response", "CSeq: 5", "CSeq: 4")) == refused("protocol_error")

    assert review(c, update_in(c.capture, ["exchanges"], &Enum.take(&1, 2))) ==
             refused("protocol_error")

    assert review(c, c.capture) == accepted()
  end

  test "the last response must precede the previous request plus the idle timeout", c do
    [_, play, _] = c.capture["exchanges"]
    deadline = String.to_integer(play["sent_at"]["monotonic_us"]) + 30_000_000

    just_before =
      put_in(
        c.capture,
        ["exchanges", Access.at(2), "sent_at", "monotonic_us"],
        Integer.to_string(deadline - 2)
      )

    for {delta, outcome} <- [{-1, accepted()}, {0, refused("deadline")}, {1, refused("deadline")}] do
      changed =
        put_in(
          just_before,
          ["exchanges", Access.at(2), "received_at", "monotonic_us"],
          Integer.to_string(deadline + delta)
        )

      assert review(c, changed) == outcome
    end

    changed =
      put_in(
        c.capture,
        ["exchanges", Access.at(1), "received_at", "clock_epoch"],
        String.duplicate("0", 32)
      )

    assert review(c, changed) == refused("clock_lost")
  end

  defp review(c, capture), do: RTSP.review(c.pin, c.descriptor, limits(), c.approval, capture)

  defp modify(c, i, side, from, to) do
    update_in(c.capture, ["exchanges", Access.at(i), side], fn value ->
      assert String.contains?(value, from)
      String.replace(value, from, to)
    end)
  end

  defp accepted do
    {:ok,
     %{
       "format" => "wotex.stream.rtsp.review@1",
       "commands" => ~w(SETUP PLAY TEARDOWN),
       "timeout_seconds" => 30,
       "delivery" => "not_established",
       "clock_trust" => "unknown",
       "remote_tail" => "unknown"
     }}
  end

  defp refused(reason), do: {:error, %{"code" => reason, "path" => []}}

  defp limits do
    %{
      "max_sessions" => 1,
      "max_streams" => 1,
      "max_control_bytes" => 4096,
      "max_depth" => 8,
      "max_nodes" => 100,
      "max_frame_bytes" => 2048,
      "max_stream_queue_bytes" => 2048,
      "max_total_queue_bytes" => 2048,
      "max_pending_controls" => 1,
      "max_retained_originals" => 1,
      "max_pending_events" => 1,
      "max_lease_ms" => 60_000,
      "startup_ms" => 500,
      "control_ms" => 300,
      "cleanup_ms" => 100,
      "guard_poll_ms" => 10,
      "guard_ttl_ms" => 100
    }
  end

  defp approved_pin do
    %{
      "profile" => ref("", "schema"),
      "implementation_ref" => ref(":implementation", "implementation"),
      "vector_ref" => ref(":vectors", "vectors"),
      "roles" => [@role],
      "directions" => ["receive"],
      "operations" => ["status"],
      "format_contracts" => [ref(":control", "schema")],
      "security_contract" => ref(":security_contract", "schema"),
      "timing_contract" => ref(":timing_contract", "schema"),
      "resource_contract" => ref(":resource_contract", "schema"),
      "parameter_schema" => ref(":parameter_schema", "schema"),
      "lifecycle_contract" => ref(":lifecycle_contract", "schema")
    }
  end

  defp ref(suffix, key),
    do: %{"id" => @base <> suffix, "sha256" => @inputs[key], "version" => "1.0.0"}

  defp digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
