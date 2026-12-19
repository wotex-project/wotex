# Delivery across five consumer processing outcomes

On 2026-12-19, `packages/wotex-streams` at
`930c1e05fd5e62db973adadf4ebd82811da4169d` exercised
[WST02-T5](../specs/WST.02-protocol-profile-allocation.md#independent-consumer-processing).
The package tree was `03cf55f8bf1b39bbe89cb69784c1a8d5b019ce0d`.

## What the consumer observed

Five fresh sessions accepted the same verified report and four packets
from the [offline sender](offline-sender-2026-12.md). The consumer knew
the signed big-endian layout from the synthetic input. The reader
treated the payload as opaque.

| Sample limit | Output byte limit | Consumer result |
| ---: | ---: | --- |
| Absent | Absent | No decoder |
| 2,375 | 4,796 | Decoder refused the last block |
| 2,376 | Absent | Decoded the entire ramp |
| 2,376 | 4,795 | Renderer refused before writing |
| 2,376 | 4,796 | Complete mono WAVE in memory |

All five histories matched exactly, including each packet result, every
frame, the report mapping, all eight status observations and the open,
start and close results. Each outstanding frame held the full 1,188-byte
slot. Each release returned it to zero. The decoder refusal also released
the final slot. All sessions ended normally after 4,752 accepted bytes.
No report supplied a trusted clock, and no session claimed playback.

## Independent comparison

Python 3.15.3 `wave` generated a separate reference. It wrote the
integers −1,188 through 1,187 in order as little-endian signed 16-bit
samples, in four blocks of 594 samples at 48,000 Hz. The resulting
4,796 bytes had SHA-256
`218a9a6653017ae7b243ee50c638f6097b09746f615e9414b52897eb703368ed`.
The extracted consumer compared the digest of its complete file on
each run.

In an additional macOS run, a disposable consumer copy wrote that
in-memory result to a private file for inspection. Every byte matched
the Python output. Reading the file with `wave` recovered every original
sample. FFmpeg 9.1, the [same executable](offline-sender-2026-12.md#how-the-sender-files-were-made)
used for the input, also reproduced all 4,752 original bytes through
`ffmpeg -v error -nostdin -f wav -i pipe:0 -f s16be pipe:1`.
The reader and its normal tests require neither external tool.

Four separate consumer changes each failed the new assertion case.
They reversed sample byte order, excluded the exact sample limit,
excluded the exact output limit or added a downstream field to one
session's close result. These checks and the inspection run are
separate from the installation counts below.

## Installed artifacts

The archive checker compiled two independent consumers. It ran the eight
RTP and six waveform cases without recompiling or starting applications.
Each host used a fresh build and both pinned archives. All 34 shipped
member paths, modes and bytes matched Git and each other.

| Host | Elixir | OTP | Package tests | Installed cases |
| --- | --- | --- | ---: | ---: |
| macOS ARM64 | 1.18.4 | 27.3.4.18 | 54 | 42 |
| macOS ARM64 | 1.20.2 | 29.0.4 | 54 | 42 |
| Linux ARM64 guest | 1.20.5 | 28.5.0.10 | 54 | 42 |

| Input | SHA-256 |
| --- | --- |
| macOS archive | `1054145c17d73eaf62034538bde3cabf329630e41f7c6edbfe70dabe29baac1c` |
| Linux archive | `5a86045abe9123d112a474f988e1c66121e94f88e950e2898a05ea0fa97f27da` |
| `test/support/rtp_sender.json` | `5d8ad1b67f604a30746eb2e79ebe2aafaec84f93f87941e9cf838ecc6aa89f30` |
| `bin/check_archive.exs` | `2e77769967773563c31344c3c3f245a1fae9aab1ca10b5f9475e3a4de0a105e4` |
| `test/support/rtp_consumer.exs` | `71a369f1393a383ea98b7d73fa4d2f40f7702580811801dff3343fa55f24e214` |
| `test/support/waveform_consumer.exs` | `6259e07f14fb95f25bdc0485d4938445ac72cbb37ccb9c0f80252e5f60c8b54f` |

Run these commands from the repository root. Supply the absolute path and
digest of each archive in turn.

```sh
mix pkg wotex-streams test --warnings-as-errors
mix pkg wotex-streams run --no-start bin/check_archive.exs
mix pkg wotex-streams run --no-start bin/check_archive.exs \
  --archive "$ARCHIVE" --sha256 "$SHA256"
```

This comparison covers the selected offline receiver. It adds no live
peer, new protocol registration, decoder or audio device to the library.
