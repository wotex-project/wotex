defmodule WotexStreamsArchiveConsumer.Channel do
  @moduledoc false

  alias Wotex.Streams.{Session, WebRTC}

  @base "urn:wotex:streams:webrtc:binary"
  @role "urn:wotex:streams:messages"
  @limits %{
    "max_sessions" => 1,
    "max_streams" => 1,
    "max_control_bytes" => 4096,
    "max_depth" => 10,
    "max_nodes" => 256,
    "max_frame_bytes" => 1024,
    "max_stream_queue_bytes" => 1024,
    "max_total_queue_bytes" => 1024,
    "max_pending_controls" => 1,
    "max_retained_originals" => 4,
    "max_pending_events" => 1,
    "max_lease_ms" => 60_000,
    "startup_ms" => 1500,
    "control_ms" => 1500,
    "cleanup_ms" => 500,
    "guard_poll_ms" => 1000,
    "guard_ttl_ms" => 2000
  }

  @spec pin(map()) :: map()
  def pin(inputs) do
    ref = fn name, key ->
      %{"id" => @base <> name, "version" => "1.0.1", "sha256" => Map.fetch!(inputs, key)}
    end

    %{
      "profile" => ref.("", "schema"),
      "implementation_ref" => ref.(":implementation", "implementation"),
      "vector_ref" => ref.(":vectors", "vectors"),
      "roles" => [@role],
      "directions" => ["receive"],
      "operations" => ~w(close open renew start status),
      "format_contracts" => [ref.(":binary", "schema")],
      "security_contract" => ref.(":security_contract", "schema"),
      "timing_contract" => ref.(":timing_contract", "schema"),
      "resource_contract" => ref.(":resource_contract", "schema"),
      "parameter_schema" => ref.(":parameter_schema", "schema"),
      "lifecycle_contract" => ref.(":lifecycle_contract", "schema")
    }
  end

  @spec association(pos_integer()) :: map()
  def association(n) do
    %{
      "connection_ref" => id(n, 1),
      "negotiation_ref" => id(n, 2),
      "peer_ref" => id(n, 3),
      "local_ref" => id(n, 4),
      "destination_ref" => id(n, 5),
      "pair_ref" => id(n, 6)
    }
  end

  # Normalize only the measurements made by the two private test peers.
  @spec observation(map(), map()) :: map()
  def observation(software, record) do
    %{"browser" => browser, "native-open" => native, "offer" => offer, "answer" => answer} = record

    %{
      "n" => n,
      "channel" => channel,
      "candidates" => [[[local, udp, _, true], [remote, udp, true, true]]],
      "direct" => [[true, true]],
      "certificate_api" => true,
      "authenticated" => true
    } = browser

    %{"n" => ^n, "channel" => ^channel} = native
    [label, protocol, stream, ready, false, true, retries, lifetime] = channel
    [[transport, format]] = offer["profile"]
    [[^transport, ^format]] = answer["profile"]

    for sdp <- [offer, answer] do
      %{"ice_pwd" => true, "ice_ufrag" => true} = sdp
      true = "sha-256" in sdp["algorithms"]
    end

    ["active"] = answer["setup"]
    "complete" = answer["gathering"]

    %{
      "association" => association(n),
      "negotiation" => %{
        "answerer" => software["browser"],
        "offerer" => software["native"],
        "signaling" => browser["signaling"],
        "sections" => length(offer["profile"]),
        "transport" => transport,
        "format" => format,
        "offer_setup" => hd(offer["setup"]),
        "answer_setup" => hd(answer["setup"]),
        "offer_port" => number(offer["sctp"]),
        "answer_port" => number(answer["sctp"]),
        "offer_max" => number(offer["maximum"]),
        "answer_max" => number(answer["maximum"])
      },
      "path" => %{
        "ice" => browser["ice"],
        "nominated" => length(browser["candidates"]),
        "state" => "succeeded",
        "local" => local,
        "remote" => remote,
        "protocol" => udp,
        "servers" => browser["servers"]
      },
      "transport" =>
        Map.merge(Map.take(browser, ~w(connection dtls sctp)), %{
          "role" => "client",
          "fingerprint" => "sha-256-verified"
        }),
      "native" =>
        Map.put(Map.take(native, ~w(connection dtls sctp ice signaling)), "channel", ready),
      "channel" => %{
        "count" => browser["count"],
        "id" => stream,
        "label" => label,
        "protocol" => protocol,
        "state" => ready,
        "opening" => "dcep",
        "order" => "ordered",
        "max_retransmits" => retries,
        "max_lifetime_ms" => lifetime
      }
    }
  end

  @spec options(map(), pos_integer(), function(), function()) :: map()
  def options(pin, n, observe, release) do
    track = %{
      "id" => id(0, 1),
      "role" => @role,
      "format_ref" => hd(pin["format_contracts"]),
      "maximum_frame_bytes" => 1024,
      "clock" => nil
    }

    d = %{
      "format" => "wotex.stream@1",
      "id" => id(0, 2),
      "revision" => "4",
      "direction" => "receive",
      "tracks" => [track],
      "requires" => [],
      "custody_ref" => "private-attachment",
      "profile" => pin["profile"]
    }

    basis = id(n, 10)

    approval = %{
      "association" => association(n),
      "descriptor_id" => d["id"],
      "revision" => d["revision"],
      "custody_ref" => d["custody_ref"],
      "stream_id" => track["id"],
      "basis" => basis,
      "session_epoch" => id(n, 7),
      "stream_epoch" => id(n, 8),
      "clock_epoch" => id(0, 3)
    }

    s = %{
      "stream_id" => track["id"],
      "stream_epoch" => id(n, 8),
      "delivery" => "not_established",
      "format_ref" => track["format_ref"],
      "source_clock" => nil,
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
      "session_id" => d["id"],
      "session_epoch" => id(n, 7),
      "profile" => d["profile"],
      "state" => "ready",
      "streams" => [s],
      "error" => nil
    }

    ports = %{observe: observe, release: release}
    {:ok, config} = WebRTC.install(pin, d, @limits, approval, ports)

    Map.merge(config, %{
      limits: @limits,
      descriptor: d,
      initial_status: status,
      basis: basis,
      producer: self(),
      owner: self(),
      receiver: self(),
      restart: :temporary,
      clock: fn -> {id(0, 3), now()} end,
      clock_epoch: id(0, 3),
      lease_ms: 30_000,
      guard: fn _ -> {:ok, basis, now() + 40_000_000} end,
      next_epochs: fn _ -> :error end
    })
  end

  @spec command(pid(), pos_integer(), pos_integer(), String.t()) :: Session.reply()
  def command(pid, n, seq, op) do
    Session.control(pid, %{
      "operation" => op,
      "request_id" => "op-#{seq}",
      "request_sequence" => to_string(seq),
      "expected_session_epoch" => id(n, 7),
      "deadline_us" => to_string(now() + 2_000_000),
      "payload" => if(op == "renew", do: %{"lease_ms" => 3000}, else: %{})
    })
  end

  @spec frame(pos_integer(), non_neg_integer(), binary()) :: map()
  def frame(n, seq, bytes) do
    %{
      "stream_id" => id(0, 1),
      "stream_epoch" => id(n, 8),
      "sequence" => to_string(seq),
      "received_at" => %{"clock_epoch" => id(0, 3), "monotonic_us" => to_string(now())},
      "flags" => [],
      "source_ticks" => nil,
      "payload" => bytes
    }
  end

  @spec now() :: integer()
  def now, do: System.monotonic_time(:microsecond)
  defp id(n, k), do: String.pad_leading(to_string(n * 100 + k), 32, "0")
  defp number([text]), do: String.to_integer(text)
  defp number([]), do: nil
end
