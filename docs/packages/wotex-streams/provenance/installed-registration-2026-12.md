# Checking a registration before stream setup

Version 0.1.0, 2026-12-19. Checked `packages/wotex-streams` at commit
`eeaf70f066d123fd0a31d51b22ce9639c6163a4f`, tree
`5e5ed4888c303831dcf00d5ca5cede71eba93ce7`.

Commit `08f8c696f4193205562e1de90273fce578c48bb2` contains the same
Git tree as the tested revision.

## What the two consumers checked

The [registration contract](../specs/WST.02-protocol-profile-allocation.md)
requires the caller to supply its own approved pin. Each consumer compared
the inputs selected by the archive check with inputs from its installation.
The offline RTP receiver used the implementation, schema and packet vectors.
The local waveform sink used its own implementation and the session vector.

Both admitted the exact encoded size and refused the same registration
with one byte less capacity. Missing requirements, changed contracts,
unsupported tracks and an unlisted control failed before opening a session.
Package tests also covered multiple tracks, unknown fields, forged structs,
node count, reference length and depth bounds.

A 44.1 kHz track passed the generic format comparison. The receiver then
refused it because the selected binding requires 48 kHz. The consumer
could reproduce that refusal without resolving its private source.
The sink separately checked the direction and the lifecycle contract.
These checks cover WST02-01 and the offline cases of WST02-T1 and WST02-T5.
Rejecting a foreign registration gives no evidence of live negotiation,
peer authentication or delivery for WST02-T2 through WST02-T4.

## Executions

Both Hex archives contained the same 34 files. File bytes and modes matched
the committed tree. Each environment ran the package tests, then both
installed suites three times, first with a fresh build and then with each
pinned archive. Each installation used two fresh Mix projects with the
extracted package as their dependency. All counts below are passes. Both
suites checked their exact test count and reported no skips or exclusions.
The recorded consumer digests matched the source files in all nine runs.

| Environment | Elixir | OTP | Package | RTP per run | Waveform per run |
| --- | --- | --- | ---: | ---: | ---: |
| macOS arm64 | 1.18.4 | 27.3.4.18 | 54 | 6 | 6 |
| macOS arm64 | 1.20.2 | 29.0.4 | 54 | 6 | 6 |
| Linux 7.2.12 aarch64 guest | 1.20.5 | 28.5.0.10 | 54 | 6 | 6 |

The macOS builds used separate build directories. The Linux guest used
four schedulers, Hex 2.5.1 and disabled networking with image id
`sha256:cbb56e2dbdb08989d6655e8a1c862d5fb735470c6a1fa1623545be655931c64f`.
The current macOS package gate measured 96.6% coverage.

| Archive producer | SHA-256 |
| --- | --- |
| macOS | `1054145c17d73eaf62034538bde3cabf329630e41f7c6edbfe70dabe29baac1c` |
| Linux | `5a86045abe9123d112a474f988e1c66121e94f88e950e2898a05ea0fa97f27da` |

From the repository root, run the last command once per pinned archive
with its absolute path and corresponding digest.

```sh
mix pkg wotex-streams test --warnings-as-errors
mix pkg wotex-streams run --no-start bin/check_archive.exs
mix pkg wotex-streams run --no-start bin/check_archive.exs \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```

## Input identities

Paths are relative to `packages/wotex-streams`.

| Input | SHA-256 |
| --- | --- |
| `lib/wotex/streams/registration.ex` | `36c0edcf3e1e7aa8be5c96acfd9fc4612f784ff8f1947799dcc03ce36f3c7436` |
| `lib/wotex/streams/schema.ex` | `2975849023362c19dd8316262d7a04c9fedfa9836073caefcac524789f9f1448` |
| `test/wotex/streams/registration_test.exs` | `81d632ba60d6efd65ee2a2127f5e7ba8e5a8769d01023a48fda308367da32ebe` |
| `lib/wotex/streams/worker.ex` | `2876b7f2f92157ae712cfc4e820bf7e90f06d7e7d41c569e59bd735b63f72cdf` |
| `lib/wotex/streams/port.ex` | `95678cfae38d5b96ea73bc5174bdaf027e62dbfa572304c700370823e21293bb` |
| `test/wotex/streams/session_test.exs` | `4437b9c87a23b7371c3cf2eed75298567149607a5c4a698d1c7ac3a602f54a35` |
| `test/wotex/streams/values_test.exs` | `31a2c08140429bb17dad5cf7dede26e83c7bd56fd65402d07bf8c232f8f83d9f` |
| `test/wotex/streams/rtp_test.exs` | `746bd6fd0cd4687fc022c827b33c416f96e9914bbd52e887db008f2b820dd189` |
| `bin/check_archive.exs` | `4602bd0be31b13f8a4e16238d6a10b3dca3367094f3c3af1bec1028d19028063` |
| `mix.lock` | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |
| `test/wotex/streams/archive_test.exs` | `34e60f2603cd46affc8ed9bc42e00718a9cf25f55e14200ec1c6363ae964be7a` |
| `test/support/rtp_consumer.exs` | `fe1d73ad16c7e7b70f1ff697ec5df2243afd26281b1a8b1aad08dce84418f81f` |
| `test/support/waveform_consumer.exs` | `6259e07f14fb95f25bdc0485d4938445ac72cbb37ccb9c0f80252e5f60c8b54f` |
| `priv/schemas/rtp.json` | `438083ad5e683651007cffea156ccf7df4d952ad6bfb0a83688d0127367f26b8` |
| `priv/schemas/stream.json` | `1cbe56053f4db49d9a17febdbe146771436c409ed2a8d8cf3d1e5d8629d58d4f` |
| `priv/vectors/rtp.json` | `c241ad29483e676899b23235d3563cbe5c8b12804e120ce031dd02ca161f2e2d` |
| `priv/vectors/session.json` | `4a013f80a413ead6fd513f2672f6cf2ecdf6b8db5f9de5fe8ccb1dfcc6e7189b` |
