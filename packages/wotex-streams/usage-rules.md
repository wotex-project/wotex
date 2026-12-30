# Wotex Streams usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-streams/specs/catalogue.yaml)
says which parts are implemented.

## Setup

- Choose the exact protocol, role, direction and format. Check your saved registration
  with `Wotex.Streams.Registration.check/5` before you look up addresses or passwords.
- Give every limit yourself. Use new session and stream IDs for each owner.
- Keep a record of the commands that you sent, also when the owner is replaced.

## Running

- Check permission before you start or renew. Stop when it ends, when the connection is
  lost or when the clock changes.
- Release each frame when you are done with it. After a gap, start from a new reference
  point.
- After an unknown result, find out what happened before you do anything else.
- Keep connections outside the callback processes. If cleanup is not confirmed, keep the
  connection reserved until you have checked it.
- Accepted, sent and played are different things. Do not report one as the other.

## Live camera

- Limit the cleartext route to an isolated loopback simulator. Pin `LiveCamera.registration/0`
  and bind the exact descriptor and route with `LiveCamera.basis/2`.
- Supervise a fresh temporary producer and session for each play. Open before starting.
  Release each frame token once. Stop only after all releases and always close locally.
- For a verified TLS 1.3 connection, pin `SecureCamera.registration/0` separately.
  Use its descriptor, maximum of 1,488 bytes and `SecureCamera.basis/2`. Supply
  a private IPv4 route, its matching trust anchor and leaf pin, an explicit
  offer and a credential resolver. Resolve only in response to an authorized
  producer request. Protect the owner, callbacks and route from disclosure.
- Keep media interleaved in the verified connection. Neither offer provides SRTP.
  Never fall back to a different route or offer after failure.
- Each frame holds one RTP payload. Loopback carries individual H.264 NAL
  units. The protected profile also permits STAP-A aggregates and FU-A
  fragments. Neither marker bits nor RTCP give verified pictures or a trusted clock.

## RTP

- Use only recorded, unencrypted packets from a source that you approved.
- Separate RTP from RTCP yourself, and give the real time of receipt for each packet.

## RTSP

- Approve the address and token separately from the recording. Keep both private.
- Supply complete requests and answers with times from one clock.
- Never use a report as a reason to start or repeat playback.

## WebRTC

- Approve the direct route and the certificates yourself. Check both sides each time that
  `observe` is called.
- Refuse text, messages that are too large, and a changed address, channel or peer.
- After a reconnect, use a new connection, approval and session.

## Sendspin

- Require a current pairing, one approved player and source, an active stream and a
  synchronized clock. Check both sides before you pass on audio.
- Supply complete pieces of 25 ms.
- Do not plan playback from `send_ahead`. Releasing a frame here does not free space on
  the server.
- Stop when the player is taken over, the group changes, or the stream is cleared or ends.
