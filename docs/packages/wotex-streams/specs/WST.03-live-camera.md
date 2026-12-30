# WST.03 — Live RTSP camera with interleaved RTP

Version: 0.2.0. Updated: 2026-12-30. Status: implemented.
The loopback simulator and extracted archive exercise this profile.
There is no physical camera or remote transport claim.

## Scope and ownership

Receive a short live stream from an independent software camera on
IPv4 loopback. Use one RTSP 1.0 TCP connection, one video track and
interleaved RTP and RTCP. Deliver one opaque payload per packet. Do not
decode, display, record or infer a complete picture. Preserve the
[offline control reviewer](rtsp-control-v1.md) and
[offline packet reader](WST.02-protocol-profile-allocation.md#selected-receiver-contract-version-101).
Neither registration accepts a live connection.

## Inputs and public results

**WST03-01.** Add `Wotex.Streams.LiveCamera.registration/0` and pure
`install(pin, descriptor, limits, route)`. Return `{:ok, %{binding: binding, profile: profile}}`
for the consumer's session or a [WST.01 error](WST.01-stream-values-and-lifecycle.md#errors-entry-and-acceptance).
Use the [WST.02 registration](WST.02-protocol-profile-allocation.md#profile-allocations)
for `urn:wotex:streams:live-camera` version 1.0.0. Require exact pins,
receive direction, one `urn:wotex:streams:camera-packet` role, one pinned
opaque H.264 packet format, a 90000/1 clock, 1,188-byte payload ceiling
and empty `requires`. Reject different formats before resolving a route.

The consumer supplies a private plain string-key map with exactly
`uri`, `track`, `ssrc` and `cname`. Use the offline URI and track grammar
with host exactly `127.0.0.1`, an explicit port, a nonzero uint32 SSRC
and 1–64 printable ASCII bytes of CNAME. No host lookup, credentials,
redirect, wildcard, query, proxy, authentication fallback or remote access.
Reject duplicate and unknown fields. Use `LiveCamera.basis(descriptor, route)` as the exact reference
for the consumer guard. This returns the SHA-256 digest of the deterministic
Erlang external term encoding of the pair. This narrow cleartext profile requires an isolated
simulator. It must refuse any demand for protected or off-host delivery.

The consumer supervises a temporary camera producer and a temporary
`Wotex.Streams.Session`. Start the dormant producer with
`LiveCamera.child_spec/1` using exactly `owner` (local live pid) and
`id` (descriptor id) in a plain atom-keyed map. Pass its pid as the session
producer. On session initialization bind the two identities once, before
open, and reject a busy producer or mismatched descriptor. The producer
owns the only socket. Its death terminates the session. Session loss
closes the socket even if the owner survives.
Use the existing session control, status, ingestion and release contracts.
No connection on install, child startup, status or dependency load.

## Requirements and transitions

**WST03-02.** Support open, start, status, stop and close. Local renew
does not extend the camera timeout. Start CSeq at 1 and increment by one
per request. Allow one pending request. Apply the tighter of the original
deadline, the WST.01 budgets and these local maxima.

| Operation | Wire exchange | Observable result |
| --- | --- | --- |
| Open, 5,000 ms total | Connect, DESCRIBE the presentation with `Accept: application/sdp`, then SETUP the approved track. | Ready only after both exact replies. No PLAY or payload. |
| Start, 2,000 ms | PLAY the presentation with the negotiated session. | Active after matching success. Preserve the RTP-Info baseline. |
| Status | Local snapshot only. | Report actual counters, epochs, credit and continuity. |
| Stop, 2,000 ms | End delivery, send TEARDOWN once under current authority and check the response. | Retire the camera session. A new play requires fresh open and epochs. |
| Close, at most 1,000 ms | Release the socket, buffers and producer locally in all states. | Distinguish confirmed local cleanup from unknown peer state. |

Use the [RTSP control grammar](rtsp-control-v1.md#message-grammar) for
SETUP, PLAY and TEARDOWN, including exact session, track URL, transport,
range and sequence. DESCRIBE requires a matching 200, CSeq, content type
`application/sdp`, exact Content-Length and optional Content-Base equal to
the approved URI. Limit headers to 2,048 bytes, the SDP body to 4,096
bytes and 32 CRLF lines. Accept one version-zero session with bounded
origin, name and timing, loopback connection, one `m=video 0 RTP/AVP 96`,
`a=rtpmap:96 H264/90000`, `a=fmtp:96 packetization-mode=0` and the exact
relative control segment. Freeze the complete permitted line order and
optional session fields in the entry grammar. Refuse extra destinations,
tracks, transports, duplicate selectors, folded fields or ambiguous lengths.
No automatic downgrade, PAUSE, resume or keepalive. Limit active delivery
to 10 seconds and strictly less than the negotiated session timeout.
Require a fresh grant to start again. Reject stop before changing state
if WST.01 still has outstanding buffers. Once stop is admitted, cease
ingress and require close before opening a successor. Local close remains
available even when a stop cannot be admitted.

**WST03-03.** Parse partial and coalesced TCP reads. A dollar byte at a
message boundary introduces a channel byte and a big-endian uint16 length.
Use channel 0 for 13–1,200 byte RTP and channel 1 for 1–1,200 byte RTCP.
Limit unconsumed input to 8,192 bytes. Reject other channels, excess sizes
before allocation, data before PLAY success and truncated EOF. Enforce
the pinned SSRC and payload type 96. Require RTP v2 with no padding,
extension or contributing sources. Admit one single NAL unit of type
1–23 with a clear forbidden bit. Reject fragmentation and aggregation.
Do not label marker bits as keyframes.

Check the first sequence and timestamp against PLAY. Extend unsigned
16-bit sequence and 32-bit timestamp modulo their widths. Accept forward
sequence steps 1–3,000 and timestamp steps 0–900,000 ticks. Count missing
packets and set `discontinuity`. Drop repeats and older sequences without
advancing the baseline. Count immediate duplicates. Reject ambiguous
half-range steps, bigger forward steps or uint64 overflow. Preserve the
original receipt clock. Check compound sender report and SDES identity
using the WST.02 sender report rules at 90 kHz. Expire the mapping after
five seconds. No trusted wall-clock or receiver feedback claim.

**WST03-04.** Revalidate the guard at every wire handoff and delivery.
Admit at most 512 packets per active interval and 16 unreleased payloads
or 19,008 bytes, subject to tighter session limits. Stop reading at the
credit limit. Continue observing deadlines and role loss. After 1,000 ms
without credit retire with `capacity`. Never block local cancellation on
a peer reply. Refuse excess work before allocation. Release each buffer
once by the matching receiver token. Retain accounting until release or
confirmed retirement.

## Failure and continuation

Preserve WST.01 original ids and deduplication. No automatic reconnect,
retransmit or second PLAY. Invalid framing yields `protocol_error`,
unexpected EOF yields `source_lost`, and a lost reply after a command
handoff leaves its disposition unknown. On expiry, revocation, receiver,
owner or producer loss stop delivery, close locally and fence the retired
epoch. Local cleanup has no authority to send a new command. A missing
release confirmation yields `cleanup_unconfirmed` and blocks reuse.

## Entry and acceptance

Freeze registration, control grammar, segmented byte vectors and expected
payloads in `priv/schemas/live-camera.json` and `priv/vectors/live-camera.json`.
Keep the independently written camera and socket recorder in `test/support/`.
The peer must send known packets on demand over TCP without importing the
production parser. Repeat through an extracted package.

| Case | Requirements | Stimulus and falsifier | Evidence |
| --- | --- | --- | --- |
| WST03-T1 | 01–02 | Change pin, host, role or grant. Count zero connections. On valid open count two requests and no payload until explicit start. | Pure and live |
| WST03-T2 | 02–03 | Split each header and binary prefix at every byte. Coalesce PLAY with media. Compare payload bytes, timestamps and order to the sender. Reject a changed CSeq, route, session, SDP or channel. | Vectors and live |
| WST03-T3 | 03 | Send sequences 65534, 65535, 0, 0, 2, 1 with wrapping timestamps. Require four deliveries, one duplicate, one gap and no late replay. Substitute an SSRC and expire a sender report. | Live |
| WST03-T4 | 03–04 | Hold all credits, release one, then stall. Cancel a second run with a partial packet. Count retained bytes, socket closure and absence of later deliveries. | Live |
| WST03-T5 | 01–04 | Run two cameras. Drop a PLAY reply, revoke a grant, kill each role and lose a TEARDOWN reply separately. Require no retries, independent cleanup and fresh epochs on replacement. | Installed |

## Sources and decisions

Use [RFC 2326 sections 10 and 12](https://www.rfc-editor.org/rfc/rfc2326.html),
[RFC 3550 sections 5–6](https://www.rfc-editor.org/rfc/rfc3550.html),
[RFC 6184 section 5.6](https://www.rfc-editor.org/rfc/rfc6184.html#section-5.6)
and [RFC 4566 section 5](https://www.rfc-editor.org/rfc/rfc4566.html#section-5)
for the selected syntax. These limits define a short software exercise.
Record source commit, package, archive, peer and vector digests, toolchain,
commands, observations and cleanup. Broader media support is outside v1.
