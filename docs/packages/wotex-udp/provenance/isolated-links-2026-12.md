# UDP membership retirement, bind permissions and isolated links

On 2026-12-20 the installed checks exercised `packages/wotex-udp` at commit
`23aeddfa1a92e7334b6a44135ad3b7346690b5f9`, package tree
`b6a2bdc7156ca5155a6e329f12f5dde921411c35`. The
[interface](../specs/WUD.01-datagram-transport.md#isolated-linux-interface-replacement)
and [isolated link](../specs/WUD.01-datagram-transport.md#isolated-linux-permissions-and-delivery-between-hosts)
procedures describe the fixture and byte sequences.

## The queued packet

The earlier Linux archive from the package at
`7eb0af4f59e2df8184b40883b799119802ea3e58` passed **26 of 28** checks.
Its SHA-256 was
`c9bb8d77b17db10ffe63b10b16257a7faa15b3c499af4195c9cb039446cd32b6`.
The checker and interface consumer came from the new revision. The files
checked against that archive came from the earlier revision.

After the socket left its group, the IPv4 group bind still returned
`00 0b ff`. The wildcard bind returned both the earlier `00 fe` unicast
and the stale multicast in one batch. The corresponding IPv6 cases already
refused the stale packet. All three new builds returned a payload-free
membership mismatch for all four cases, left an empty queue and accepted a
fresh delivery after rejoining.

## Installed builds

Each builder ran `mix pkg wotex-udp hex.build`. Each installation checked
all 17 regular members against the selected source and ran the isolated
consumer with the archive path and SHA-256 digest pinned. Both Mac lanes
produced identical bytes.

| Builder | Elixir / OTP | Archive SHA-256 |
| --- | --- | --- |
| macOS 27.2.1 arm64 | 1.18.4 / 27.3.4.18 | `1c590c67e54dd6b3d80e0144fa0ed5d4d977ad782a60f066d02339ffdcff5736` |
| macOS 27.2.1 arm64 | 1.20.2 / 29.0.4 | `1c590c67e54dd6b3d80e0144fa0ed5d4d977ad782a60f066d02339ffdcff5736` |
| Linux 6.8.0-147-generic aarch64 | 1.20.2 / 29.0.4 | `19bff25de530be5c2c0a501072d9d685225a6e9d73ff6e46f70f80a85f339c75` |

Each row below ran against all three builds. The Linux selections include the
nine ordinary cases. Counts refer to one installation of each archive.

| Consumer | Runs | Passed per run |
| --- | ---: | ---: |
| macOS minimum | 3 | 9 |
| macOS current | 3 | 9 |
| Linux with `--linux-interfaces` | 3 | 28 |
| Linux with `--linux-permissions` | 3 | 11 |
| Linux with `--linux-links` | 3 | 14 |
| Linux with `--linux-drops` | 3 | 9 |

Both Linux loopback families refused port 1023 with `eacces` independently
and through the package. The opener retained no additional links or UDP
sockets. Subsequent ephemeral binds succeeded. With the unprivileged threshold
set to zero the two permission cases refused the fixture. With loopback
alone all five link cases and the Python peer refused the fixture.

In each fresh pair of namespaces the Python 3.12.3 peer observed all five
64-byte requests from port 49190 on the selected address. It checked the
full bytes and source before each response. The installed consumer received
the expected 64-byte reply, empty datagram, oversize refusal and final byte.
This exercised both unicast families, IPv4 broadcast and both multicast
families on a virtual bridge without an external route.

Each dedicated Linux drop run counted 512 accepted sends, four complete
receives, 508 socket drops and zero mailbox messages. Each Mac run saw
three complete receives and zero mailbox messages. The remaining 509
datagrams were unobserved on macOS, with no kernel attribution.

## Checker identities

| File under `packages/wotex-udp` | SHA-256 |
| --- | --- |
| `bin/check_archive.exs` | `de3c703029bf82fb166d90dd36343553aceef019f93191d114b2200ca881ead6` |
| `test/support/archive_consumer.exs` | `9999ae1e1c77f1beb38f8e926b89ed5278be7c41571b3ede9eb9fe2e37cd1177` |
| `test/support/interface_consumer.exs` | `52d9030c705bbb0fd65a94881488eb51e6ecfd787efb851160d2bd868e386a6a` |
| `test/support/permission_consumer.exs` | `581b12d5b27a55403591a48d02fa254fb65d41278edece133437e565dd76e95d` |
| `test/support/link_consumer.exs` | `4bd7e9ee74b2cde53c7f07d12b748aca769e22e451671d47e6223168baccc133` |
| `test/support/link_peer.py` | `63363f081dbff97fb3bb74a10e9d8ac442635bf27f795a580ffed80664be5413` |

The results cover the selected software hosts. Physical interfaces, wireless
delivery and permission policies on other platforms remain unverified.
