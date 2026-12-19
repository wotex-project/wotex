# Receiving a WebRTC binary message

Version: 1.0.1. Accepted on 2026-12-19 for
[WST.02](WST.02-protocol-profile-allocation.md#profile-allocations), case WST02-T3.

Version 1.0.1 requires a separate current native observation. Reject
an incomplete 1.0.0 record even if the browser receives every byte.

## One direct channel

A consumer can attach a [local session](WST.01-stream-values-and-lifecycle.md)
to one already open, reliable, ordered data channel. The native peer
offers a data-only connection and opens the channel. The browser
answers and supplies complete binary messages to the consumer's
producer. This registration covers receipt only. No library call
creates a peer, sends signaling, selects an address or enables media.

The selected peers are Firefox ESR 153.9.0 and aiortc 1.14.0. Their
WebRTC implementations own ICE, DTLS authentication and encryption,
SCTP fragmentation, congestion control, retransmission and stream
reset. Keep their buffers, transport timeouts and process lifetime
under explicit host limits. Admit only an independently authorized
destination and one connection under private signaling. No ICE
servers, relay, candidate forwarding service, shared association,
audio, video or fallback transport is in scope.

Use the following revisions for the selected observations.

| Subject | Basis |
| --- | --- |
| Transports | [RFC 8835](https://www.rfc-editor.org/rfc/rfc8835.html) |
| Data channel and in-band open | [RFC 8831 §6](https://www.rfc-editor.org/rfc/rfc8831.html#section-6) and [RFC 8832 §§4–5](https://www.rfc-editor.org/rfc/rfc8832.html#section-4) |
| Application section and sizes | [RFC 8841 §§4–6](https://www.rfc-editor.org/rfc/rfc8841.html#section-4) |
| Browser states and channel attributes | [WebRTC Recommendation, 13 March 2025](https://www.w3.org/TR/2025/REC-webrtc-20250313/) |
| Candidate and pair observations | [WebRTC Statistics Candidate Recommendation Draft, 10 December 2026](https://www.w3.org/TR/2026/CRD-webrtc-stats-20261210/) |

## Installation

`Wotex.Streams.WebRTC.registration/0` returns the exact registration.
Use the profile id, version and sorted sets from `priv/schemas/webrtc.json`.
Compute lowercase SHA-256 over that file for the profile, named
contracts and single `binary` format. Hash `priv/vectors/webrtc.json`
for `vectors` and the concatenation of `webrtc.ex` and
`webrtc/receiver.ex` under `lib/wotex/streams/` in that order for
`implementation`. Append a colon and the respective name to the profile
id for each subordinate reference. Also verify the actual installed
package and peer software independently.

`WebRTC.install(pin, descriptor, limits, approval, ports)` checks the
independently retained registration with `Registration.check/5` for
`open` before using private inputs. Require one receive track with the
registered role and format, a null clock, a maximum of exactly 1,024
bytes and an empty `requires` list. A different track selection returns
`unsupported_format`. The two private inputs have these closed shapes.

* `approval` uses string keys. Match `descriptor_id`, `revision`,
  `custody_ref` and `stream_id` exactly to the supplied descriptor and
  track. Use 32 lowercase hexadecimal characters each for `basis`,
  `session_epoch`, `stream_epoch` and `clock_epoch`. The final key,
  `association`, holds exactly `connection_ref`, `negotiation_ref`,
  `peer_ref`, `local_ref`, `destination_ref` and `pair_ref`. Each is
  a 32-character lowercase hexadecimal private reference. Bind them
  respectively to the unique connection, authenticated offer and answer,
  approved certificate identity, two approved transport endpoints and
  nominated ICE pair. Keep the actual addresses, credentials and session
  descriptions outside these values. The approval and expected observation
  must each fit the supplied control metadata limits.
* `ports` has atom keys `:observe` and `:release`, both functions of
  arity two. Installation and session startup invoke neither function.

Malformed private inputs return `invalid_input`. A well-formed approval
for another descriptor, basis or epoch returns `stale_basis`. On success,
merge the returned `{:ok, %{profile: profile, binding: binding}}` options
into the private session configuration. Session admission repeats
the checks, compares the four session values with the supplied basis,
ready template and clock, and rejects substitution of another binding
for this profile id. Only the exact public operations and no frame
flags are available. Renewal follows the common lease rule.

## Current observation

The consumer grants one session pid exclusive access before open.
For every current guard check, first require the independent consumer
guard, then call `observe.(session_pid, operation)` in the same bounded
worker. Require `{:ok, observation, until_us}` with an integer signed
64-bit expiry on the session clock. Apply the earlier expiry. Check
again at every normal session recheck, including polls and each new
frame handoff. Retained control results are historical receipts.

Build the observation from live peer state independently of the
approval. Its exact string-keyed records are given below. All values
are strings except explicit integers, nulls and the association map.

| Record | Required members |
| --- | --- |
| `association` | All six observed references matching the private approval |
| `negotiation` | `answerer` = `firefox-153.9.0esr`, `offerer` = `aiortc-1.14.0`, `signaling` = `stable`, `sections` = 1, `transport` = `UDP/DTLS/SCTP`, `format` = `webrtc-datachannel`, `offer_setup` = `actpass`, `answer_setup` = `active`, `offer_port` and `answer_port` = 5000, `offer_max` = 65536, `answer_max` = 1073741823 |
| `path` | `ice` = `connected` or `completed`, `nominated` = 1, `state` = `succeeded`, `local` and `remote` = `host`, `protocol` = `udp`, `servers` = 0 |
| `transport` | `connection`, `dtls` and `sctp` = `connected`, `fingerprint` = `sha-256-verified`, `role` = `client` |
| `native` | `connection`, `dtls` and `sctp` = `connected`, `ice` = `completed`, `signaling` = `stable`, `channel` = `open` |
| `channel` | `count` = 1, `id` = 1, `label` = `wotex`, `protocol` = `wotex.binary.v1`, `state` = `open`, `opening` = `dcep`, `order` = `ordered`, `max_retransmits` and `max_lifetime_ms` = null |

Use the native peer's authenticated control path to check the same
connection and channel. Require both peer observations under the same
approval. Bound the expiry by the lifetime of the earlier observation.
Reject a missing native observation or failed ICE even if Firefox
reports success and the message digest matches.

Both application sections must agree on transport and format. The
ports above are SCTP ports. Check the actual UDP pair separately.
Resolve candidate identities privately and check both UDP endpoints
and types, even when local addresses use mDNS. Require exactly one
successful nominated pair with no conflicting selection. Compare the
remote DTLS certificate with the authenticated offer's SHA-256
fingerprint. The native DTLS server opens odd stream 1 in band. A
browser data channel event, open state and matching attributes are
required. Do not synthesize missing observations from defaults.

## Delivery and retirement

Use `Session.ingest/2` for one complete binary message per frame,
including an empty binary. Reject text at the producer. Supply a
local increasing sequence per stream epoch, receipt time, null ticks
and no flags. Cap the message before copying or queuing. Apply the
normal session, queue, event and token limits. Preserve a lost
sequence as a gap. Do not infer a source clock, processing success
or a physical effect. Never retry a refused handoff automatically.

An absent, malformed, changed or expired observation fails the
guard with `unauthorized`. The common deadline and role-loss errors
still apply. Retire on guard loss. Once prepared, close releases
only this local attachment through
`release.(connection_ref, context)` with the exact session pid and
local cleanup deadline. Require `:ok` and confirmed worker exit for
the correlated receipt. On uncertain cleanup keep the resource
fenced. The consumer monitors the session, handles unprepared loss
and owns actual channel and connection closure. Remote tail stays
unknown. A changed path, peer, negotiated basis or reconnect needs
a fresh approval, connection, session and stream epochs. Never
reuse a prior frame or a historical start.

## Independent observations

Use two new connections on an isolated local path. For connection
number `n` in 1 and 2, the browser sends the five octets
`00 57 ff n 00` outside the receive binding. The native peer checks
them and returns 1,024 bytes with byte `i` equal to `(i + n) mod 256`
from index zero. Check all bytes, the nominated pair, the certificate,
fresh signaling credentials and both closes. Reject a legacy
`DTLS/SCTP` offer, a relay or other destination, missing keying,
changed channel attributes, lost observation, overrun and stale
reconnect. Verify release after loss and explicit close separately.
