# WoTEx Streams usage rules

These rules describe the completed normative contract. The package catalogue
records implementation status separately.

- Select an exact protocol, role, direction, format and installed binding.
  Compare an independently approved pin with the installed registration
  through `Wotex.Streams.Registration.check/5` before resolving private
  custody. Keep routes and credentials behind the custody reference.
- Supply all limits. Scope session and stream epochs to a single owner.
  Keep a durable record of originals across owner replacement.
- Check current permission before starting or renewing. Retire on loss,
  clock replacement or expiry. Resolve an unknown handoff before any new work.
- Keep resources outside callback workers. If worker exit or local release
  is unconfirmed, retain the exclusive grant until cleanup is verified.
- Reserve credit before delivery and release it after the consumer releases
  the buffer. A discontinuity requires a fresh baseline.
- Treat protocol acceptance, packet time, clock correlation and consumer
  rendering as separate observations. Keep recording, playback, processing,
  persistence and physical qualification in the consumer.
- For Sendspin player receipt, require a current long-term pairing, one
  approved player and source, an active stream and a synchronized filter.
  Recheck both peers before handoff. Supply complete 25 ms PCM bodies.
  Never schedule from `send_ahead` or release server credit from a local
  token. Retire on takeover, regrouping, clear, end or clock loss.
- For the WebRTC data channel, approve a direct path and authenticated
  negotiation independently. Check both peer states at every guard.
  Reject text, oversize messages and changes of destination, channel
  or peer. Keep transport cleanup in the host. A reconnect requires a
  fresh connection, approval and epochs.
- For offline RTSP review, keep Media2 service evidence and control messages
  private. Approve the token and destination independently. Supply complete
  message pairs and receipts on one clock. Never use a review to start,
  retry or infer the end of remote playback.
- For the offline RTP profile, require the pinned receiver registration and
  an admitted plaintext source. Do not feed live, encrypted or multiplexed
  traffic to that reader. Supply the actual receipt time for each datagram.
