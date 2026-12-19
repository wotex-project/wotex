# Local stream lifecycle and worker retirement

Version 0.1.0, 2026-12-19. Checked `packages/wotex-streams` at commit
`17b9364e6501f2946102075684f2e4accecc4cd9`,
tree `0a697797f2d6d642b8f6f73b8867b933c9462575`.
The two pinned archives came from
`14ededce3ac0d1e2253258f15a5dbf54af51ea29`.
The later change adds the two blocked-send tests. The checks compared
all 33 shipped files against both commits and matched their bytes and
modes across both archives. The archives have distinct digests.

## Acceptance

The [local session profile](../specs/WST.01-stream-values-and-lifecycle.md#local-session-profile)
runs one temporary child per session. A consumer owns grants and durable
resources. The library owns its callback workers and the local delivery
queue. The tests below use public constructors, sessions and explicit
consumer ports.

| Case | Executed checks | Observation |
| --- | --- | --- |
| WST01-T1 | `values_test.exs`, `priv/vectors/session.json` | All mandatory fields, ceilings, clock ratios, arbitrary role references, malformed text, forged fields and exact encoded bounds were checked. Frames and status were tied to their declared tracks. |
| WST01-T2 | `session_test.exs`, `archive_test.exs` and both installed consumers | The library loaded without starting an application. Wrong profiles and epochs refused before handoff. Duplicate originals returned retained outcomes, changed originals conflicted and evicted originals stayed retired. |
| WST01-T3 | `session_test.exs` and `rtp_test.exs` | Two pending four-byte frames filled the eight-byte track. A separate two-track case enforced a 130-byte total. During one blocked send, 32 offers returned capacity while another session delivered. The first accepted send counted four bytes once. An expired send returned unknown handoff and did not retry. The tests distinguished gaps from repeats, checked both RTP rollovers, lost clock and retained takeover status. |
| WST01-T4 | `session_test.exs` and `waveform_consumer.exs` | Session-scoped process traces recorded the exact worker exit before the release worker started on timeout, receiver loss, abrupt worker death and an invalid reply. A normal release worker exit followed in all four traces. A stalled close returned unconfirmed cleanup. The installed sink retained its exclusive grant across host loss until explicit release and a fresh epoch. |
| WST01-T5 | `rtp_consumer.exs` and `waveform_consumer.exs` | Two isolated projects compiled the same extracted package. The offline receiver delivered an opaque packet with identical status for absent, successful and failed processing. The signed waveform port observed a local sample of −2. Neither project needed a media engine. |

## Executions

Each row ran the package tests and three runs of the installed suites,
using a fresh local build, the pinned macOS archive and the pinned Linux
archive in order. All counts are passes. Both installed suites required
no failures, exclusions or skips. Each checked the loaded modules in a
fresh VM against the selected extraction.

| Host | Elixir | OTP | Package tests | RTP and waveform tests per run |
| --- | --- | --- | ---: | ---: |
| macOS 27.2.1 arm64 | 1.18.4 | 27.3.4.18 | 49 | 6 and 5 |
| macOS 27.2.1 arm64 | 1.20.2 | 29.0.4 | 49 | 6 and 5 |
| Linux 7.2.12 aarch64 guest | 1.20.5 | 28.5.0.10 | 49 | 6 and 5 |

The macOS lanes used separate builds. Each ran the 40 session and RTP
tests under seeds 1 through 12. The current toolchain's full package gate
passed at 96.4% coverage. The Linux guest used four schedulers and the same
offline Hex 2.5.1 image as the [earlier portability checks](cross-platform-streams-2026-12.md).
The first command below runs the focused suite. Use a distinct test build
per toolchain and repeat the final command with each selected archive.

```sh
mix pkg wotex-streams test test/wotex/streams/session_test.exs test/wotex/streams/rtp_test.exs --seed 1
mix pkg wotex-streams test --warnings-as-errors
mix pkg wotex-streams run --no-start bin/check_archive.exs
mix pkg wotex-streams run --no-start bin/check_archive.exs --archive "$ARCHIVE" --sha256 "$DIGEST"
```

## Inputs

| Input under `packages/wotex-streams/` or selected artifact | SHA-256 |
| --- | --- |
| macOS archive | `9dbb8bce9007ee12d74051d8052065ab88a3798a2030fc03f93ee6e87734cb08` |
| Linux archive | `4a2647e4ec563bd608731f0d3dc45ee47703891d7d407d5608aa47617a258dc0` |
| `lib/wotex/streams/worker.ex` | `2876b7f2f92157ae712cfc4e820bf7e90f06d7e7d41c569e59bd735b63f72cdf` |
| `lib/wotex/streams/port.ex` | `95678cfae38d5b96ea73bc5174bdaf027e62dbfa572304c700370823e21293bb` |
| `test/wotex/streams/session_test.exs` | `4437b9c87a23b7371c3cf2eed75298567149607a5c4a698d1c7ac3a602f54a35` |
| `test/wotex/streams/values_test.exs` | `31a2c08140429bb17dad5cf7dede26e83c7bd56fd65402d07bf8c232f8f83d9f` |
| `test/wotex/streams/rtp_test.exs` | `746bd6fd0cd4687fc022c827b33c416f96e9914bbd52e887db008f2b820dd189` |
| `bin/check_archive.exs` | `e582a6975075696934add1fb7b6de0a61cea7611d1be2d5b762dc07fdd041988` |
| `mix.lock` | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |
| `test/wotex/streams/archive_test.exs` | `34e60f2603cd46affc8ed9bc42e00718a9cf25f55e14200ec1c6363ae964be7a` |
| `test/support/rtp_consumer.exs` | `841ef4cce01d33bf2fa079bcef2679f28c13dfd473aa2149a53ccb80874f5cd0` |
| `test/support/waveform_consumer.exs` | `1b1dd91bc9b6ab8b1e718fae142295550e0521ec40995c0212d0e10bf38e26f9` |
| `priv/schemas/rtp.json` | `438083ad5e683651007cffea156ccf7df4d952ad6bfb0a83688d0127367f26b8` |
| `priv/schemas/stream.json` | `4050803a35a94bc5f272b1dd9ba4a084a0f84c4a4e284f13ac1b43097ab10aa4` |
| `priv/vectors/rtp.json` | `c241ad29483e676899b23235d3563cbe5c8b12804e120ce031dd02ca161f2e2d` |
| `priv/vectors/session.json` | `4a013f80a413ead6fd513f2672f6cf2ecdf6b8db5f9de5fe8ccb1dfcc6e7189b` |

The observations cover the temporary local host, the offline plain RTP
reader and the explicit signed waveform sink. A worker exit says nothing
about a remote effect. Supervisors still own resource assignment between
sessions. Live negotiation, protected media, hardware and rendering
require their own protocol and consumer evidence.

## Locating the original files

Each pair of commits has the same Git tree. The results above retain the
revision identifiers used during the runs.

| Recorded revision | Commit in the current history |
| --- | --- |
| `17b9364e6501` | `cf53e5502cc6c6d4211d0cbedd8227a887c89c1a` |
| `14ededce3ac0` | `acdc9d47ec8d0f047d8acdd4db3cb06e4fab38f2` |
