# Offline RTSP control review

Version: 1.0.0. Accepted on 2026-12-19 for
[WST.02](WST.02-protocol-profile-allocation.md#profile-allocations), case WST02-T2.

## Scope

A consumer with a private capture can check whether one RTSP exchange
kept its approved destination, negotiated transport, sequence, session
and timing. This profile reads complete control messages from one
previously separated connection. It takes no socket, starts no session,
sends no command and never retries. It cannot authenticate the recorded
peer, establish a remote stop or authorize a new PLAY.

Use [RTSP 1.0, RFC 2326](https://www.rfc-editor.org/rfc/rfc2326.html),
sections 10.4–10.7, 10.12, 12.17, 12.29, 12.33, 12.37 and 12.39.
The profile restricts syntax and choices below. Refuse
[RTSP 2.0, RFC 7826](https://www.rfc-editor.org/rfc/rfc7826.html)
without trying 1.0. The independent service input represents the
`RTSP` selection of [ONVIF Media2 25.12 §5.4.1](https://www.onvif.org/specs/2512/ONVIF-Media2-Service-Spec-v2512.pdf#page=20).
The consumer supplies the observed service, requested protocol and
profile token, and returned URI. It owns discovery, service capability
checks, authenticated access, session descriptions and the decision
to retain or discard private data. This profile has no SOAP client,
media reader, protected transport or device compatibility claim.

## Public calls

`Wotex.Streams.RTSP.registration/0` returns the exact installed registration.
Its implementation reference hashes the concatenated bytes of
`rtsp.ex`, `rtsp/message.ex` and `rtsp/transcript.ex` under
`lib/wotex/streams/`, in order. The vector reference hashes
`priv/vectors/rtsp.json`. The remaining references hash
`priv/schemas/rtsp.json`. Use SHA-256 and lowercase hexadecimal.
The schema supplies the profile id, version, roles, directions and
operations. Suffix the id with a colon and the contract key for each
named contract, `implementation` for the reader, `vectors` for fixtures
and `control` for the single format.

`RTSP.review(pin, descriptor, limits, approval, capture)` first calls
`Registration.check/5` for `status` against that installation. Require
one receive track with the registered control role and format, a null
clock and a maximum frame size of 2,048 bytes. Require empty `requires`.
Check these before reading either private input.

Use closed maps with string keys throughout. Each of the two private
maps separately fits the [stream metadata limits](WST.01-stream-values-and-lifecycle.md)
for depth, nodes and encoded bytes. The two maps come from separate
sources. Copying an observed URI into an approval defeats the check.

| Map | Required fields |
| --- | --- |
| `approval` | `id`, `revision`, `custody_ref` equal to the descriptor. Also `clock_epoch`, `profile_token`, `uri`, `track`. |
| `capture` | `media`, `exchanges` |
| `media` | `service` equal to `onvif.media2@25.12`, `protocol` equal to `RTSP`, `profile_token` and `uri` equal to the approved values. A null `media` reports a missing service. |
| Each exchange | `sent_at`, `received_at`, `request`, `response` |

Both times use the WST.01 receipt grammar. Observe the request and
response on one timeline in capture order. The approved clock epoch is
32 lowercase hex digits. The profile token and track are each one
1–64 byte segment starting with an ASCII letter or digit and continuing
with letters, digits or `._~=-`. The presentation URI is the exact
lowercase scheme `rtsp://`, four canonical decimal IPv4 octets, a colon,
a canonical decimal port from 1 through 65,535 and one or more
slash-prefixed segments followed by one trailing slash. Limit the URI
to 128 bytes. Append the approved track segment for the SETUP target.
No resolution, normalization, query, user information or fragment
is allowed.

## Message grammar

Require exactly SETUP, PLAY and TEARDOWN in order, with at most one
PAUSE between PLAY and TEARDOWN. Each request and each response is
1–2,048 bytes, including CRLF after every line and the final blank line.
Each header has a name, colon, one space and a nonempty printable ASCII
value. Compare names ignoring ASCII case and reject duplicates, folded
lines, unlisted fields, bodies and trailing bytes. Allow an optional
`Content-Length` of `0` on either side and an optional `User-Agent`
of at most 128 bytes on requests. Values and methods are case sensitive.

Every request line is the method, target and `RTSP/1.0` separated by
single spaces. Other than SETUP, target the exact presentation URI.
Every accepted response starts with `RTSP/1.0 200 OK`. Require a matching
`CSeq` on both messages. Start with any integer from 1 through 2,147,483,647
and increment by one per pair without overflow. Use canonical unsigned
decimal throughout, except for the literal time range below.

| Pair | Request | Response |
| --- | --- | --- |
| SETUP | `Transport` equal to `RTP/AVP/TCP;unicast;interleaved=0-1` | Same transport and `Session` equal to the id followed by `;timeout=N`, with N from 1 through 3,600 seconds |
| PLAY | Session id, `Range` equal to `npt=0.000-` | Same session and range. Require `RTP-Info` equal to `url=U;seq=S;rtptime=T` for the exact SETUP target U, 16-bit unsigned S and 32-bit unsigned T. |
| PAUSE, if present | Session id | Same session id |
| TEARDOWN | Session id | Same session id |

The session id contains 1–64 ASCII letters, digits or `._+-`. Carry
it in `Session` without the timeout after SETUP. Never infer an RTP
clock, media packet or delivery event from the PLAY response.

## Time and result

All receipts use the approved epoch. Require nondecreasing times,
including across pair boundaries. The elapsed time per pair must be
strictly below `startup_ms` for SETUP, `cleanup_ms` for TEARDOWN and
`control_ms` otherwise. Every response must precede the first request
plus `max_lease_ms`. Check the idle timeout conservatively from the
preceding request through the next response. Include the first pair
in the timeout check using its own request. Equality fails. Compare
microseconds directly.

Return only `{:ok, report}` with the following keys. The command list
matches the accepted path. The timeout is the negotiated integer.

```json
{"format":"wotex.stream.rtsp.review@1","commands":["SETUP","PLAY","TEARDOWN"],"timeout_seconds":30,"delivery":"not_established","remote_tail":"unknown","clock_trust":"unknown"}
```

Propagate registration errors. Otherwise return a WST.01 error with
an empty path. Use `unsupported_format` for an unsuitable track,
`unsupported_profile` for missing or different service, protocol,
RTSP version or transport, and `stale_basis` for changed descriptor
bindings, token or URI. Refuse authentication fields and status 401,
403 or 407 with `unauthorized`. Do not follow redirects. Use
`clock_lost` for changed epochs or backwards time, `deadline` for a
time limit, `invalid_input` for malformed or over-budget values and
`protocol_error` for other wire or ordering failures. Reject incomplete
sequences without returning a prefix. Never retain or return a URI,
session id, token, message body or credential.

## Acceptance

Use a hand-written four-pair vector and a separate three-pair exchange
from an independent client. In an extracted consumer, verify registration
digests before reading private evidence. Change the service, protocol,
destination, wire version, transport, order, sequence, session and clock.
Check exact timing, message, metadata and number boundaries. Check
authentication and URI canaries against the complete result and error.
Require a fresh successful review after refusals. This profile covers
control review only. The offline RTP reader retains its independent pin.
