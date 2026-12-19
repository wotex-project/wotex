defmodule WotexStreamsArchiveConsumer.Player do
  @moduledoc false

  alias Wotex.Streams.{Sendspin, Session}

  @base "urn:wotex:streams:sendspin:player"
  @role "urn:wotex:streams:audio"
  @limits %{
    "max_sessions" => 1,
    "max_streams" => 1,
    "max_control_bytes" => 4096,
    "max_depth" => 10,
    "max_nodes" => 256,
    "max_frame_bytes" => 4800,
    "max_stream_queue_bytes" => 4800,
    "max_total_queue_bytes" => 4800,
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
      %{"id" => @base <> name, "version" => "1.0.0", "sha256" => Map.fetch!(inputs, key)}
    end

    %{
      "profile" => ref.("", "schema"),
      "implementation_ref" => ref.(":implementation", "implementation"),
      "vector_ref" => ref.(":vectors", "vectors"),
      "roles" => [@role],
      "directions" => ["receive"],
      "operations" => ~w(close open renew start status),
      "format_contracts" => [ref.(":pcm", "schema")],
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
      "connection_ref" => id(n, 11),
      "helper_ref" => id(n, 12),
      "server_ref" => id(n, 13),
      "player_ref" => id(n, 14),
      "pairing_ref" => id(n, 15),
      "group_ref" => id(n, 16),
      "source_ref" => id(n, 17),
      "stream_ref" => id(n, 18),
      "clock_ref" => id(n, 19),
      "server_clock_epoch" => id(n, 20)
    }
  end

  # Inputs come from two disposable SDK peers. Keep raw peer identifiers,
  # native group identifiers and all credentials out of the replay.
  @spec observation(pos_integer(), map(), map()) :: map()
  def observation(n, sdk, view) do
    %{
      "clients" => 1,
      "formats" => 1,
      "online" => true,
      "connected" => true,
      "encrypted" => true,
      "legacy" => false,
      "same_player" => true,
      "same_server" => true,
      "announced" => true,
      "report" => report,
      "roles" => roles,
      "header" => false
    } = view

    ^report = view["playback"]
    ^roles = view["negotiated"]
    refs = association(n)

    group =
      if view["same_group"] and view["group_count"] == 1, do: refs["group_ref"], else: id(n, 21)

    members = for same <- view["members"], do: if(same, do: refs["player_ref"], else: id(n, 22))

    %{
      "association" => %{refs | "group_ref" => group},
      "connection" => %{
        "helper" => sdk["name"] <> "-" <> view["helper"],
        "core" => sdk["core"],
        "state" => "connected",
        "pattern" => sdk["pattern"],
        "suite" => view["suite"],
        "pairing" => if(view["paired"] and view["long_term"], do: "long_term", else: "unknown"),
        "activities" => view["activities"],
        "active_roles" => roles
      },
      "group" => %{
        "members" => members,
        "state" => report,
        "source" => if(view["source"], do: "exclusive", else: "lost"),
        "takeover" => if(view["available"], do: "none", else: "withdrawn")
      },
      "player" => %{
        "clock" => if(view["synchronized"], do: "synchronized", else: "unknown"),
        "availability" => if(view["available"], do: "available", else: "unavailable"),
        "buffer_capacity" => view["capacity"],
        "required_lead_time_ms" => view["lead"],
        "min_buffer_ms" => view["minimum"],
        "output_delay_ms" => view["delay"]
      },
      "stream" => %{
        "starts" => view["starts"],
        "clears" => view["clears"],
        "ends" => view["ends"],
        "codec" => view["codec"],
        "codec_header" => nil,
        "sample_rate" => view["rate"],
        "channels" => view["channels"],
        "bit_depth" => view["bits"]
      }
    }
  end

  @spec options(map(), pos_integer(), (-> integer()), Sendspin.ports()) :: map()
  def options(pin, n, now, ports) do
    clock = %{"epoch" => id(n, 20), "rate_n" => 1_000_000, "rate_d" => 1}

    track = %{
      "id" => id(0, 1),
      "role" => @role,
      "format_ref" => hd(pin["format_contracts"]),
      "maximum_frame_bytes" => 4800,
      "clock" => clock
    }

    d = %{
      "format" => "wotex.stream@1",
      "id" => id(0, 2),
      "revision" => "1",
      "direction" => "receive",
      "tracks" => [track],
      "requires" => [],
      "custody_ref" => "private-player",
      "profile" => pin["profile"]
    }

    basis = id(n, 10)

    approval = %{
      "association" => association(n),
      "descriptor" => d,
      "basis" => basis,
      "session_epoch" => id(n, 7),
      "stream_epoch" => id(n, 8),
      "clock_epoch" => id(n, 9)
    }

    s = %{
      "stream_id" => track["id"],
      "stream_epoch" => id(n, 8),
      "delivery" => "not_established",
      "format_ref" => track["format_ref"],
      "source_clock" => clock,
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

    {:ok, config} = Sendspin.install(pin, d, @limits, approval, ports)

    Map.merge(config, %{
      limits: @limits,
      descriptor: d,
      initial_status: status,
      basis: basis,
      producer: self(),
      owner: self(),
      receiver: self(),
      restart: :temporary,
      clock: fn -> {id(n, 9), now.()} end,
      clock_epoch: id(n, 9),
      lease_ms: 30_000,
      guard: fn _ -> {:ok, basis, now.() + 40_000_000} end,
      next_epochs: fn _ -> :error end
    })
  end

  @spec command(pid(), pos_integer(), pos_integer(), String.t(), integer()) :: Session.reply()
  def command(pid, n, seq, op, now) do
    Session.control(pid, %{
      "operation" => op,
      "request_id" => "op-#{seq}",
      "request_sequence" => to_string(seq),
      "expected_session_epoch" => id(n, 7),
      "deadline_us" => to_string(now + 2_000_000),
      "payload" => if(op == "renew", do: %{"lease_ms" => 3000}, else: %{})
    })
  end

  @spec offer(pid(), pos_integer(), binary(), integer()) :: Session.reply()
  def offer(pid, n, packet, received) do
    receipt = %{"clock_epoch" => id(n, 9), "monotonic_us" => to_string(received)}
    Sendspin.ingest(pid, packet, id(n, 11), id(n, 8), receipt)
  end

  @spec payload(0 | 1) :: binary()
  def payload(n) do
    for i <- (n * 1200)..(n * 1200 + 1199), into: <<>>, do: <<i::little-16, -i::little-16>>
  end

  defp id(n, k), do: String.pad_leading(to_string(n * 100 + k), 32, "0")
end
