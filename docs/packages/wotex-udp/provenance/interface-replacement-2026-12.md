# Installed multicast route loss and replacement

On 2026-12-19, the [isolated interface checks](../specs/WUD.01-datagram-transport.md#isolated-linux-interface-replacement)
ran against `packages/wotex-udp` at commit
`3b9ba943a95c367435413d0132ed01169a933fe4`. The two producer archives had
different digests. All 16 member names, byte contents and file modes
matched across the builds. Each member's contents matched the named commit.

## Outcomes

| Environment | Package tests | Ordinary consumer runs | Interface consumer runs |
| --- | ---: | --- | --- |
| macOS arm64, Elixir 1.18.4, OTP 27.3.4.18 | 64 | 3 × 8 | Outside this Linux case |
| macOS arm64, Elixir 1.20.2, OTP 29.0.4 | 64 | 3 × 8 | Outside this Linux case |
| Linux arm64, Elixir 1.20.5, OTP 28.5.0.10 | 64 | 3 × 8 | 6 × 13 |

All rows passed without skips or exclusions. The three ordinary runs on each
toolchain used a new local build followed by each pinned archive. Each
[Linux socket counter check](../specs/WUD.01-datagram-transport.md#isolated-linux-socket-accounting)
recorded 512 locally accepted frames, three complete observations and a
drop counter increase of 509. The mailbox length was zero before draining.
The macOS cases also observed three complete frames and did not read a
kernel counter.

Each pinned archive ran in three separate Linux guests with only loopback
initially available. The 13 cases per guest included the eight ordinary
cases and five changes to test-owned dummy interfaces. For IPv4 and IPv6,
the peer received the first multicast datagram from the selected source and
port. Taking the link down or removing it stopped the original owner.
Removing only its IPv4 address had the same effect. A second unicast had
already occupied the other available slot. It returned `closed` and the
loopback peer received no bytes. The multicast peer saw no fallback packet on either
membership. The new owner used the same port, a new membership and the other
interface. The old handle failed. Only loopback remained after each case.

As a control, the same checker and consumer ran against the Linux archive
of `packages/wotex-udp` at `9b8744b4cb1e5733deb2d6498b0d2ab87e354b89`.
All 16 member contents matched that earlier commit. The eight ordinary
checks passed. All five new assertions failed. In each case the previous
owner stayed alive, the queued unicast returned `:ok` and the observer
received the three bytes `00 ff 03`.

## Reproduction

Use the [ordinary archive procedure](cross-platform-datagrams-2026-12.md#reproduction)
with the pins below. Run the separate interface selection in a fresh Linux
network namespace for each pin. The guest used kernel
`7.2.12-orbstack-00394-gbecdd6130068`, the local Elixir image identified
below, Hex 2.5.1 and four schedulers. Its only added capability was
`NET_ADMIN` in the disposable namespace. There was no external network or
host network access. The guest used the `ip` applet from Debian arm64
`busybox-static` 1.37.0-6+b9. From the repository root, with the selected
producer's absolute archive path and digest, run

```sh
mix pkg wotex-udp run --no-start bin/check_archive.exs \\
  --linux-interfaces --archive "$ARCHIVE" --sha256 "$DIGEST"
```

The source tree in the isolated guest used the equivalent
`elixir bin/check_archive.exs` invocation with the same arguments. No route
control utility or test peer ships in the package.

## Bound inputs

| Input | SHA-256 |
| --- | --- |
| macOS archive | `cb8b4284fbd02226aa1f6fb419466f9b99f7e9349c2a23ac50f4351ba33631a1` |
| Linux archive | `63bbd84aa89cbaf8fd7f57dc800157c20e8d57e6ff45328fc0ac47ab6f25786a` |
| Prior Linux archive | `4bef3c07223d7cc7d9fa8a213c68c9e4de97bccedee9c66a2ff3c6f8ad74fd92` |
| Linux image | `cbb56e2dbdb08989d6655e8a1c862d5fb735470c6a1fa1623545be655931c64f` |
| BusyBox executable | `7d93682be37cf6ed46699f6fff546b80bf133cf8ec342c2d04bc23387f78bc34` |
| `lib/wotex/udp/owner.ex` | `2de91d71967269afe02a165e114a9b1c5385cbba2e76240a8d8c97c7367e5103` |
| `lib/wotex/udp/admission.ex` | `a6590bc3ea0756cff6519b5ddb5ba6e496b00c86885a64ec60163549f076c588` |
| `lib/wotex/udp.ex` | `c4bf9f32542eff062f96007e2a59dd946a157eba42b8852f137ad3583ce8e544` |
| `test/wotex/udp/transport_test.exs` | `a72e607f2cb054b1228fdfbcfe9539844ba06a8d733ed255de49df75b1b1b4df` |
| `test/support/interface_consumer.exs` | `9d65418757c60f53882edad1daeecb6206f7f66a661cc8ca181d0c30b2e4d3c4` |
| `bin/check_archive.exs` | `08153468cea1766a9a95a6424d18c4b9fd89d9080a4b0d84b3a27970b6af678d` |
| `mix.lock` | `8cd26184f0954cedabea9443f0fd3b993dce4b9c9beafb34f65f775d3b8881bb` |
| `test/wotex/udp/archive_test.exs` | `70cc4fa3786b22b81a6f49c5360ac648b6fd7d98ac3c0f7996abba901354bb71` |
| `test/support/archive_consumer.exs` | `46db506c162884c307641f81c34ee7fb180ec38f658f061855ecc0cb74e8e35c` |

These results cover reported socket failures and software link changes.
They do not qualify physical network churn, device permissions or silent
route changes. The consumer still owns independent interface monitoring.

## Locating the original files

Each pair of commits has the same Git tree. The results above retain the
revision identifiers used during the runs.

| Recorded revision | Commit in the current history |
| --- | --- |
| `3b9ba943a95c` | `ca8a76d337276cdda67baaf7a7853f2a67f57045` |
| `9b8744b4cb1e` | `9977b0079f9149e243c89449c8633d007fa4ce1b` |
