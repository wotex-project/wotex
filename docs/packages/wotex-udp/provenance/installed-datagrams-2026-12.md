# Installed datagram transport on macOS

On 2026-12-19, the [loopback checks](../specs/WUD.01-datagram-transport.md#installed-loopback-consumer)
ran against `packages/wotex-udp` at commit
`1915f54c074a7f9c2342d3e2196c759b44924d52` on macOS 27.2.1, arm64.
Each toolchain ran the package tests once and the installed consumer in three
fresh directories. All runs had zero failures, skips and exclusions.

Commit `5ee7dc3fd0b6170a3ba67cf96f3561330a9375ca` contains the same
Git tree as the tested revision.

| Elixir | Erlang/OTP | Package tests | Consumer cases per run | Archive members compared |
| --- | --- | ---: | ---: | ---: |
| 1.18.4 | 27.3.4.18 | 59 | 8 | 16 |
| 1.20.2 | 29.0.4 | 59 | 8 | 16 |

Run these commands from the repository root with the selected toolchain.
The minimum run used a separate parent build directory. The checker clears
the inherited build, dependency and code paths for each installed project.

```sh
mix pkg wotex-udp test --warnings-as-errors
mix pkg wotex-udp run --no-start bin/check_archive.exs
```

## Observations

The consumer checked passive load, every package module's source and compiled
location, shutdown and reuse of the bound port. On both IPv4 and IPv6 the
independent inet driver received `B1011234000300FF2A` from the exact selected
loopback address and port. It parsed the request identifier, length and
payload and replied with `B10212340004FF002A7F`. The library delivered the
intact reply and the peer's source address. The consumer alone interpreted
these synthetic frames.

A separate batch check preserved identical data from different source ports
and left a third, empty datagram for the next receive. All over-limit cases
rejected the offending datagram before delivery, including after a valid
entry in a batch. Replacing a multicast owner on the same port required
fresh permission and membership.

Each of the six passive burst runs produced the same counts with a requested
2,048-byte receive buffer. The independent sender accepted all 512 sends.
The receiver saw three distinct complete 512-byte packets, leaving 509
unobserved. Its owner mailbox held zero messages before the first read.
These counts describe this run. They establish neither an exact kernel drop
count nor a delivery guarantee. Physical interface churn, WLAN delivery and
Linux/ARM qualification remain open.

## Inputs

Paths below are relative to the package at the commit above. The installed
consumer used the extracted library with no other package dependencies.

| Input | SHA-256 |
| --- | --- |
| `wotex_udp` archive | `930a405fd80b0166cd6503d04b8efcd3ccd881d44b9c924e234430e95bbf6ba0` |
| `mix.lock` | `8cd26184f0954cedabea9443f0fd3b993dce4b9c9beafb34f65f775d3b8881bb` |
| `bin/check_archive.exs` | `bda8f730fc406aa8194777502ae5c839e103408ed93e08084a55e314e03a679a` |
| `test/support/archive_consumer.exs` | `1c3a581784551609763869cd1277af70f723cf03fe417513b8a61c0065bcefea` |
| `test/wotex/udp/boundary_test.exs` | `7708eb57505371548055ffe5aabb0d7e851eeab21b42bc8ffd7cd1b28dd5e65b` |
| `test/wotex/udp/transport_test.exs` | `f53d05d163172acaa2f22055508cd021c6e8aa52d013fedff6e0e1095e81edc6` |
