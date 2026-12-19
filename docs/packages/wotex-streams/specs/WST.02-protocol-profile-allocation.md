# WST.02 — Protocol-specific stream profiles and conformance

Version: 0.2.8. Updated: 2026-12-19. Status: accepted target.
Implementation: implemented for the [four selected profiles](../provenance/paired-player-2026-12.md#the-same-archives-across-profiles).
The offline RTP receiver, RTSP control review, binary data channel
and paired player have separate registrations and fixtures.

## Boundary and explicit entry

[WST.01](WST.01-stream-values-and-lifecycle.md) supplies neutral descriptors,
opaque custody, exact epochs, bounded control/frame/queue budgets, current
consumer guards and honest delivery/continuity status. This contract assigns
stream mechanics to exact protocol profiles. It does not declare all streaming
protocols implemented or one universal most-common protocol.

A selected profile MUST have an owning protocol contract before code: exact
standard/source revision, role/direction, discovery/negotiation, security/trust,
parameter and format schemas, packetization/clock rules, supported controls,
timeouts/retry windows, shared resources, cleanup and independent wire vectors.
A package name/version or camera/speaker logo cannot supply a missing field.
Source/codec/helper dependencies are explicit per profile; no broad audio/video
engine becomes a core/Runtime dependency.

## Profile allocations

**WST02-01 — Installed profile.** Registration contains exactly profile reference,
implementation_ref, roles, directions, operations, parameter_schema,
format_contracts, security_contract, timing_contract, resource_contract,
lifecycle_contract and vector_ref. References use WST.01 exact ID/version/digest;
sets are sorted unique. Supplied modules/ports are explicit consumer startup
configuration, never names resolved from this data. A required missing or changed
contract refuses unsupported_profile/stale_basis before private custody resolution.
Role/direction/control/schema are independently checked.

`Wotex.Streams.Registration.new(value, limits)` checks the closed registration
in `priv/schemas/stream.json` against the supplied control byte, node and depth
ceilings. Use nonempty sets. Roles use the absolute URI rule for track roles.
Directions and operations use the descriptor and control vocabularies.
Sort strings in UTF-8 byte order and format references by the binary tuple
`{id, version, sha256}`. Every other field is one exact reference. Return
`{:ok, value}` or the WST.01 `invalid_input` error.

`Registration.check(pin, installed, descriptor, operation, limits)` compares
one independently retained pin with one explicitly installed registration.
It performs no lookup, resolution or callback. On invalid limits or a
malformed descriptor, return `invalid_input`. An absent or different profile
id returns `unsupported_profile`. For matching ids, validate the pin first. A malformed pin returns
`invalid_input`. Differences from a valid pin, including an incomplete
installed record, return `stale_basis`. Compare the descriptor profile with
the pin in the same way, then check direction and required references before
the tracks and operation. Required references must occur exactly among the installed
contracts, implementation or vector. Missing requirements or an unsupported
direction return `unsupported_profile`. An unsupported role or format on
any track returns `unsupported_format`. An unlisted operation returns
`unsupported_operation`. All errors use an empty path.

A result of `:ok` establishes this comparison only. The consumer must obtain
the pin independently and check the actual implementation and contracts.
Each binding checks the allowed combinations of tracks, formats, clocks,
parameters and source policy before open. Checking a registration grants
neither network access nor permission to operate a Thing.

The [installed consumer checks](../provenance/installed-registration-2026-12.md)
show where the generic comparison ends. A track with a supported format
can still fail the selected receiver's clock requirement.

External device profiles map actual model capabilities onto this installed
registration. They cannot invent a stream URI, remote source identity, format,
microphone grant or network trust from a fingerprint. Return private custody
references for sensitive negotiated endpoints; redact URLs/authentication data.
No profile-reader loop enumerates all camera or speaker models.

**WST02-02 — RTP/RTCP.** RFC 3550 provides media packet sequence/timestamp and
RTCP reports; it does not provide reliable delivery or whole-path rendering
guarantees. A qualified RTP profile owns exact payload-type binding, packet
limits, SSRC changes/collisions, sequence/timestamp wrap and reordering windows,
RTCP association/report freshness, transport and any selected security profile.
RTCP source/NTP correlation is retained as protocol information, not proof of
a trusted capture/render clock. SSRC is not a stable authenticated device ID.

Payload remains opaque until an explicit codec/payload-format profile is selected.
Codec-specific fragmentation/reassembly and configuration have exact byte limits
and deadline/loss behavior. Do not guess H.264/PCM/etc. from payload bytes.
Plain RTP and protected SRTP profiles have distinct trust; no security downgrade
is automatic. No receive/drop statistic becomes a frame-render success result.

**WST02-03 — RTSP and ONVIF.** RTSP controls presentation/session establishment;
RTP or another negotiated mechanism carries media. RTSP 1.0 (RFC 2326) and 2.0
(RFC 7826) require separate explicitly qualified profiles; supporting one does not
establish the other. SETUP/PLAY/PAUSE/TEARDOWN/session timeout/authentication and
interleaved/UDP transport rules belong to that exact selected contract.

ONVIF discovery, Media/Media2 configuration, Events and optional PTZ/recording
controls are additional service/binding contracts, not a codec or an assumption
that every camera supports every advertised profile. An ONVIF-returned URI is
private instance evidence, never a publisher-supplied endpoint. Only the selected
supported services are exposed as WoT affordances; unknown controls refuse.
Protocol certification, live streaming, recording and image analysis remain
separate evidence/authority scopes.

For a surveillance assessment, inspect actual ONVIF/RTSP/RTP capabilities first;
ordinary browser delivery is a separate consumer/bridge path. No broad market
share ranking or automatic universal camera support is claimed.

**WST02-04 — WebRTC.** WebRTC is a protocol suite: ICE connectivity, secure media,
DTLS-SRTP key establishment, negotiation and optional SCTP data channels have
distinct contracts. A WebSocket connection or an RTP parser does not establish
WebRTC support. The selected implementation owns congestion/feedback, candidate
handling, trust, channel limits, packet protection and session retirement.

Signaling, TURN/STUN configuration, credentials and allowed destinations are
consumer-owned explicit setup. No public profile enables a relay/proxy or remote
candidate automatically. Application codec/display/inference/recording remain
independent. Browser/native peer and network-path conformance must be tested
before a profile advertises support.

**WST02-05 — Sendspin and device-specific media protocols.** Sendspin's selected
specification defines source/player roles, negotiation, timestamped audio,
clock exchanges and current encryption/pairing requirements. Those protocol
mechanics can be a WoTEx binding. The inspected sendspin-rs server proposal is
unmerged; its protocol parity is an entry audit, not current conformance.
A synchronized-output engine consuming it owns resampling/render tails and
actual cross-device acoustic qualification.

AirPlay/RAOP, Cast and HTTP-pull media require their own exact registrations and
security/session/timing/codec obligations. A helper's DSP/compatibility internals
do not make the whole playback engine a WoTEx responsibility. Adopt only its
declared needed profile with pinned source/notice/custody evidence. Private
credential/pairing channels are required before a helper using secret argv/output
is production-adopted. Native group membership/remote takeover belongs to the
protocol's complete resource/ownership scope, not an inferred brand-wide group.

Classic Bluetooth output, OS audio capture, mixing, tail calibration, audio
decoding/resampling and music/surveillance application workflows belong to the
selected component/host. BLE GATT remains a separate protocol. Recording retention,
object detection and security response policy cannot be encoded as profile-reader
operators or implicitly activated by a negotiated stream.

**WST02-06 — Reuse and failure.** WebSocket/HTTP/MQTT are delivery mechanisms
whose application payload and lifecycle still need exact binding contracts.
A sensor event stream is not automatically a media stream. Share proven bounded
values/custody seams, not one wire protocol across unrelated SDKs.

A changed negotiated format, source/clock epoch, pairing identity, protocol
profile or implementation fences current sessions. Refuse unsupported cells;
never route them to another protocol, decoder or default OS output silently.
Loss/retransmission/reassembly and deadline rules preserve gap/unknown outcomes.
WST.01 guard/ownership cleanup applies, with the exact protocol's remote tail
and cancellation behavior. No unknown handoff becomes a second PLAY/start.

## Selected Sendspin player, version 1.0.0

The [paired player contract](sendspin-player-v1.md) defines the WST02-T4
cell. It selects a single authenticated player in a group of one,
a buffered source and 25 ms stereo PCM chunks. Require a current
[observation](sendspin-player-v1.md#live-checks) and an independent
clock projection for delivery. The host owns the actual connection,
source, group, pairing, playback and server buffer accounting.

Use `Wotex.Streams.Sendspin.install/5` and `Sendspin.ingest/5`.
The extracted consumer replays six complete chunks and three separate
ends. A native group can still report playing after the stream ends.
Require current stream state even when the transport stays connected.
The [paired software runs](../provenance/paired-player-2026-12.md#live-handoff-and-retirement)
check loss between projection and the second local handoff.

## Selected WebRTC data channel, version 1.0.1

The [binary message contract](data-channel-v1.md) defines the WST02-T3
cell for a browser receiving data from a native peer. It requires a
current direct UDP pair, an authenticated negotiation, connected
transports at both peers and an exclusive session. The host owns the two peers and their private signaling.

Use `Wotex.Streams.WebRTC.install/5` before starting the supervised
session. The [data channel contract](data-channel-v1.md#current-observation)
lists each current observation. The [installed consumer](../provenance/browser-receipt-2026-12.md)
checks two independent connections, a legacy negotiation and a receipt where
Firefox delivered every byte while the native peer reported ICE failure.

## Selected RTSP control review, version 1.0.0

The [offline RTSP contract](rtsp-control-v1.md) defines the WST02-T2
cell for a private Media2 observation and three or four complete
RTSP 1.0 control exchanges. It specifies the installed pin, independent
destination approval, message limits and refusal cases. It adds no
network client, service discovery or media authorization.

`Wotex.Streams.RTSP.review/5` implements this check. The package tests
use a complete four-command exchange. A separate consumer loads the
request bytes emitted by an FFmpeg 9.1 client, recorded on loopback with
a test responder. That consumer compares the pin, reads the three
control pairs and exercises refusals. The [control record](../provenance/rtsp-control-2026-12.md)
identifies the messages, installed inputs and observed refusals.
The supplied Media2 observation is synthetic. No ONVIF device or discovery service took part.

## Selected receiver contract, version 1.0.1

This additive profile accepts **offline, plain, opaque RTP** for one
consumer-supplied media track. It implements a restricted packet reader
using [RFC 3550 sections 5.1, 6.4.1 and 6.5](https://www.rfc-editor.org/rfc/rfc3550.html).
It does not join an RTP network session or emit control traffic. No socket,
discovery, SDP, negotiation, decryption, retransmission, decoding or rendering
is implicit. An authorized producer supplies already demultiplexed datagrams.
Reject live or protected ingress at the consumer boundary. Packet bytes alone
cannot establish that admission decision.

`Wotex.Streams.RTP.registration/0` binds the exact bytes of
`priv/schemas/rtp.json` and `priv/vectors/rtp.json` and the installed reader
implementation. The profile, implementation, parameters, format, trust, timing,
resource, lifecycle and vector references each have a version and SHA-256.
Compare the entire installed registration before open. The only parameter
map has a 32-bit unsigned SSRC, a private 16-byte source handle and a
1–64 byte CNAME. No parameter enters delivery or diagnostic output.
Select one receive track with the registered role, opaque format, 48,000/1
source clock, 1,188-byte ceiling and no additional required features.
A changed binding, direction or format requires a fresh session.

* Use network byte order. Each 13–1,200 byte RTP datagram starts with
  `80` hex, one marker bit, payload type 96, 16-bit sequence, 32-bit
  timestamp and 32-bit SSRC. One nonempty payload is one frame. The marker
  is informational. Reject extensions, padding and contributing sources.
* Extend sequence and timestamp from their first unsigned values. Accept
  sequence deltas 1–3,000 and timestamp deltas 0–480,000 modulo their field
  sizes. Reject duplicates and late packets without buffering, reject the
  half range and larger forward jumps, and refuse unsigned 64-bit overflow.
  A sequence gap counts every missing frame and sets discontinuity. Only
  delivery against current credit advances the media baseline.
* Count a repeat of the last accepted sequence in `duplicate_frames` after
  checking the receipt, source, framing and payload type. Return
  `original_retired` without delivery, even with no free credit. This counter
  measures repeated sequence numbers. No payload comparison or history of
  earlier packets is required. Older sequences also return `original_retired`
  but leave the counter unchanged. A rejected packet never advances either
  clock or the receipt baseline. Version 1.0.1 changes the registration
  digest and requires an explicit new pin.
* RTCP is one sender report with no report blocks followed by one SDES chunk
  containing only the matching CNAME, END and zero alignment. Check both
  word counts, both source identifiers, all padding and the peer handle.
  Keep at most one report. Accept strictly increasing sender NTP values
  within one era. Its RTP/NTP mapping expires after five seconds of local
  monotonic time. Return protocol information with clock trust unknown.
  Never set a trusted clock, physical-effect status or renderer result.
* Require the selected producer, current stream and local clock epochs, and
  an arrival sample at most 250 ms old and no later than the current clock.
  Refuse a receipt older than the last accepted sample. Enforce the WST.01
  guard, lease, deadlines, credit and exact originals. Open, start, status,
  local renewal and close are the only controls. No automatic retry.
  A mismatched peer, CNAME or SSRC cannot replace the admitted source.
  Retire the local state at close or authority loss. Remote tail is unknown.

The packet vectors were written from the RFC field layouts, independently
of the decoder. They use synthetic SSRC `01020304`, CNAME `test`, rollover
and a missing packet. These cases exercise WST02-T1 and the delivery side
of WST02-T5. Live transport, interoperable peers and consumer processing
remain outside that evidence.

### Independent offline sender

Exercise the installed receiver with the four synthetic files described
by `test/support/rtp_sender.json`. An independent FFmpeg 9.1 RTP muxer
wrote these files from a signed 16-bit ramp. The consumer reconstructs
each captured file from its literal headers, compound report and known
input bytes. Compare the whole file's SHA-256 before ingestion. The
library still treats each payload as opaque.

For the accepted file, keep the sender report's mapping untrusted and
separate from the first packet timestamp. Admit four 1,200-byte packets
through a single slot. Extend the sequence across 65,535 and verify each
594-tick step and all 4,752 delivered payload bytes. Interleave a different
SSRC and an unsupported payload type. Refuse a report with a different
CNAME or SSRC. Neither refusal may replace the accepted mapping or consume
credit. This is offline packet evidence for WST02-T1. It selects no live
peer, codec, player or additional registration. The
[offline sender results](../provenance/offline-sender-2026-12.md) identify
the four original files and the installed receivers.

### Independent consumer processing

For WST02-T5, offer the same verified report and four media packets
from the accepted capture to five fresh sessions. In the consumer
alone, select signed big-endian mono samples from the known ramp.
Exercise no decoder, a decoder limited to 2,375 samples, successful
decoding without a renderer and in-memory WAVE rendering at 4,795
and 4,796 bytes. Only the last case may produce a complete file.
Check the decoded samples against all 2,376 original values and the
file digest against an independently encoded reference.

Compare every delivered frame and packet result, the report mapping,
open, start and close results and the status with each frame held
and after release. These observations must match across all five
sessions. A consumer refusal must still release the single slot.
The format choice is local to this fixture. It changes no registration,
operation, clock trust or reader behavior and establishes no playback.

## Acceptance and sources

The initial deliverable is truthful selected-profile allocation and independent
conformance, not all protocols at once. Each later protocol/codec owner freezes
its packet/parameter and state-machine contract under its package before code.
No unspecified parameter schema, decoder or security assumption is left to
device metadata.

| Case | Requirements | Stimulus and falsifier | Evidence |
| --- | --- | --- | --- |
| WST02-T1 | 01–02 | RTP/RTCP independent packets: wrap/collision/reorder/loss, unknown payload and false clock assertion | Exact packet status/gap; no decoder/render inference |
| WST02-T2 | 01, 03 | Independent RTSP versions/negotiations and ONVIF missing service, changed URI/auth/timeouts | Supported cell or explicit refusal; no URI/secret exposure |
| WST02-T3 | 01, 04 | Browser/native WebRTC peers, missing negotiation/keying, denied relay/destination and reconnect | Qualified suite only, current trust and bounded retirement |
| WST02-T4 | 01, 05 | Exact Sendspin peer; helper wrong profile/pairing/clock, changed native group and source takeover | No hidden downgrade, extra target or second start |
| WST02-T5 | 01–06 | Same packet delivery with successful/failed/absent consumer decoder/renderer | Protocol status unchanged; processing/render result stays separate |

Primary standards: [RTP/RTCP RFC 3550](https://www.rfc-editor.org/rfc/rfc3550),
[RTSP 1.0 RFC 2326](https://www.rfc-editor.org/rfc/rfc2326),
[RTSP 2.0 RFC 7826](https://www.rfc-editor.org/rfc/rfc7826),
[WebRTC transports RFC 8835](https://www.rfc-editor.org/rfc/rfc8835),
[ONVIF Profile T](https://www.onvif.org/profiles/profile-t/).
The Sendspin player uses
[spec ee8aad9](https://github.com/Sendspin/spec/tree/ee8aad9660fc57345e726a888486f47f66a41f97).
ONVIF/service/codec releases are selected and pinned at their own implementation
entry; none is a dependency pin or new executed evidence in this contract.
