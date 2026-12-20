# UDP group limits in extracted packages

On 2026-12-20 the consumer exercised [WUD.01 0.9.0-target](../specs/WUD.01-datagram-transport.md)
at commit `a057bfc00525bbe47a3a01e6bb95d83f2b18c76d`. The Git tree for
`packages/wotex-udp` was `60fbea9ba874be2d28d619ebfbde8a78f0c276cc`.
The tests ran on loopback and private virtual links. Physical interface
changes, WLAN delivery and other kernels remain unqualified.

## What reached the peer

The [group limits](../specs/WUD.01-datagram-transport.md#group-send-limits)
apply to the first submission of each broadcast or multicast datagram.
With two attempts and three bytes available, the installed consumer sent
three bytes on IPv4 multicast. A further byte returned `overload`.
The first empty send succeeded and the second returned `overload`.
The independent peer received only `00 ff 07`, the empty datagram and
`02` from the subsequent unicast on the same socket. It checked the
source address and port and polled once more for extra traffic.

For the [private link](../specs/WUD.01-datagram-transport.md#isolated-linux-permissions-and-delivery-between-hosts),
the sender bound port 49190. The Python peer saw exactly five 64-byte
requests per run. Both IPv4 group cases opted into broadcast and multicast.
Spending the single attempt on broadcast prevented the following empty
multicast. The reverse order also held. The IPv6 multicast case refused
the second send on the same scope. The peer checked each request byte and
source, answered once with four packets of lengths 64, 0, 65 and 1, and
observed no extra request in the final 100 milliseconds.

## Exact inputs and results

Three builders ran `mix pkg wotex-udp hex.build`. Each installation checked
the selected archive's SHA-256, checksum and all 18 members before running
`mix pkg wotex-udp run --no-start bin/check_archive.exs` with the applicable
selection followed by `--archive "$ARCHIVE" --sha256 "$DIGEST"`.

| Builder | Elixir / OTP | Archive SHA-256 |
| --- | --- | --- |
| macOS 27.2.1 arm64 | 1.18.4 / 27.3.4.18 | `1999245cf0faa43416c177e8efec973620ee23f653de040a54cd15d3d17c030b` |
| macOS 27.2.1 arm64 | 1.20.2 / 29.0.4 | `1999245cf0faa43416c177e8efec973620ee23f653de040a54cd15d3d17c030b` |
| Linux 6.8.0-147-generic aarch64 | 1.20.2 / 29.0.4 | `36ea4a174d8ba602fa05108c7479a34e8085486b927d4aa53ab77b6102a325a3` |

Each row below ran once with each builder's archive. Every Linux
selection includes the ten ordinary installed checks.

| Consumer | Selection | Installations | Passed per installation |
| --- | --- | ---: | ---: |
| macOS minimum | ordinary | 3 | 10 |
| macOS current | ordinary | 3 | 10 |
| Linux | `--linux-permissions` | 3 | 12 |
| Linux | `--linux-links` | 3 | 15 |
| Linux | `--linux-interfaces` | 3 | 29 |
| Linux | `--linux-drops` | 3 | 10 |

All 18 runs accepted 512 local sends during the slow receiver test. The
owner mailbox was empty before draining. The two Mac lanes observed three
whole packets per run. Only the Linux drop checks measured the socket
counter, which reported 508 drops alongside four delivered packets per run.
The [earlier membership results](isolated-links-2026-12.md) identify
the separate negative controls for queued packets and network setup.

The source suite passed all 86 cases on each toolchain. The six cases in
`test/wotex/udp/group_rate_test.exs` include exact expiry, simultaneous
empty sends, byte conservation on refusal, owner and handle checks,
failure after dispatch and 24 concurrent callers competing for four slots.
The ordinary installed consumer at `test/support/archive_consumer.exs`
had SHA-256 `f1567a61dc152ea9f2bde3b334d316167e6b5d3f7d7bc5de54567685aa191d1c`.
The link consumer and peer were `test/support/link_consumer.exs`
and `test/support/link_peer.py` from the same package tree.
