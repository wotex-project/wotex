# UDP destination selection

On 2026-12-19, the [destination checks](../specs/WUD.01-datagram-transport.md#destination-kinds)
ran on `packages/wotex-udp` at
`de360b277da19ddfbac75daf8c862ed0fc56c394`.

## Address classification

The same two pure constructor tests initially failed at
`4577488c2877b4d47b9c8d1793c605899a37cf2b`. The first called
`Endpoint.broadcast/2` with groups ending in `.255`. The second called
`Endpoint.unicast/3` on IPv4-mapped IPv6 addresses. Neither check
opened a socket.

For the mapped test, the embedded address was `a.1.2.z`, with all 256
first octets and each of 0, 1, 254 and 255 as the final octet. The
test expected ordinary unicast for 720 of those 1,024 tuples. Each
successful endpoint kept its full IPv6 address and survived a round
trip through the socket address map.

| Argument | Earlier unexpected successes | Current unexpected successes |
| --- | ---: | ---: |
| Broadcast with `a.1.2.255` for `a` from 224 to 239 | 16 | 0 |
| Mapped unicast with a group address or final octet 255 | 304 | 0 |
| Mapped unicast with all four IPv4 octets zero | 1 | 0 |

In the installed consumer a genuine multicast endpoint was relabelled
first as broadcast and then as unicast. Three other cases replaced
the address on a mapped unicast endpoint. All five failed validation
and returned `invalid_endpoint` from `send/4` before the body size check.
The owner allowed one byte and each refused call supplied two. A
subsequent one-byte loopback send and receive succeeded on that owner.

## Package and installed checks

| Host | Elixir | OTP | Package tests | Installed cases |
| --- | --- | --- | ---: | ---: |
| macOS arm64 | 1.18.4 | 27.3.4.18 | 72 | 3 × 9 |
| macOS arm64 | 1.20.2 | 29.0.4 | 72 | 3 × 9 |
| Linux arm64 | 1.20.5 | 28.5.0.10 | 72 | 3 × 9 |

Each row used a fresh build and both pinned archives. Three more
isolated Linux guests per pinned archive passed all 24 cases apiece,
including the [fifteen interface cases](multicast-membership-2026-12.md).
Each started with loopback alone. The three ordinary Linux runs also
reconciled 512 accepted burst sends with three receives and 509 kernel
socket drops. The current macOS package gate passed at 95.3% coverage.

| Input | SHA-256 |
| --- | --- |
| macOS package | `8896a59f114990d72b3b794ebe8dd4664f85de78401451413d31a755cfa04120` |
| Linux package | `2431c887410696b04302be6c148963c47fcf8e890eff9e965efef5b46278c88e` |
| `lib/wotex/udp/endpoint.ex` | `0c5994e4d73cbe8cb46aaddc98e12e7acf78aa81e2e54255c249e33ba076685a` |
| `test/wotex/udp/boundary_test.exs` | `cd36a643d6a5148d6567554491fb8038f7d71174b45c6183c78613a146157c55` |
| `test/support/archive_consumer.exs` | `9999ae1e1c77f1beb38f8e926b89ed5278be7c41571b3ede9eb9fe2e37cd1177` |
| `test/support/interface_consumer.exs` | `0f7eea30c55604e135cbe096e5e0eb257933a04967740c2abfe816a5ff256f5c` |
| `bin/check_archive.exs` | `78d323f2e20452946a895784de96134e4ee071397a7c656a5565f5d0e04b3efe` |
| `mix.lock` | `8cd26184f0954cedabea9443f0fd3b993dce4b9c9beafb34f65f775d3b8881bb` |

The two archives had different bytes. All 17 regular files had identical
paths, modes and contents across producers and matched the Git tree.
The checks used `mix pkg wotex-udp test --warnings-as-errors` and the
[installed consumer](../specs/WUD.01-datagram-transport.md#installed-loopback-consumer)
with `--linux-drops` and `--linux-interfaces` as separate Linux runs.

The address rules do not discover a subnet's directed broadcast address.
The results give no evidence of delivery on a physical link or of the
host's handling of a permitted dual-stack route.
