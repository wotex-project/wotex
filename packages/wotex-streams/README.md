# Wotex Streams

Receive audio, sensor and other data streams with fixed limits on memory and time.

A camera or sensor can send faster than your program can work. This package hands you one
frame at a time, waits until you are done with it, and counts what was lost. It stops when
your permission ends or a process disappears.

The two camera profiles connect only after an authorized open. Use the cleartext
profile on loopback or the separately pinned TLS profile for an approved server.
Your application owns connections for the other profiles. The library never
plays, records or decodes media.

## What it can read

| Source | Module | Tested with |
| --- | --- | --- |
| Loopback RTSP camera | `Wotex.Streams.LiveCamera` | One H.264 single-NAL track over interleaved TCP at 90 kHz |
| RTSP over TLS 1.3 | `Wotex.Streams.SecureCamera` | One interleaved H.264 track with single units, aggregates and fragments |
| Recorded RTP packets, not encrypted | `Wotex.Streams.RTP` | Payload type 96 at 48 kHz |
| Binary messages on a WebRTC data channel | `Wotex.Streams.WebRTC` | Firefox ESR 153.9.0 and aiortc 1.14.0 |
| A Sendspin audio player stream | `Wotex.Streams.Sendspin` | aiosendspin 10.0.2 |
| A recorded RTSP conversation, only to check it | `Wotex.Streams.RTSP` | Interleaved RTP and RTCP |

For another source, write a `Wotex.Streams.Binding`.

## Installation

Wotex Streams 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_streams, "~> 0.1"}
  ]
end
```

## Run a loopback camera

For a complete working session run `mix pkg wotex-streams test test/wotex/streams/live_camera_test.exs`
from the repository root. The test starts its own software camera on a free loopback
port and verifies outbound requests, payload bytes and socket closure.

Use an isolated simulator. Pin `LiveCamera.registration/0` independently. Use a
receive descriptor with one camera role and format from that pin, a 90000/1 clock,
an empty `requires` list and a maximum frame size of 1,188 bytes.

```elixir
alias Wotex.Streams.{LiveCamera, Session}

start_camera = fn supervisor, pin, options ->
  route = %{"uri" => "rtsp://127.0.0.1:8554/camera/", "track" => "video",
            "ssrc" => 16_909_060, "cname" => "test"}
  child = LiveCamera.child_spec(%{owner: options.owner, id: options.descriptor["id"]})

  with {:ok, config} <- LiveCamera.install(pin, options.descriptor, options.limits, route),
       {:ok, producer} <- DynamicSupervisor.start_child(supervisor, child) do
    basis = LiveCamera.basis(options.descriptor, route)
    config = Map.merge(config, %{producer: producer, basis: basis})
    session = Session.child_spec(Map.merge(options, config))

    case DynamicSupervisor.start_child(supervisor, session) do
      {:ok, pid} -> {:ok, pid}
      error ->
        DynamicSupervisor.terminate_child(supervisor, producer)
        error
    end
  end
end
```

Pass the supervisor, saved pin and session options to `start_camera`. As in the example
below, supply the clock, owner, receiver, initial status, lease and epochs. The guard must confirm the same basis on every operation. Send `open` then `start`
using `Session.control/2`. Each frame contains a single NAL unit. Release its token
promptly. Withheld credit ends reception after one second. Send `stop` after the
last release for a confirmed TEARDOWN, then `close` for local cleanup. On failure,
retire both children and use fresh identities for any new session. There is no
automatic retry. A session lasts at most ten seconds.

## Receive a protected camera stream

Use the same ownership and session steps as the loopback example. Replace
each call to `LiveCamera` with its `SecureCamera` equivalent, including
the registration, installation and basis. Keep both the producer and the
Session private. Bind a single receive track from that registration at
90,000 ticks per second with a maximum frame size of 1,488 bytes.

Pass the configured route to the owner. For example, given the approved
anchor, leaf digest and a zero-argument credential resolver, use

```elixir
camera_route = fn ca_der, leaf_sha256, resolve ->
  %{
    "uri" => "rtsps://192.0.2.1:8322/video",
    "track" => "trackID=0",
    "offer" => "avp",
    "ca_der" => ca_der,
    "certificate_sha256" => leaf_sha256,
    "credentials" => resolve
  }
end
```

The IP must match a certificate subject alternative name. Pin the leaf
as 64 lowercase hexadecimal characters. The producer calls `resolve`
after certificate verification for each authorized request. Return
`{:ok, username, password}` for that request only. Keep the route,
credentials and callbacks out of logs.

Select `"avp"` for an AVP description. Use `"tls-interleaved"` only
when the approved server also offers separate secure media and explicitly
accepts all media inside the same authenticated TLS connection. Both
options require TLS for every byte. Neither provides SRTP.

Release each token promptly. A frame carries one RTP payload. A payload
can hold several NAL units or a fragment of one. Use the sequence and
timing observations for loss and ordering. Never infer a picture or a
trusted capture time from them. Recheck the source after a lost reply.
Close locally and start a fresh session for any new attempt.

## Read recorded RTP packets

**1. Set the limits.** There are no defaults, so you always know what a stream can use:

```elixir
alias Wotex.Streams.{RTP, Session}

limits = %{
  "max_sessions" => 1,
  "max_streams" => 1,
  "max_frame_bytes" => 1188,
  "max_stream_queue_bytes" => 1188,
  "max_total_queue_bytes" => 1188,
  "max_control_bytes" => 4096,
  "max_depth" => 12,
  "max_nodes" => 1024,
  "max_pending_controls" => 1,
  "max_retained_originals" => 8,
  "max_pending_events" => 8,
  "max_lease_ms" => 60_000,
  "startup_ms" => 1_000,
  "control_ms" => 1_000,
  "cleanup_ms" => 1_000,
  "guard_poll_ms" => 100,
  "guard_ttl_ms" => 1_000
}
```

**2. Describe the stream.** IDs are 32 hexadecimal digits:

```elixir
new_id = fn -> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower) end

registration = RTP.registration()
[role] = registration["roles"]
[format] = registration["format_contracts"]
[session_id, session_epoch, track_id, stream_epoch] = for _ <- 1..4, do: new_id.()
media_clock = %{"epoch" => new_id.(), "rate_n" => 48_000, "rate_d" => 1}

descriptor = %{
  "format" => "wotex.stream@1",
  "id" => session_id,
  "revision" => "1",
  "profile" => registration["profile"],
  "direction" => "receive",
  "custody_ref" => "recording-1",
  "requires" => [],
  "tracks" => [
    %{
      "id" => track_id,
      "role" => role,
      "format_ref" => format,
      "clock" => media_clock,
      "maximum_frame_bytes" => 1188
    }
  ]
}

source = %{"ssrc" => 0x01020304, "peer" => :crypto.strong_rand_bytes(16), "cname" => "recorder"}
{:ok, binding} = RTP.install(registration, descriptor, limits, source)
```

`registration` identifies the exact version of the reader. In a real application, save the
one that you approved, and pass that to `install/4`. A different version is then refused.

**3. Start a session.** `guard` is called again and again while the stream runs. Return
`{:ok, basis, until}` as long as the stream is allowed. `until` must be at least `lease_ms`
in the future when the stream starts, otherwise you get the code `unauthorized`:

```elixir
clock_epoch = new_id.()
now = fn -> System.monotonic_time(:microsecond) end
allowed_until = now.() + 3_600_000_000

options =
  Map.merge(binding, %{
    descriptor: descriptor,
    limits: limits,
    owner: self(),
    producer: self(),
    receiver: self(),
    restart: :temporary,
    clock_epoch: clock_epoch,
    clock: fn -> {clock_epoch, now.()} end,
    basis: "approved by operator",
    guard: fn _operation -> {:ok, "approved by operator", allowed_until} end,
    # Send the command "renew" before this time is over.
    lease_ms: 60_000,
    next_epochs: fn _previous -> raise "RTP recordings are not restarted" end,
    initial_status: %{
      "session_id" => session_id,
      "session_epoch" => session_epoch,
      "profile" => registration["profile"],
      "state" => "ready",
      "error" => nil,
      "streams" => [
        %{
          "stream_id" => track_id,
          "stream_epoch" => stream_epoch,
          "format_ref" => format,
          "source_clock" => media_clock,
          "clock_correlation_ref" => nil,
          "delivery" => "not_established",
          "continuity" => "unknown",
          "queued_bytes" => 0,
          "accepted_bytes" => "0",
          "lost_frames" => "0",
          "duplicate_frames" => "0",
          "last_sequence" => nil,
          "remote_tail" => %{"bound_us" => nil, "ownership" => "unknown"}
        }
      ]
    }
  })

{:ok, supervisor} = DynamicSupervisor.start_link(strategy: :one_for_one)
{:ok, session} = DynamicSupervisor.start_child(supervisor, Session.child_spec(options))

control = fn number, operation ->
  Session.control(session, %{
    "request_id" => "request-#{number}",
    "request_sequence" => Integer.to_string(number),
    "expected_session_epoch" => session_epoch,
    "operation" => operation,
    "payload" => %{},
    "deadline_us" => Integer.to_string(now.() + 1_000_000)
  })
end

{:ok, _} = control.(1, "open")
{:ok, _} = control.(2, "start")
```

**4. Pass in a packet and receive the frame:**

```elixir
packet = <<0x80, 96, 1::16, 960::32, 0x01020304::32, "samples">>
receipt = %{"clock_epoch" => clock_epoch, "monotonic_us" => Integer.to_string(now.())}

{:ok, %{"missing" => 0}} =
  RTP.ingest(session, :rtp, packet, source["peer"], stream_epoch, receipt)

frame =
  receive do
    {:wotex_frame, ^session, token, frame} ->
      # Use the frame here, then make room for the next one.
      :ok = Session.release(session, token)
      frame
  end

"samples" = frame["payload"]
{:ok, _} = control.(3, "close")
```

If you do not release a frame, the next packet returns the code `capacity`. `missing` is
the number of packets that were lost before this one.

## Other sources

`WebRTC` and `Sendspin` work in the same way. Their `install/5` also needs your approval
and functions that look at the connection:

```text
{:ok, binding} = WebRTC.install(registration, descriptor, limits, approval, %{observe: ..., release: ...})
{:ok, binding} = Sendspin.install(registration, descriptor, limits, approval, %{observe: ..., project: ..., release: ...})
```

The [example values](https://github.com/wotex-project/wotex/tree/main/packages/wotex-streams/priv/vectors)
show every field. After a reconnect, start a new session with new IDs.

`RTSP.review/5` needs no session. It checks a complete recorded conversation and returns a
report. It does not prove that media arrived.

## What results mean

- An accepted packet has the right form. It says nothing about who sent it.
- Times in packets come from the sender. Compare them with your own clock carefully.
- After an unknown result, find out what happened before you send another command.
- If cleanup is not confirmed, do not use the connection again until you have checked it.

Errors are `{:error, %{"code" => ..., "path" => ...}}`. They contain no addresses or
packet data.

## Performance

`mix bench --package wotex-streams` measures the readers. Results are in
[`bench/output/`](https://github.com/wotex-project/wotex/tree/main/packages/wotex-streams/bench/output).

## Development

Run commands from the repository root:

```console
mix pkg wotex-streams test test/wotex/streams/rtp_test.exs
mix check.fast --package wotex-streams
mix pkg wotex-streams check --no-retry
```

| Read | For |
| --- | --- |
| [Sessions and values](../../docs/packages/wotex-streams/specs/WST.01-stream-values-and-lifecycle.md) | Every rule for sessions, frames and commands |
| [Loopback camera](../../docs/packages/wotex-streams/specs/WST.03-live-camera.md) · [Protected camera](../../docs/packages/wotex-streams/specs/WST.04-protected-camera.md) | Session limits, packet forms and [optional simulator](https://github.com/wotex-project/wotex/blob/main/packages/wotex-streams/bin/support/camera.md) |
| [Supported sources](../../docs/packages/wotex-streams/specs/WST.02-protocol-profile-allocation.md) | What each source must do |
| [WebRTC](../../docs/packages/wotex-streams/specs/data-channel-v1.md) · [Sendspin](../../docs/packages/wotex-streams/specs/sendspin-player-v1.md) · [RTSP](../../docs/packages/wotex-streams/specs/rtsp-control-v1.md) | Exact versions and checks |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-streams/LICENSE)
