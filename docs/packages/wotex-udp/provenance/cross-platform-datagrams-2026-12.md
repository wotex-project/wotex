# Installed UDP loopback on macOS and Linux ARM64

Version 0.1.0, 2026-12-19. Checked `packages/wotex-udp` at commit
`20d9f0d1b6c886e32e71c43e0703ebe803029055`.
The two pinned artifacts came from commit
`7552a885df58490aab593c8f84c4714d7aca2e3d`.
The checks compared all 16 member names and file bytes against both revisions.
The file modes also matched across the pinned archives. Tar entry order
and Hex metadata order differed, so the two archive digests are distinct.

Each row ran the package tests, then the installed consumer three times,
once with a local build and once with each pinned artifact. All counts
are passes. Each installed run required zero exclusions, skips or failures.

| Host | Elixir | OTP | Package tests | Installed tests per run |
| --- | --- | --- | ---: | ---: |
| macOS 27.2.1 arm64 | 1.18.4 | 27.3.4.18 | 62 | 8 |
| macOS 27.2.1 arm64 | 1.20.2 | 29.0.4 | 62 | 8 |
| Linux 7.2.12 aarch64 guest | 1.20.5 | 28.5.0.10 | 62 | 8 |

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
| macOS archive | `930a405fd80b0166cd6503d04b8efcd3ccd881d44b9c924e234430e95bbf6ba0` |
| Linux archive | `4bef3c07223d7cc7d9fa8a213c68c9e4de97bccedee9c66a2ff3c6f8ad74fd92` |
| `bin/check_archive.exs` | `3cec30ee138e2d436055fd83cdb0d4154ba05dd810f698f9c85bcdcbedc1a80a` |
| `mix.lock` | `8cd26184f0954cedabea9443f0fd3b993dce4b9c9beafb34f65f775d3b8881bb` |
| `test/wotex/udp/archive_test.exs` | `929c70e4455f0f70465eda1864b0a0eb4068318b41599e06b609d0bcea0332c9` |
| `test/support/archive_consumer.exs` | `46db506c162884c307641f81c34ee7fb180ec38f658f061855ecc0cb74e8e35c` |

## Reproduction

Run from the root using a distinct build directory per toolchain. Repeat
the last command for each producer with the corresponding absolute archive
path and expected lowercase digest. On the isolated Linux guest place
`--linux-drops` immediately after the script name in both archive commands.

```sh
mix pkg wotex-udp test --warnings-as-errors
mix pkg wotex-udp run --no-start bin/check_archive.exs
mix pkg wotex-udp run --no-start bin/check_archive.exs --archive "$ARCHIVE" --sha256 "$DIGEST"
```

The Linux run invoked the same Mix tasks in a disposable copy of the
package with offline Hex resolution. The negative tests checked missing
arguments, a relative archive path, a wrong pin, non-archive bytes, a bad
Hex checksum and an incomplete inventory. No refused selection fell back
to a new build.

## Observations

The [installed peer](../specs/WUD.01-datagram-transport.md#installed-loopback-consumer)
received `B1011234000300FF2A` from the exact selected address and port and
replied with `B10212340004FF002A7F` on IPv4 and IPv6. The consumer checked
the length and identifier, the complete reply and the peer's endpoint.
It distinguished identical bytes from different senders, preserved the
empty packet, refused oversized prefixes and required fresh multicast
permission and membership after rebinding.

All nine bursts requested a 2,048-byte receive buffer. The independent
sender accepted 512 numbered 512-byte packets. In each run the consumer
observed three complete packets, 509 unobserved identifiers and an empty
owner mailbox before draining. The Linux runs also sampled the same live
socket inode before and after each burst. The
[Linux socket counter](../specs/WUD.01-datagram-transport.md#isolated-linux-socket-accounting)
increased by 509 in all three runs. No kernel count was available in
the macOS checks. Packet counts and kernel attribution must stay separate
on hosts without that measurement.

These observations apply to isolated loopback. They do not establish
physical interface churn, WLAN delivery or behavior on every kernel and
network configuration.

## Locating the original files

Each pair of commits has the same Git tree. The results above retain the
revision identifiers used during the runs.

| Recorded revision | Commit in the current history |
| --- | --- |
| `20d9f0d1b6c8` | `1003d9fc29e20675b4f482d9ca04bac0ab397dd0` |
| `7552a885df58` | `24c4f0753bacd86a874e7340dad4544d63116923` |
