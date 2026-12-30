# WST.04 — Protected camera sessions

Version: 0.1.1. Updated: 2026-12-30. Status: implemented.

## Purpose

Run a short, authenticated video session against an independently
published stream. Preserve the [local simulator](WST.03-live-camera.md),
the [offline profiles](WST.02-protocol-profile-allocation.md)
and all existing operations. A caller pins a separate registration and
supplies private custody for each session. Installation is pure. No host
lookup, discovery, retry, fallback, keepalive, recording or decoding.

## Installation and ownership

**WST04-01.** Add `Wotex.Streams.SecureCamera.registration/0` for
`urn:wotex:streams:secure-camera` 1.0.0, `install/4`, `basis/2` and
`child_spec/1` as in WST.03. Pin the schema, vectors and complete
camera implementation separately. A receiving descriptor has a single
`urn:wotex:streams:camera-packet` role, its exact opaque H.264 format
reference, 90,000/1 clock, 1,488-byte payload limit and empty `requires`.
Refuse unknown registrations, changed references, substituted bindings
and mismatched limits before any custody callback or socket. The
consumer owns the producer, Session, epochs, credentials, trust anchor,
clock and grant. Authorize the exact route and descriptor together.
No authority is implied by a certificate or a successful wire reply.

The private route is a closed map with string keys.

| Field | Admission |
| --- | --- |
| `uri` | `rtsps://`, one canonical unicast IPv4 literal, explicit port 1–65535 and one or more nonempty slash-separated ASCII path segments. At most 256 bytes. No user info, special path components, escaping, query, fragment, proxy or redirect. |
| `track` | One ASCII control segment of 1–64 bytes. Accept `trackID=0`. Append it to the presentation and one slash. |
| `offer` | `avp` for the standard AVP description or `tls-interleaved` for a preapproved server that additionally advertises separate secure media. Each route accepts exactly its selected description. |
| `ca_der` | One consumer-supplied DER trust anchor, 1–16,384 bytes. No host trust store. |
| `certificate_sha256` | Exact lowercase hexadecimal SHA-256 of the expected DER leaf certificate. Require the IP address in its subject alternative names too. |
| `credentials` | Consumer function of arity zero. Only the producer may request `{:ok, user, password}` for an authorized handoff after certificate verification. Check the guard again before writing. |

Use the [session contract](WST.01-stream-values-and-lifecycle.md).
Keep callbacks, credentials, private routes, TLS material, control replies
and media out of status, errors, traces and retained evidence. Supply
synthetic inputs only in tests. Consumers must protect their private
processes and callbacks.

## Operation and transport

**WST04-02.** Use TLS 1.3 and exactly one connection. Validate the chain
against the supplied anchor, the IPv4 address and the leaf digest before
requesting credentials. Use the tightest of the original deadline, the
session budget (including its 1,000 ms maximum guard polling interval)
and the limits below. No automatic authorization on
redirect, TLS failure or challenge. Reject a missing, expired, malformed
or revoked credential as a failed operation. Use Basic only within that
verified connection. A username is 1–64 visible ASCII bytes excluding
colon. A password is 1–128 printable ASCII bytes. Revalidate permission,
the caller and the lease before every handoff and every delivery.

Use RTSP 1.0, four requests with consecutive CSeq values from 1, one
outstanding reply at a time. Require exact successful replies and
reject duplicate, unexpected, oversized, malformed or conflicting fields.
Allow a bounded printable Server field. Reject alternative destinations
at every stage. Withhold media until a matched PLAY success.

| Operation | Exchange | Limit and outcome |
| --- | --- | --- |
| Open | Connect. DESCRIBE the approved URI with `Accept: application/sdp`. SETUP its control URI. | 5 s total. Require a matching Content-Base, one video track and a fresh Session token with timeout. No playback. |
| Start | PLAY the presentation with its trailing slash and the negotiated Session token. | 2 s. Require the exact Session and RTP-Info URL. Check any advertised first sequence exactly. Treat the accompanying timestamp as the range origin. If both are absent, set the baseline on receipt. |
| Status | Local snapshot. | No wire access or private material. |
| Stop | Quiesce delivery and TEARDOWN the same presentation once. | 2 s. Discard only bounded, framed in-flight media. Require a matching reply. Check any returned Session token. No implicit close request on timeout. |
| Close | Local retirement. | No further control handoff, even during startup, after revocation or on role loss. |

Select only interleaved `RTP/AVP/TCP;unicast;interleaved=0-1` inside
TLS. Require an eight-digit nonzero hexadecimal SSRC in SETUP.
The consumer explicitly selects TLS protection for **every** byte,
including media. Accept a single H.264 payload type 96 at 90 kHz and
packetization mode 1. Require one IPv4 origin with the pinned address or
the simulator loopback address, and a wildcard connection line. Keep
both as metadata. Neither can select a target. Treat any UDP, separate
media path, alternate track URL or selected SRTP transport as unsupported. Never open a
second connection or use session-description key material.
The `avp` description allows only `RTP/AVP`. For `tls-interleaved`,
require the server’s `RTP/SAVP` offer and exactly one bounded inline
key-management attribute with 4–1,536 Base64 characters, including
at most two trailing padding characters. Discard that attribute. This profile requires
an independently approved server that supports an explicit interleaved
transport inside the same authenticated TLS session. The TLS-only route
cannot satisfy a requirement for separate SRTP protection. Refuse any
other SETUP response. Never retry under a different profile.

## Packet and timing checks

**WST04-03.** Preserve WST.03 ordering, wrap, gap, duplicate, time
and epoch rules. Bind every packet to the negotiated source. Keep a
10-second active ceiling and the stricter server timeout. Retire on
source changes, malformed frames and deadline expiry. Reject a truncated
stream. A control reply lost after handoff leaves the operation unknown.
This includes a delayed authentication reply after the caller times out.
An observed authentication challenge is terminal and unauthorized.

For an advertised sequence and timestamp pair, reject any other first
sequence. [RTSP 1.0 section 12.33](https://www.rfc-editor.org/rfc/rfc2326.html#section-12.33)
allows the actual first timestamp to differ from the range origin.
Limit the shortest distance on the 32-bit clock to 900,000 ticks (10 s).
Deliver the actual ticks. The WST.03 simulator retains exact equality.

* Bound the control head to 2,048 and SDP to 4,096 bytes. Bound buffered
  input to 32,768 bytes and each interleaved packet to 1,500 bytes.
  Admit at most 512 packets per active interval. Withhold reads at 16
  outstanding payloads or 23,808 bytes, whichever comes first, subject
  to tighter consumer limits. Withdraw on a 1,000 ms credit stall.
* Channel 0 carries RTP v2 with a 12-byte header and nonempty H.264
  payload. Accept single units of type 1–23, STAP-A with bounded
  nonempty, length-delimited single units (at most 32, aggregate NRI
  equals their maximum) and structurally valid FU-A
  fragments. Reject malformed or nested aggregates, reserved bits and
  forbidden NAL types. Deliver one opaque payload per admitted packet.
  No fragment reassembly or picture completeness claim.
* Channel 1 admits a single 28-byte sender report for the same source
  with no report blocks. Check receipt ordering and expire retained
  timing after five seconds. This server observation lacks a compound
  SDES identity. It establishes neither clock trust nor general RTCP
  conformance. The loopback profile still requires its CNAME.

## Verification

Record package commit, archive and registration digests, tool versions,
commands and aggregate observations. Keep reproducible wire vectors in
`priv/vectors/secure-camera.json` and the independent private TLS peer
in `test/support/`. Exercise a clean installed archive. Run the separate
container experiment explicitly. Run both containers on a shared
loopback interface without an external network or a published port. The host owns Docker. Neither container
receives an administrative socket, personal feed or consumer secrets.

| Case | Clauses | Observable acceptance |
| --- | --- | --- |
| WST04-T1 | 01–02 | Change the pin, profile, route or guard. Count zero connections or callbacks on admission failure. Change the anchor, IP or leaf. Count no credential retrieval or request. |
| WST04-T2 | 01–02 | Verify each authorized method over TLS. Deny bad credentials and revoke a grant during resolution. Exercise fresh epochs after replacement. No secrets in status or errors and no retries. |
| WST04-T3 | 02–03 | Split headers and frames at every boundary. Coalesce PLAY and media. Reject altered URLs, CSeq, channels, timeouts, source or timing and ambiguous framing. |
| WST04-T4 | 03 | Compare bytes, timing, sequence wrap, gap and duplicate counts with a separate sender. Include aggregates, fragments and sender reports. Withhold credit, cancel mid-packet and lose a reply. Observe retirement and no later delivery. |
| WST04-T5 | 01–03 | Repeat through an extracted package. In a separate opt-in run publish synthetic pixels to an independent server. Require authenticated open, PLAY, packet releases, report observation and one TEARDOWN. Count surviving fixture resources. |

## Selected sources and limits

Use [RFC 2326 sections 10 and 12](https://www.rfc-editor.org/rfc/rfc2326.html),
[RFC 3550 sections 5–6](https://www.rfc-editor.org/rfc/rfc3550.html),
[RFC 4566 section 5](https://www.rfc-editor.org/rfc/rfc4566.html#section-5),
[RFC 6184 sections 5.6–5.8](https://www.rfc-editor.org/rfc/rfc6184.html#section-5.6),
[RFC 7617 section 2](https://www.rfc-editor.org/rfc/rfc7617.html#section-2)
and [RFC 8446](https://www.rfc-editor.org/rfc/rfc8446.html).
Use OTP for TLS and certificate validation. This is a selected RTSP 1.0
profile over TLS. It makes no claim to RTSP 2.0, SRTP, arbitrary SDP,
camera interoperability, playback or safety-critical monitoring.
