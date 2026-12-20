# Zigbee installed recovery evidence

On 2026-12-20 the independent consumers exercised
[offline recovery](../specs/WZG.02-network-zcl.md#installed-offline-store-exercise)
and [UART reporting](../specs/WZG.03-hardware-evidence.md#reporting-observations)
from `packages/wotex-zigbee` at commit
`5c93bff5dc6eda0e1d6aa2409d383b3e922df4fb`, package tree
`2d859e3afb01283a691ef423ee09bc2efb7b4ba4`.

## Results

| Host | Elixir / OTP | Hex | Package | Installed recovery | Installed UART |
| --- | --- | --- | ---: | ---: | ---: |
| macOS arm64, Darwin 27.2.0 | 1.18.4 / 27.3.4.18 | 2.5.1 | 415 | 39 | 48 |
| macOS arm64, Darwin 27.2.0 | 1.20.2 / 29.0.4 | 2.5.1 | 415 | 39 | 48 |
| Ubuntu arm64, Linux 6.8.0-147 | 1.20.2 / 29.0.4 | 2.8.0 | 415 | 39 | 48 |

All runs passed. Each package run included 414 tests and one doctest.
Each host then installed all three archives separately for each suite.
Every installation verified 63 files, 59 Zigbee modules, eight UART
modules and the local driver. Both macOS builds produced the same
archive. The Linux archive used a different entry order. Paths, modes,
sizes and file contents matched across all three.

## What survived a restart

The consumer stored synthetic generation records and sealed images on
a local filesystem. A restore advanced the counters once. When twelve
callers competed for the same image, one committed the import. The
consumer rejected stale watermarks, exhausted counters, changed images,
expired grants and reuse. Retirement required a separate grant and left
no enrolled peers.

A crash before reserving a generation left the previous record current.
A crash after reservation but before publishing the record left an
incomplete generation. The store refused both operations. After publication,
a lost acknowledgement could not make the image usable again. Removing
the newest record while leaving its generation directory also prevented
reuse. A development run that selected only the newest available record
had incorrectly restored that image twice.

These results cover process loss with a private test directory. They
exclude power loss, rollback of the entire directory, production storage,
real network keys and coordinator memory. The UART cases used an independent
Python peer on a private pseudoterminal. No physical coordinator, device,
radio or long-duration soak was involved.

## Reproduction

Run the package suite and build once per toolchain. Transfer the archives
with their independently retained digests. Run both consumer commands for
each pair of host and archive. Use absolute archive paths and the pinned
dependencies, including Circuits.UART for both consumers. The UART cases
also require Python 3 and a working pseudoterminal.

```sh
mix pkg wotex-zigbee test --warnings-as-errors
mix pkg wotex-zigbee hex.build --output "$ARCHIVE"
MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_archive.exs --continuity-consumer \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```

| Input | SHA-256 |
| --- | --- |
| `Current Mac archive` | `e11f78eb9955cad501f9d5d4920240cbf7bd165a32125b55ecb4161e7eec2392` |
| `Minimum Mac archive` | `e11f78eb9955cad501f9d5d4920240cbf7bd165a32125b55ecb4161e7eec2392` |
| `Linux archive` | `25618875b363e46f3ada835dbe1e779bf4305b969405b57af27f9222c595f801` |
| `Current Mac driver` | `fe70bf3a0c913037f589259e8477d51f5b3e9887609671b5629a7ed7790079f9` |
| `Minimum Mac driver` | `75be7690c1dded92f4ec14dae7c0ae3b7b9dc72badc765d387d19865fd00f8d7` |
| `Linux driver` | `7e8a17a3b6851989e37d44fe7e7cce451a0d222490effa85c6b9471af4bcc8e9` |
| `bin/archive_members.exs` | `372a1c99dad941e5f52ee0d73c9e6266ef363f3b032caab969ff6a5deed759a2` |
| `bin/check_archive.exs` | `32350efc38a7d9c5e4eb7e68932460ef95681d1f2a7fd4fa3664fa3fc1c9fac2` |
| `circuits_uart 1.7.0` | `a3a4b82bfe4df9b6c7d1626ece9b630a3d8ab3efde589bd1039e364c958e8b2a` |
| `elixir_make 0.10.1` | `ce1eaa234bc87f0279718e793fd6f8ad35b4e8ee8d412329e3879eee8d40adba` |
| `mix.lock` | `33df14c3adba4cfea533e6a85cf4ce1040d4fe707cd9ada218bfe2ce7213a93d` |
| `test/support/archive_helper.exs` | `c42372f2cb98f30950441d3ab05cb5ddbf31b09894f3e9b1e4752ca9fa72388a` |
| `test/support/continuity_files.ex` | `067269721107f84feea316f86b88f087da702183b9ecf07c50b06e8ea3f932e6` |
| `test/support/disk_continuity_store.ex` | `c4ae17e53623e860ae9d7fe38b2fd3295f0b473cbe3931bc8430c84ee94ccd34` |
| `test/support/pty_uart.ex` | `219ff1ccd4077bf885a0158ea6ac3c98be18777d0f7bcab955efaa39d395cfb8` |
| `test/support/reporting.exs` | `cab4577b6466548a1f8ac4abb0776f675985f09c874fb3af7f3e8a1249fba428` |
| `test/support/znp_pty.py` | `6766950f13d8d3fc9b558800eb597261c8c6551de270bf02ce036e8d7e3f8630` |
| `test/wotex/zigbee/disk_continuity_test.exs` | `4d30153ea6fd822b31fc9cd5929d03384d240f6941c96d7aa38a438be8d9556d` |
| `test/wotex/zigbee/serial_pty_test.exs` | `fb02d042480b4929b853ba4608a69a8337045b2da83722ce137d986c63bfee46` |
