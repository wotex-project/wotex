# Zigbee UART and archive evidence

On 2026-12-19, `packages/wotex-zigbee` at
`c64c27c96f3e2eb3f146024efabb64d0dccadc68` ran the
[private serial cases](../specs/WZG.03-hardware-evidence.md#required-lanes).
Its package tree was `763307679f0fb816fd04407178e846b164b665ae`.
The Python peer supplied synthetic discovery for a private pseudoterminal.
The Circuits.UART 1.7.0 driver actually opened, read, wrote and closed the
slave. No serial device inventory, network join, radio, firmware artifact
or production credentials participated.

## Results

Every row includes the whole package suite, ten additional runs of the
ten serial tests, then three separate archive installations. The last
column counts tests executed from the extracted packages. All runs
passed without skips or exclusions.

| Host and architecture | Elixir | OTP | Python | Package | Repeated serial | Installed |
| --- | --- | --- | --- | ---: | ---: | ---: |
| macOS 27.2.1 arm64 | 1.18.4 | 27.3.4.18 | 3.15.3 | 359 | 100 | 30 |
| macOS 27.2.1 arm64 | 1.20.2 | 29.0.4 | 3.15.3 | 359 | 100 | 30 |
| Debian 13.8 arm64, Linux 7.2.12 | 1.20.5 | 28.5.0.10 | 3.13.5 | 359 | 100 | 30 |

The Linux guest ran offline. Each package suite included 358 tests and
one doctest. The installed runs used one fresh build, the pinned macOS
archive and the pinned Linux archive. All nine installations used
Hex 2.5.1. The check compared 49 Zigbee and eight UART modules with
the isolated build and their source roots. Before and after each suite
it checked the module bytes and driver digest and found both applications
passive. The macOS linker reported an absent optional search directory
while building the driver. All three builds on each toolchain produced
the same driver digest.

## Scope of the observations

| Operation | Independent stimulus | Observed software result |
| --- | --- | --- |
| Open and negotiate | Exact version, then one changed byte | A handle only on the exact reply. Version drift released the slave. |
| Write and receive | Literal active endpoint request, damaged checksum and callbacks before admission | One outstanding request, bounded loss and retained callbacks. |
| Interview | Four descriptors including a different profile and an output-only Basic client | Exactly two Basic reads, each with its own sequence and APS confirmation. |
| Resolve | A report and a response from an earlier sequence during a read | Both remained queued. Route resolution preserved the report and its security flag. |
| Refuse adoption | Wrong IEEE identity, endpoint 242 alone or a selected read with one unsupported attribute | Partial results, no new route and no extra request. |
| Close and replace | Silence, mismatched response, master hangup, owner death or adapter death | The owner and UART retired. A replacement negotiated again. |

The peer spoke the selected TI Monitor/Test layout with a synthetic
`SYS_VERSION` of `{2, 0, 3, 2, 0}`. Its [discovery cases](../specs/WZG.02-network-zcl.md#discovery-and-interview)
cover host behavior only. USB identity, installed coordinator firmware,
mains and sleepy devices, network recovery and certification remain open.

## Inputs

Both pinned archives were built at
`b9106d4488dbe6891b37cbcd8dde95da52f183be`. The later revision changed only
verification scripts and tests in the package. Fresh builds reproduced
the corresponding host digests. Both archives contained 55 regular
files with the same modes, sizes and bytes as the Git package inputs.
Entry order differed. Decoded metadata agreed after sorting the file lists.

| Input | SHA-256 |
| --- | --- |
| macOS archive | `f9710c39b20ad06fe3360e45cb5909d4c71359c98b1958ba52d71c9f137ed7cf` |
| Linux archive | `6874be8b9016f67c4b93b140fc3ebad54fa8ab60d607692296521f80a3755f8e` |
| `mix.lock` | `33df14c3adba4cfea533e6a85cf4ce1040d4fe707cd9ada218bfe2ce7213a93d` |
| `test/support/archive_helper.exs` | `c42372f2cb98f30950441d3ab05cb5ddbf31b09894f3e9b1e4752ca9fa72388a` |
| `test/support/pty_uart.ex` | `219ff1ccd4077bf885a0158ea6ac3c98be18777d0f7bcab955efaa39d395cfb8` |
| `test/support/znp_pty.py` | `33d5dfb583e300b617dfcb2d4833b83f5f1eb5dfb9c2c9c14ce883cea7e76d1c` |
| `test/wotex/zigbee/serial_pty_test.exs` | `20e5aff960d092a15d8a728dba0175e42cd3d61c5d17b2fe6ef827a0355be310` |
| `elixir_make 0.10.1` | `ce1eaa234bc87f0279718e793fd6f8ad35b4e8ee8d412329e3879eee8d40adba` |
| `circuits_uart 1.7.0` | `a3a4b82bfe4df9b6c7d1626ece9b630a3d8ab3efde589bd1039e364c958e8b2a` |
| `bin/check_archive.exs` | `33b4c8d97b36ec72dfaa55998b9b7e7ebd09060f3d291b82ae991aa70ad5838e` |
| `bin/archive_members.exs` | `372a1c99dad941e5f52ee0d73c9e6266ef363f3b032caab969ff6a5deed759a2` |
| Driver on macOS, OTP 27 | `75be7690c1dded92f4ec14dae7c0ae3b7b9dc72badc765d387d19865fd00f8d7` |
| Driver on macOS, OTP 29 | `fe70bf3a0c913037f589259e8477d51f5b3e9887609671b5629a7ed7790079f9` |
| Driver on Linux, OTP 28 | `03c1c66c7e697e165b4f6c61980a0d1f948506a91cb622cdbeea6e76887eb2f2` |

## Reproduction

Use an isolated build for each toolchain. Follow the
[archive consumer prerequisites](../plans/wotex-zigbee-completion.md#archive-consumer).
Run the following from the repository root in Bash with the absolute
paths of the two retained archives.

```bash
set -e
export HEX_OFFLINE=1 MIX_ENV=test
mix pkg wotex-zigbee test --warnings-as-errors --seed 0
for seed in {1..10}
do
  mix pkg wotex-zigbee test test/wotex/zigbee/serial_pty_test.exs \
    --seed "$seed" --warnings-as-errors
done
mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer
mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer \
  --archive "$MAC_ARCHIVE" --sha256 f9710c39b20ad06fe3360e45cb5909d4c71359c98b1958ba52d71c9f137ed7cf
mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer \
  --archive "$LINUX_ARCHIVE" --sha256 6874be8b9016f67c4b93b140fc3ebad54fa8ab60d607692296521f80a3755f8e
```

The Linux run used the same package Mix commands directly inside a clean
export with path dependencies unset. Rebuild and recheck when any package
input, dependency, peer, toolchain or driver changes.
