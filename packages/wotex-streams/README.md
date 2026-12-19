# WoTEx Streams

Use `Wotex.Streams` to validate an explicitly supplied stream description,
frame or delivery report before handing it to a consumer. The optional package
has no application callback, media engine or default protocol connection.

WoTEx Streams 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

## Installation

Use `{:wotex_streams, "~> 0.1.0"}` when that version is available, or select
the library directory from a pinned source revision.

## Validating a frame

Supply string-keyed maps. The package includes a small example with a hex
fixture for the binary payload.

```elixir
path = Application.app_dir(:wotex_streams, "priv/vectors/session.json")
v = JSON.decode!(File.read!(path))
{:ok, limits} = Wotex.Streams.Limits.new(v["limits"])
{:ok, description} = Wotex.Streams.Descriptor.new(v["descriptor"], limits)
frame = Map.put(v["frame"], "payload", Base.decode16!(v["payload_hex"]))
{:ok, checked} = Wotex.Streams.Frame.new(frame, description, limits)
```

The example retains the sender's ticks and the receiver's monotonic clock
separately. A consumer must resolve any clock correlation and decide how to
handle gaps. A successful validation grants no permission to open a source.

## Checking a stream profile

Keep a consumer-approved pin separately from the installed registration.
`Wotex.Streams.Registration.new/2` validates the registration as bounded
metadata. Use `Registration.check/5` before resolving private source details.

```elixir
alias Wotex.Streams.{Registration, RTP}

:ok = Registration.check(pin, RTP.registration(), descriptor, "open", limits)
```

This checks the exact references, required contracts, direction, all track
roles and formats and one operation. A matching pin does not authorize an
open. The selected binding checks the concrete track combination, clocks
and parameters. The consumer owns source policy and implementation approval.

## Supervising delivery

Use `Wotex.Streams.Session.child_spec/1` under a consumer supervisor.
Supply local owner, producer and receiver pids and a temporary restart
policy. The installed binding implements `Wotex.Streams.Binding`. It owns
private handles beyond the lifetime of a single callback worker. Its local
release procedure must tolerate loss of the owner at any point.

Only the owner issues `Wotex.Streams.Session.control/2` and
`Wotex.Streams.Session.send_frame/2`. Open prepares the session. Start
admits delivery under the current guard. Renew changes only the local lease.
The producer calls `Wotex.Streams.Session.ingest/2`. After releasing a received
buffer the receiver calls `Wotex.Streams.Session.release/2` with its exact
token. The local profile reserves one call at a time and returns a capacity
error on contention. A caller must reconcile an unknown handoff before
issuing any new control.

The host checks the size of the proposed transition result before calling
the binding. Keep integer fields exact in installed descriptors and release
receipts. If cleanup is unconfirmed, hold the exclusive grant until the
consumer verifies release. For each direction and stream epoch, only a
repeat of the latest accepted sequence increments the duplicate count.

## Receiving a paired Sendspin stream

Use `Wotex.Streams.Sendspin` for one existing core v1 connection with
[aiosendspin 10.0.2](https://pypi.org/project/aiosendspin/10.0.2/).
The host owns the paired software peers, exclusive buffered source,
single-player group and clock filter. Keep all credentials, native
identifiers and playback resources in that host.

```elixir
ports = %{observe: observe, project: project, release: release}
{:ok, config} = Wotex.Streams.Sendspin.install(pin, descriptor, limits, approval, ports)
child = Wotex.Streams.Session.child_spec(Map.merge(options, config))
```

See `priv/vectors/sendspin.json` for example private references and
track values. Verify the registration independently. Grant the session
exclusive custody before open. Observe current state from both peers
at each guard and project the server timestamp onto the session clock
with the synchronized player filter. Release only this local attachment
on close.

After local start, use `Wotex.Streams.Sendspin.ingest/5` for each
authenticated type-4 body. Preserve the 13-byte header and 1,200 stereo
sample pairs of 16-bit little-endian PCM at 48 kHz. A successful offer
returns timing metadata to the producer. The receiver gets the 4,800
sample bytes and releases normal session credit. The host still owns
the server's full 4,813-byte accounting and any rendering. A change of
pairing, group, source, stream or clock requires fresh approval and new
epochs. Even a group that reports playing can have an ended stream.

## Receiving a WebRTC data channel

Use `Wotex.Streams.WebRTC` with an already open, privately negotiated
channel between a Firefox ESR 153.9.0 browser and an aiortc 1.14.0
native offerer. Only the browser receives through this binding. The
consumer owns the peers, signaling, addresses and credential checks.
No WebRTC stack or signaling server ships with the library.

```elixir
ports = %{observe: observe, release: release}
{:ok, config} = Wotex.Streams.WebRTC.install(pin, descriptor, limits, approval, ports)
child = Wotex.Streams.Session.child_spec(Map.merge(options, config))
```

Use the independent pin and one receive track with the binary format,
a null clock and a 1,024-byte maximum. See `priv/vectors/webrtc.json`
for the approval and observation shapes. Give the started session
exclusive custody before open. On each guard check, collect current
evidence from both peers on their private control paths. Return
`{:ok, observation, until_us}` from `observe.(session_pid, operation)`.
Use the earlier expiry on the session's monotonic clock. Refuse a
missing candidate, changed certificate, unapproved route or failed
native path even if the browser reports a complete message.

After start, call `Wotex.Streams.Session.ingest/2` with a complete
binary message, local sequence, receipt, null ticks and empty flags.
Return `:ok` from `release.(connection_ref, context)` after detaching
that exact session locally. Monitor the session independently. Close
the peers in the host and use fresh approval and epochs for reconnect.

## Reviewing recorded RTSP control messages

`Wotex.Streams.RTSP` checks a single offline RTSP 1.0 exchange.
Keep an independently approved destination and Media2 profile token.
Supply the observed service record and the complete request and response
bytes for SETUP, PLAY, optional PAUSE and TEARDOWN. The selected transport
uses interleaved RTP and RTCP on channels 0 and 1.

```elixir
{:ok, report} =
  Wotex.Streams.RTSP.review(pin, descriptor, limits, approval, capture)
```

Compare the installed registration with an independent pin before
accessing the capture. Use a single clockless control track of 2,048
bytes. See `priv/vectors/rtsp.json` for the private input shapes. Keep
the URI, session identifier and messages out of logs. The report covers
the supplied control records only. It cannot confirm packet delivery,
authenticate the peer or authorize another PLAY.

## Reading offline RTP packets

`Wotex.Streams.RTP` accepts a single authorized, plain, offline media source.
The producer separates RTP and RTCP and supplies a monotonic receipt for each
packet. Use the registration from an independently approved build as the pin.
The consumer retains the source mapping and any authorization policy.

Receiver profile 1.0.1 counts repeats of the last accepted RTP sequence
in `duplicate_frames`. An older sequence leaves that count unchanged.
Both return `original_retired` without consuming credit. Recheck the
registration before replacing a 1.0.0 pin.

```elixir
{:ok, config} = Wotex.Streams.RTP.install(pin, descriptor, limits, source)
options = Map.merge(host_options, config)
{:ok, pid} = Supervisor.start_child(supervisor, Wotex.Streams.Session.child_spec(options))
{:ok, _} = Wotex.Streams.Session.control(pid, open)
{:ok, _} = Wotex.Streams.Session.control(pid, start)
{:ok, report} = Wotex.Streams.RTP.ingest(pid, :rtcp, compound, peer, epoch, receipt)
{:ok, delivery} = Wotex.Streams.RTP.ingest(pid, :rtp, bytes, peer, epoch, next_receipt)
```

The example assumes the same process owns the session and supplies packets.
The receiver must release the frame token. Use an explicit close original
when done. The source clock and any RTCP correlation remain untrusted.
Packet acceptance says nothing about a decoder, renderer or physical output.
