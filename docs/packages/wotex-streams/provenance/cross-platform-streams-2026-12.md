# Installed stream consumers on macOS and Linux ARM64

Version 0.1.0, 2026-12-19. Checked `packages/wotex-streams` at commit
`2b4aa7546a3fb9d0ed6c13a8ee4503b6cd5eecfc`.
The two pinned artifacts came from commit
`7552a885df58490aab593c8f84c4714d7aca2e3d`.
The checks compared all 33 member names and file bytes against both revisions.
The file modes also matched across the pinned archives. Tar entry order
and Hex metadata order differed, so the two archive digests are distinct.

Each row ran the package tests, then both installed consumers three times,
once with a local build and once with each pinned artifact. All counts
are passes. Each installed run required zero exclusions, skips or failures.

| Host | Elixir | OTP | Package tests | RTP and waveform tests per run |
| --- | --- | --- | ---: | ---: |
| macOS 27.2.1 arm64 | 1.18.4 | 27.3.4.18 | 44 | 6 and 5 |
| macOS 27.2.1 arm64 | 1.20.2 | 29.0.4 | 44 | 6 and 5 |
| Linux 7.2.12 aarch64 guest | 1.20.5 | 28.5.0.10 | 44 | 6 and 5 |

The Linux guest used a local Hex Elixir image with ID
`sha256:cbb56e2dbdb08989d6655e8a1c862d5fb735470c6a1fa1623545be655931c64f`,
Hex 2.5.1, four schedulers and an isolated network with loopback only.
Its package tree came from `git -c tar.umask=0022 archive`. The package
tests used the locked dependencies. Each installed project compiled only
the extracted library and had its own build directory. No sibling checkout
or coverage tool was visible to the installed consumer.

## Inputs

| Input | SHA-256 |
| --- | --- |
| macOS archive | `a315de977f5f8502c63c403dab4066536222fcbf6d23d0daad5bde34665a1513` |
| Linux archive | `8ae267ace6a465175d71cd0d6420f616f1bfc938c635ba5a53c9398f0e260cfc` |
| `bin/check_archive.exs` | `e582a6975075696934add1fb7b6de0a61cea7611d1be2d5b762dc07fdd041988` |
| `mix.lock` | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |
| `test/wotex/streams/archive_test.exs` | `34e60f2603cd46affc8ed9bc42e00718a9cf25f55e14200ec1c6363ae964be7a` |
| `test/support/rtp_consumer.exs` | `841ef4cce01d33bf2fa079bcef2679f28c13dfd473aa2149a53ccb80874f5cd0` |
| `test/support/waveform_consumer.exs` | `1b1dd91bc9b6ab8b1e718fae142295550e0521ec40995c0212d0e10bf38e26f9` |
| `priv/schemas/rtp.json` | `438083ad5e683651007cffea156ccf7df4d952ad6bfb0a83688d0127367f26b8` |
| `priv/schemas/stream.json` | `4050803a35a94bc5f272b1dd9ba4a084a0f84c4a4e284f13ac1b43097ab10aa4` |
| `priv/vectors/rtp.json` | `c241ad29483e676899b23235d3563cbe5c8b12804e120ce031dd02ca161f2e2d` |
| `priv/vectors/session.json` | `4a013f80a413ead6fd513f2672f6cf2ecdf6b8db5f9de5fe8ccb1dfcc6e7189b` |

## Reproduction

Run from the root using a distinct build directory per toolchain. Repeat
the last command for each producer with the corresponding absolute archive
path and expected lowercase digest.

```sh
mix pkg wotex-streams test --warnings-as-errors
mix pkg wotex-streams run --no-start bin/check_archive.exs
mix pkg wotex-streams run --no-start bin/check_archive.exs --archive "$ARCHIVE" --sha256 "$DIGEST"
```

The Linux run invoked the same Mix tasks in a disposable copy of the
package with offline Hex resolution. The negative tests checked missing
arguments, a relative archive path, a wrong pin, non-archive bytes, a bad
Hex checksum and an incomplete inventory. No refused selection fell back
to a new build.

## Observations

Both projects used a separate VM for `mix test --no-compile --no-start`
after compilation. They checked every library module's compiled path and
extracted source path. The stream application was passive. The RTP reader
bound its registration to the extracted schema, vectors and implementation.
Its independent sender exercised 51 datagrams across three sequence
rollovers, all 64 CNAME lengths and the refusal cases for oversized steps.
The separate signed-sample producer tested delivery credit, interrupted
start, failed cleanup and replacement with fresh epochs. These repeated
the [earlier installed observations](installed-streams-2026-12.md) with
both pinned archives.

The inspected formats are the offline plain RTP receiver and the local
waveform port. The software runs supply no live negotiation, protected
media, remote release, physical synchronization or rendering evidence.

## Locating the original files

Each pair of commits has the same Git tree. The results above retain the
revision identifiers used during the runs.

| Recorded revision | Commit in the current history |
| --- | --- |
| `2b4aa7546a3f` | `7b032e683cf5b163fac0b153119d5882c98fd0ff` |
| `7552a885df58` | `24c4f0753bacd86a874e7340dad4544d63116923` |
