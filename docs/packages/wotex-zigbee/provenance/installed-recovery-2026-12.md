# Zigbee installed recovery evidence

## Pi 5 and Pi 3 target software checks

On 2026-12-30 the [isolated guest check](../specs/WZG.03-hardware-evidence.md)
ran for the Pi 5 reference target and the optional Pi 3 target. Each ran
the same library archive, built with `mix pkg wotex-zigbee hex.build`
from `packages/wotex-zigbee` in
`18159696f08a184ba9bd4a73f6a7a6795ec30352`, package tree
`b8f10e3da04c87a9d2c4a02c79526f7410184eb9`. Its SHA-256 was
`d829eff6d21007dc607f7d9074429e2f99671553a69236e1bf0dff435c88105e`.

The [guest runbook](https://github.com/wotex-project/wotex/blob/main/packages/wotex-zigbee/bin/nerves/README.md)
uses `bin/check_nerves.exs` with a separate empty workspace for each
target. Both production builds used Nerves 1.15.0, system 2.1.2, GNU
toolchain 15.3.1, Elixir 1.20.2, ERTS 17.0.6 and Circuits.UART 1.7.0.
The Python image was `python@sha256:df5f432ededef71dda688441d1e57f631b2427541ac6cce5cf65da41745d3f76`.
Each isolated Linux process ran with its target runtime and driver,
no network and no attached devices. The Pi 3 case used ARMv7 user-mode
emulation. Both suites on each target checked the same 61 Zigbee and
eight Circuits.UART modules and the installed driver.

| Target | Runtime architecture | Pseudoterminal | Disk continuity |
| --- | --- | ---: | ---: |
| `rpi5` | `aarch64-buildroot-linux-gnu` | 19 passed | 13 passed |
| `rpi3` | `arm-buildroot-linux-gnueabihf` | 19 passed | 13 passed |

| Input or result | SHA-256 |
| --- | --- |
| Build inputs | `3df1a4101ff127a7379a533accd192e93da66670ec557be86d2e4ee206e4befc` |
| Suite inputs | `84a5185f2eb53f004fd566b5af5f9c22368be65789b45244b5b92a451568c0c0` |
| `rpi5` installed files | `a0ded471226eac1ee774519e4bd4dc29929da1c2ff3edc165a94c6eda2e2ef42` |
| `rpi5` serial driver | `059617c94e92ab6ef0b5c67ddfb239f14ec40301f85e2f34b93f6b8ad0c1ff2e` |
| `rpi3` installed files | `ee0a1b3035a3afc85f7820c734fa2ebe955c49e8abc7ed77040df57fa11b6904` |
| `rpi3` serial driver | `a044676ed8cf82f7cc03b2ae0ef65660da8e934aab14a1ab3682bddfe20f17eb` |

These results cover framing, request and report handling on a
pseudoterminal and persistence across restarts. The guests did not
test board startup, a physical coordinator, USB identity, power loss
or over-the-air behavior. No particular board is required to use
the library. The earlier Pi 4 observation below is historical.

## Manufacturer-specific responses

On 2026-12-21, `packages/wotex-zigbee` at
`f2de589ac19c4db28ba28a138da84786bb394b15`, package tree
`97532aeef9d0d8c99948dfcf4cd3f7a0b49a4f53`, passed the package suite and the installed
[request identity](../specs/WZG.01-library-contract.md) and recovery checks.

The independent Python peer verified the complete AF requests on the
pseudoterminal. The requests addressed Basic endpoints 3 and 5 in opposite
ZCL directions with manufacturer code `0x1042`. For each, the consumer
decoded three well-formed responses and rejected all three for this request.
One reflected the sender's direction, one carried `0x1043` and one carried
the preceding ZCL sequence. Only the matching response established a
reported 60-second timeout for the selected record. The test checked the
APS confirmation separately. No event was lost. The correlation string
stayed local to the consumer.

| Host | Elixir / OTP | Hex | Package | Installed recovery | Installed UART |
| --- | --- | --- | ---: | ---: | ---: |
| macOS arm64, Darwin 27.2.0 | 1.18.4 / 27.3.4.18 | 2.5.1 | 416 | 39 | 51 |
| macOS arm64, Darwin 27.2.0 | 1.20.2 / 29.0.4 | 2.5.1 | 416 | 39 | 51 |
| Linux arm64, 6.8.0-147-generic | 1.20.2 / 29.0.4 | 2.8.0 | 416 | 39 | 51 |

Each package result includes one doctest. On each host, the commands
[below](#reproduction) ran 13 recovery cases and 17 UART cases from
each of the three archives. All nine pairs passed both suites. The
63 files, 59 Zigbee modules and eight UART modules were accounted for
on every installation. All three archive and driver digests matched
the prior run. Only these input digests changed.

| Input | SHA-256 |
| --- | --- |
| `bin/check_archive.exs` | `08f7f2b975dab68e1aab28b0e48534fd97130ce136c8c9c20160a731731d33ab` |
| `test/support/znp_pty.py` | `a483f19b2890ca67340c36a65165d1c8d88863736847d9c203c193be4dc5bf86` |
| `test/wotex/zigbee/serial_pty_test.exs` | `629da95cc4e15865c09a38f1ab0a8b7e792539b4e336cbe9c140843aeae1893b` |

### Raspberry Pi 4 software check

A separate disposable Mix consumer unpacked each verified archive,
selected the extracted library as a production path dependency and
pinned Nerves 1.15.0, `nerves_system_rpi4` 2.1.2 and the aarch64
15.3.1 toolchain. With `MIX_TARGET=rpi4`, `MIX_ENV=prod` and the
verified dependencies cached, `mix deps.get --check-locked` and
`mix compile --warnings-as-errors` passed offline on macOS arm64.
All three builds produced the same ARM64 driver from Circuits.UART 1.7.0
and elixir_make 0.10.1.

The Linux arm64 guest ran all three sets of cross-compiled modules and
drivers. It used the system's Erlang/OTP 29.0.6 runtime, dynamic loader
and libraries, with Elixir 1.20.2 and Python 3.12.3. Each suite ran
in a fresh container without a network or mounted hardware, as UID 65532
with a read-only root and a temporary working directory. The harness
changed only the compilation source roots in `test/support/archive_helper.exs`
to match this consumer. It verified the installed modules and driver
before and after each suite. The tests and peer were unchanged.
Each build passed all 17 UART and 13 recovery cases.

| Cross-build input or output | SHA-256 |
| --- | --- |
| `nerves_system_rpi4-portable-2.1.2-94A75F6.tar.gz` | `45583454a59cdbdc9f1c6fdef3c8a9ee86d627d407095e19f4f40bc6c4ffcd68` |
| `nerves_toolchain_aarch64_nerves_linux_gnu-darwin_arm-15.3.1-C0D130A.tar.xz` | `8565bc6c0965b5cb54a843b827e5031136ac71b15673e57751a1fdddfbd45991` |
| `libc.so.6` | `fff8bb8be45d0e6285704c204f4d377c949beffe598a6e4ded6c2fa1c5dbf73c` |
| `ld-linux-aarch64.so.1` | `ed961cc2cb7bb6985e2ea7e2e4dc10ba811e8f4a2491708f595930a1582f1a17` |
| `beam.smp` | `a6e98774fc46c39da88be29ecbd7b2106b5293551ef15f4ebbabc178306165f5` |
| `circuits_uart` | `60bb3c2be7bb45d2d800a3efe1731fcd8ecbacac4506be59fd5d78778adb2fb9` |

These runs used the guest kernel and synthetic peers. Firmware boot,
USB identity, resident policy, physical counters and radio behavior
still require the named hardware. The test makes no claim about the
meaning of a manufacturer's attributes.

## Earlier offline recovery check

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
