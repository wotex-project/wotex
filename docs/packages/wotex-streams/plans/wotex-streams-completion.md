# Protocol-stream completion contract

Version: 0.6.1. Updated: 2026-12-30. Status: accepted target.
The [local session](../provenance/local-lifecycle-2026-12.md) is implemented.
The [package catalogue](../specs/catalogue.yaml) records the separate protocol scopes.

## M3 · Live software camera

[WST.03](../specs/WST.03-live-camera.md) is implemented for loopback.
Keep the registration and example bytes pinned. Use `LiveCamera.basis/2`
for both the route and descriptor. Run WST03-T1–T2 over split and
coalesced input, then T3–T4 with a live loopback sender and withheld credit.
For T5 repeat from an extracted package with two supervised sessions and
independent socket counts. Verify offline callers still open no connection.
Reserve physical cameras and deployed networks for M8.

### Authenticated software peer

[WST.04](../specs/WST.04-protected-camera.md) provides a separate
registration for a private route with explicit trust and credential
custody. Verify refusal and grant loss. Then check packet
representations, ordering, reports, credit and termination at the public
boundary. Repeat with the extracted package and compare with a
separate test-pattern publisher and server, pinned by version and
digest. Keep the software experiment optional for ordinary deploys.
Use the [container runbook](https://github.com/wotex-project/wotex/blob/main/packages/wotex-streams/bin/support/camera.md).
Reserve physical sessions for M8.

## Existing stream profiles

For the [paired Sendspin player](../specs/sendspin-player-v1.md),
require two exact 25 ms stereo chunks from an independently paired
software server and player. Verify the registration and generated
sample bytes through a fifth extracted consumer. Exercise wrong
helpers, pairing loss, stale clock mappings, a changed group, an
additional member and a source takeover. Use the actual peer to
withdraw availability and to move the sole player into a new group
in separate runs. Require one local release and no second start.
Keep local queue credit separate from server buffer accounting.
The [paired player checks](../provenance/paired-player-2026-12.md)
cover these cases and repeat all five protocol checks with the
same two archives on three toolchains.

For the [WebRTC data channel](../specs/data-channel-v1.md), require
two independent connections between the selected browser and native
peer on an isolated path. Check fresh credential identities, direct
UDP nomination, the peer certificate and complete binary messages.
Refuse a failed native path even when Firefox reports connected and
receives the entire message.
Use an extracted consumer to check the pinned registration, current
authority at each handoff, rejection of changed negotiation, keying,
destination, relay and stale epochs, finite queue credit and release
after explicit close or loss. Keep peer observations separate from
the package's local attachment and cleanup receipts. The
[live attachment checks](../provenance/browser-receipt-2026-12.md)
record fourteen deliveries and two refusals after closure, plus
an earlier refusal during negotiation with a reused browser.

For [offline control review](../specs/rtsp-control-v1.md), check a
Media2 service report against a private approval. Exercise RTSP 1.0
with and without PAUSE, unsupported RTSP 2.0 and UDP transport, changed
service and destinations, authentication, session timeout and incomplete
teardown. Use an independent client for the three-command request bytes.
Extract a third consumer with separate build inputs and verify all
registration identities against the installed package before review.
Keep this control evidence separate from packet delivery.

The first packet profile is an offline receiver for one opaque RTP track.
Exercise independent datagrams, sender reports, refusal paths and supervised
delivery against the installed archive. A second isolated application sends
signed waveform samples through its own local port. A third checks the
recorded RTSP control messages. Run all three with
`mix pkg wotex-streams run --no-start bin/check_archive.exs`. The three
applications have independent build directories and share the inspected
archive. Verify every loaded library module against its extracted source
and consumer build path. After compilation use a separate VM with compilation
and application startup disabled. Require eight RTP, six waveform and six
RTSP cases with no failures, exclusions or skips. For cross-platform
evidence run all three suites on each host with the same archive digest. The
[installed consumer evidence](../provenance/installed-streams-2026-12.md)
records the minimum and current toolchains, exact inputs and release of
the local waveform sink. The [cross-platform record](../provenance/cross-platform-streams-2026-12.md)
adds both pinned archives on macOS and a Linux ARM64 guest.
The [installed registration checks](../provenance/installed-registration-2026-12.md)
exercise the new comparison and the binding-specific rate check in both
archive builds on three toolchains.
The [seventh RTP case](../provenance/offline-sender-2026-12.md) verifies
four independently generated sender files,
including a sequence rollover and changes to SSRC, CNAME and payload
type. The captured headers and reports are test inputs. Neither the
library nor the installed tests need an FFmpeg executable. Live peers
and physical processing require separate evidence.

The [eighth RTP case](../provenance/consumer-processing-2026-12.md)
compares five [processing outcomes](../specs/WST.02-protocol-profile-allocation.md#independent-consumer-processing)
in the extracted consumer. Require identical histories across all five,
including four full and four empty queue observations per session.
Compare the complete bytes rendered in memory with an independent
WAVE digest. A one-sample or one-byte shortfall produces no file.

The optional producer supplies neutral stream delivery values/ports,
not a complete audio/video/sensor-processing platform. Its registered package ships the closed grammar and a sample
session under `priv/`. Consumer ports remain explicit.

1. Freeze WST.01 descriptor/frame/status/control/port schemas and independent
   lifecycle/credit/original vectors. No implicit codec, clock trust or native IPC.
2. Register an independent optional package at explicit implementation entry;
   exercise public ports and application-free loading against archives.
3. Select one exact WST.02 protocol/role/format cohort and write its concrete
   wire/security/state/parameter contract and independent peer vectors before code.
   Check the installed registration in both archive consumers. Refuse drift
   in each reference and set, a different direction, an unsupported later
   track, missing requirements and a denied operation before custody. Include
   exact and one-over metadata limits. Keep protocol-specific checks in the
   binding.
4. Prove independent packet/session/guard/cancellation/cleanup behavior, with
   protocol timing and delivery distinct from consumer processing/render evidence.
   Exercise exact descriptor and release types, the final byte of a start
   result and late frames in both directions across a gap. Test simultaneous
   role losses, unrelated monitor notifications and a second process exit
   during the installed consumer's local release. Verify the session observed
   worker exit before spawning local release after timeout, role loss,
   abnormal exit and an invalid reply. Require normal exit for the release
   receipt within the same cleanup budget.
5. Exercise a second independent stream consumer/profile, including one media
   use and another distinct deployment or format. Consumer policies/custody stay
   separate; no worldwide camera/speaker definitions ship with the library.
6. Adopt further protocol profiles only through their own source/dependency/notice
   and conformance gates. Surveillance starts from actual ONVIF/RTSP/RTP assessment;
   WebRTC and Sendspin are separately negotiated, never aliases.
7. Run focused mechanism checks and changed-package/native milestones; physical
   output, signed capture, recording and analysis gates stay with their consumers.

The owners are [WST.01](../specs/WST.01-stream-values-and-lifecycle.md) and
[WST.02](../specs/WST.02-protocol-profile-allocation.md).
Exact library/SDK choices remain per-profile entry artifacts. Core/Runtime need
no mandatory FFmpeg, GStreamer, Core Audio, playback or surveillance engine.
