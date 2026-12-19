# Which multicast packets reach a UDP socket

On 2026-12-19, the [isolated interface consumer](../specs/WUD.01-datagram-transport.md#isolated-linux-interface-replacement)
tested `packages/wotex-udp` at
`87d8a1d3edc4b466a8896a26ebfebc64c4d75d90`. The guest started with loopback
alone. Each multicast case added two dummy interfaces in that namespace
and removed them before returning. No traffic left the guest.

## Before and after

A separate inet driver socket stayed joined to the same group on both
links. For each packet a third socket selected an outgoing link, sent a
copy to the driver socket and then sent the same bytes to the owner's
distinct port. The driver checked the bytes, source address and port.

With the [earlier Linux build](interface-replacement-2026-12.md) from
`ca8a76d337276cdda67baaf7a7853f2a67f57045`, **eight of 23 checks
failed**. The first three bytes, `00 01 ff`, reached the owner before
it had joined. All combinations of IPv4 and IPv6, wildcard and group
binds, and enabled and disabled multicast showed this result. The
other 15 checks passed. The driver, test and checker came from the new
revision. The archive and the source files checked against it came from
the earlier revision.

Both new builds passed all 23 cases in each of three fresh guests.
The nine membership cases covered the eight combinations above plus an
IPv6 wildcard receiving no IPv4 group data. All four enabled combinations
checked the initial join, reception with the selected source and scope,
absence of data from the other link, leave and rejoin. Both enabled
wildcards joined the other link too, left the first link and still
received on the second. The wrong-link check permits either a timeout
or an explicit membership mismatch on IPv6. In both cases an immediate
follow-up poll must find no data.

The IPv6 wildcard unicast case received an empty packet and 64 bytes
in order. A 65-byte packet and a 4,096-byte packet each failed a batch
with the 64-byte limit. The next poll received the following byte
intact. A deadline expired on an empty socket and close canceled a
pending receive. The other cases repeated the eight ordinary checks
and the five interface changes in the earlier report.

## Runs

| Host and toolchain | Package tests | Ordinary installed checks | Separate interface runs |
| --- | ---: | ---: | ---: |
| macOS arm64, Elixir 1.18.4, OTP 27.3.4.18 | 70 | 3 × 8 | Linux only |
| macOS arm64, Elixir 1.20.2, OTP 29.0.4 | 70 | 3 × 8 | Linux only |
| Linux arm64, Elixir 1.20.5, OTP 28.5.0.10 | 70 | 3 × 8 | 6 × 23 |

Each toolchain ran the ordinary suite against a fresh build and both
pinned archives. Each burst made 512 locally accepted sends, received
three complete datagrams and observed an empty owner mailbox before
draining. Each ordinary Linux run also measured a socket drop counter
increase of 509. The interface runs left counter observation off.
The Linux guest used kernel `7.2.12-orbstack-00394-gbecdd6130068`.
These runs provide no evidence for physical interface replacement or
multicast permissions on a deployed network.

## Reproduction

Run the package tests and ordinary consumer from the repository root.
Repeat the pinned command with each new archive. The ordinary Linux
runs also put `--linux-drops` immediately after the script name.

```sh
mix pkg wotex-udp test --warnings-as-errors
mix pkg wotex-udp run --no-start bin/check_archive.exs
mix pkg wotex-udp run --no-start bin/check_archive.exs \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```

Use a separate disposable Linux network namespace for each interface
run, with only loopback, the `ip` utility, dummy link support and
administration confined to that namespace. The source copy in each
guest used the equivalent package-local invocation.

```sh
mix pkg wotex-udp run --no-start bin/check_archive.exs \
  --linux-interfaces --archive "$ARCHIVE" --sha256 "$DIGEST"
```

## Compared inputs

All 17 regular files had the same names, contents and modes in both
archives and in the tested Git tree. The archive bytes differed.

| Archive | SHA-256 |
| --- | --- |
| Earlier Linux | `63bbd84aa89cbaf8fd7f57dc800157c20e8d57e6ff45328fc0ac47ab6f25786a` |
| macOS | `384824fb38edf8af03886833a40aac045904d2da1d9045f3bd52a2b8c77a907b` |
| Linux | `5eee7c41cb9c1bd680d0d2c8a23f35cf0064e0add572ccb2d2fb300b5c3bd75b` |

| Path under `packages/wotex-udp` | SHA-256 |
| --- | --- |
| `lib/wotex/udp/membership.ex` | `4a84654797eecff992b9cfbf054ffd8a1950b5363859705d9def4acce918999b` |
| `lib/wotex/udp/backend.ex` | `09d8023359bc1002666a4879fff6c41b9e137ba8f520065cf209f1dff33f634d` |
| `lib/wotex/udp/error.ex` | `8b18d66451b4db033766cebd0a5a357276308178efc86be66f4b3a3ab585f5f1` |
| `test/wotex/udp/membership_test.exs` | `78525e3eaae8872bfc5c87812e26a46b1a381680c0f39db7199a89fabf7db697` |
| `lib/wotex/udp/owner.ex` | `2de91d71967269afe02a165e114a9b1c5385cbba2e76240a8d8c97c7367e5103` |
| `lib/wotex/udp/admission.ex` | `a6590bc3ea0756cff6519b5ddb5ba6e496b00c86885a64ec60163549f076c588` |
| `lib/wotex/udp.ex` | `379f2a7deff7202f9f00f299a4a0636217abd497c959524f464ee4759b1174d9` |
| `test/wotex/udp/transport_test.exs` | `a72e607f2cb054b1228fdfbcfe9539844ba06a8d733ed255de49df75b1b1b4df` |
| `test/support/interface_consumer.exs` | `0f7eea30c55604e135cbe096e5e0eb257933a04967740c2abfe816a5ff256f5c` |
| `bin/check_archive.exs` | `da1352826bfbc41a7f61c85c1d0b0b525406317aacf6bd25a2d98aee149b45cc` |
| `mix.lock` | `8cd26184f0954cedabea9443f0fd3b993dce4b9c9beafb34f65f775d3b8881bb` |
| `test/wotex/udp/archive_test.exs` | `70cc4fa3786b22b81a6f49c5360ac648b6fd7d98ac3c0f7996abba901354bb71` |
| `test/support/archive_consumer.exs` | `46db506c162884c307641f81c34ee7fb180ec38f658f061855ecc0cb74e8e35c` |
