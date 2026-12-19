# RTSP control records from a loopback client

The [offline review](../specs/rtsp-control-v1.md) ran on 2026-12-19
against `packages/wotex-streams` at
`5f76540aed7773238b2b3282057a7022cffcc5d5`. The reader accepted the complete
control exchanges from a separate client and a hand-written example.
It refused a changed target, session, clock or transport.

## Independent request bytes

FFmpeg 9.1 with libavformat 63.16.100 acted as an RTSP client. A
disposable Python responder bound a kernel-selected IPv4 loopback port
and accepted one connection. It answered OPTIONS and DESCRIBE with
one synthetic audio track and selected TCP channels 0 and 1 on SETUP.
After PLAY it sent six synthetic packets. The client copied one frame
to the null muxer, sent TEARDOWN and exited successfully.

The responder kept the following three requests and its replies. It
measured the arrival of each request and local acceptance of each
response on one monotonic clock. The stored times subtract the first
observed SETUP time. The six messages match the capture byte for byte.

| Request | CSeq | Arrival in µs | Reply in µs |
| --- | ---: | ---: | ---: |
| SETUP | 3 | 0 | 14 |
| PLAY | 4 | 351 | 361 |
| TEARDOWN | 5 | 2,233 | 2,244 |

The digest of the original JSON capture, before the time shift, was
`2520f0761634e8736efdd57d5be5510cb9682f56d3f23929a45aaaa86d51b8b4`.
The tracked client fixture carries relative times. It excludes media and
the two preliminary requests. No FFmpeg source, binary or external media
is distributed. The replies, Media2 observation, profile token and
approval are repository-authored test inputs.

The installed consumer supplied an independent approval and compared
the complete six-field report. It also replaced the first pair with a
synthetic RTSP 2.0 pair and tried UDP in each SETUP direction. Each
returned `unsupported_profile`. A changed destination returned
`stale_basis`. Authentication challenges and credentials returned
`unauthorized`. An idle response one microsecond before the deadline
passed. Equality and one microsecond later both failed.

## Sensitivity

Each macOS toolchain passed all 14 cases in `rtsp_test.exs` and
caught 15 isolated changes in fresh VMs. The checks compiled a single
replacement module and reran all 14 tests. They counted only
`ExUnit.AssertionError` failures, with no other failures or skipped
tests. A preliminary replacement produced a compiler warning for an
implicit range step. The run stopped there and restarted with an
explicit positive step.

| Isolated changes | Changes | Asserting failures |
| --- | ---: | ---: |
| Require both service fields to differ, exclude a 128-byte URI, allow a 2,049-byte message | 3 | 3 |
| Allow repeated CSeq, miss status 407, ignore the request target | 3 | 3 |
| Accept a sequence jump, check just one transport direction, allow a 33-bit timestamp | 3 | 3 |
| Ignore the receipt epoch, accept the reply, idle or total deadline at equality | 4 | 4 |
| Allow 3,601 seconds of idle time | 1 | 1 |
| Advance the expected sequence by two | 1 | 12 |

## Verified installations

Each host ran `mix pkg wotex-streams test --warnings-as-errors`
and `mix pkg wotex-streams run --no-start bin/check_archive.exs`
with a local build and then with each pinned archive using
`--archive "$ARCHIVE" --sha256 "$DIGEST"`. Each invocation built
three isolated consumers with no application startup in the test VM.

| Host | Elixir | OTP | Package tests | RTP | Waveform | RTSP |
| --- | --- | --- | ---: | ---: | ---: | ---: |
| macOS arm64 | 1.18.4 | 27.3.4.18 | 68 | 3 × 8 | 3 × 6 | 3 × 6 |
| macOS arm64 | 1.20.2 | 29.0.4 | 68 | 3 × 8 | 3 × 6 | 3 × 6 |
| Linux arm64 | 1.20.5 | 28.5.0.10 | 68 | 3 × 8 | 3 × 6 | 3 × 6 |

All 180 installed cases passed, including the passive package check in
each consumer. Both producers supplied the same 39 paths, modes and
contents as the Git tree. Their tar bytes differed. The current macOS
package gate passed at 97.0% coverage.

| Input | SHA-256 |
| --- | --- |
| macOS archive | `a8df885bec08d7c3bba488da8d665a4b9b3942711409831fb5ebb44c24119081` |
| Linux archive | `deb729ae2c9e866623a5b7000b25246bcc7ced503c0da2e227b02d7dd731ac80` |
| Implementation (three sources in order) | `f2a76efb0dabaed49705e74eac8d40dd317e91a36b5f61c57c6712e44bee0a14` |
| `lib/wotex/streams/rtsp.ex` | `d5abc63bc4fdc938a4f0abf68bf157a299944908ffe7f3c4375084a64a8b3f75` |
| `lib/wotex/streams/rtsp/message.ex` | `87086ec94ad3c42a33ae6883c078ca5e424f0288794ee1017e83e3e0be49c267` |
| `lib/wotex/streams/rtsp/transcript.ex` | `cfc4111156eceb8a9ab3783a236a64c8beafc4e7ff4b3a0229b19a5805975fcb` |
| `priv/schemas/rtsp.json` | `d638e00d3c4282154a3631f35be80517b09c9e44730d72dd1336ca9f3717fec4` |
| `priv/vectors/rtsp.json` | `1079d3e8555dc604bd09dd8c2ce04cb52bc6a99d0d8f729a5c668705f2fec325` |
| `test/support/rtsp_client.json` | `b33784ccccdfbd9320b5d9c5e34072d167c129f4e24d5cbb66c1624f24afcafb` |
| `test/support/rtsp_consumer.exs` | `00644abf21ebb78c99a553edffb668fc3468ec28bba620a19eb48d9fd4290d39` |
| `test/wotex/streams/rtsp_test.exs` | `6d3c7b13d047d5e7bc168653b9414f8725c610c7ff82bcdf35a3c4548a2a9375` |
| `bin/check_archive.exs` | `dcd9821140342f9bd9df09509da81f0d165f9d12f15f9f3521fd7e6816132340` |
| `mix.lock` | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |

The review does not discover ONVIF services, authenticate a peer, open
a stream or prove that the client processed the final response.
Service discovery, protected sessions, RTSP 2.0 operation, protocol
certification and physical playback remain outside this result.
