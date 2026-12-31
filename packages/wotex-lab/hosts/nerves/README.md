# WoTEx Lab on Nerves

Raspberry Pi 5 is the reference board. Select the target explicitly when
building firmware. You can run the host tests and a separate ARM virtual
machine without a board. Each target starts one bounded `Wotex.Lab` instance.
Boot starts no experiment, listener, discovery, model or Action.

| `MIX_TARGET` | Use | System | Toolchain |
| --- | --- | --- | --- |
| `host` (default) | Local development | None | Host |
| `rpi5` | Raspberry Pi 5 | `nerves_system_rpi5` 2.1.2 | AArch64 |
| `rpi3` | Raspberry Pi 3 Model B or B+ | `nerves_system_rpi3` 2.1.2 | ARMv7 hard float |
| `rpi4` | Existing Raspberry Pi 4 installations | `nerves_system_rpi4` 2.1.2 | AArch64 |
| `qemu_aarch64` | Offline guest | `nerves_system_qemu_aarch64` 0.4.2 | AArch64 |

The firmware systems share Nerves 1.15.0, `nerves_system_br` 1.34.4 and
GNU toolchains at 15.3.1. The board and guest images are separate. A
64-bit Linux installation on a Pi 3 uses a different environment from
the `rpi3` firmware.

## Check the host

Run the following commands in `hosts/nerves`. These checks require no
firmware tools or board.

```sh
WOTEX_PATH_DEPS=1 MIX_TARGET=host mix deps.get --check-locked
WOTEX_PATH_DEPS=1 MIX_TARGET=host mix check --no-retry
```

The normal Lab gate runs this check. It includes compilation, dependency
checks, formatting, strict Credo and the host tests.

## Assemble and inspect one target

Install the [Nerves build prerequisites](https://hexdocs.pm/nerves/1.15.0/installation.html),
including fwup, SquashFS, coreutils, xz and pkg-config. Run this block in
`hosts/nerves`. Change `target` to select a different firmware image.
The subshell installs its tools in a new directory. Set both `MIX_HOME`
and `MIX_ARCHIVES` because a version manager can set them independently.
The commands inspect the development bundle without writing it to media.

```sh
(
  set -eu
  target=rpi5
  root=$(mktemp -d)
  root=$(cd "$root" && pwd -P)
  printf 'Private build tools at %s\n' "$root"
  export MIX_HOME="$root/mix" MIX_ARCHIVES="$root/mix/archives"
  export HEX_HOME="$root/hex" MIX_ENV=dev WOTEX_PATH_DEPS=1
  mkdir -p "$MIX_ARCHIVES" "$HEX_HOME"
  export MIX_TARGET=host
  mix local.hex 2.8.0 --force
  mix local.rebar --force
  mix archive.install hex nerves_bootstrap 1.15.0 --force
  if [ "$(uname -s)" = Darwin ]; then
    mix deps.get --check-locked
    mix deps.compile file_system
  fi
  export MIX_TARGET="$target"
  mix deps.get --check-locked
  mix firmware
  image="_build/${target}_dev/nerves/images/wotex_lab_nerves.fw"
  fwup --verify -i "$image"
  fwup --metadata -i "$image"
)
```

On macOS, the development dependencies include a file watcher for
the build machine. Compile it under `MIX_TARGET=host` before loading
the ARM toolchain. Otherwise the watcher tries to build with ARM Linux
flags. It has no role in the firmware.

Keep the printed directory if you intend to reuse the private build
tools. Otherwise remove that directory after the build. The firmware
stays under `_build` and Nerves can reuse its downloaded systems.

Check `meta-product=wotex_lab_nerves` and the selected `meta-platform`.
Keep the firmware digest and the system's `legal-info` directory with
the build record. Archive integrity, a trusted signature and a successful
boot are separate checks. Production builds resolve released dependencies
with `WOTEX_PATH_DEPS` unset. The VM startup template is included in both
the source archive and the smoke's input digest.

## Check the runtime inside a firmware archive

To inspect your local build without writing to media, install `fwup`,
`unzip` and `unsquashfs`. From the repository root, select the same
target and an unused absolute directory. The check creates and removes
that directory.

```sh
target=rpi5
host="$PWD/packages/wotex-lab/hosts/nerves"
mix pkg wotex-lab run --no-start bin/check_nerves_firmware.exs \
  --target "$target" \
  --firmware "$host/_build/${target}_dev/nerves/images/wotex_lab_nerves.fw" \
  --workspace "$PWD/.firmware-inspection"
```

Compare the two returned digests with the build record. The check
reads the system revision inside the root filesystem and validates
the packaged BEAM executable and its dynamic loader. The archive label
alone cannot distinguish every ARM target. A successful inspection
leaves signing trust and hardware untested. Run it only on an archive
you built locally.

## Exercise a Pi build without a board

This optional check starts the application and Erlang runtime from one
board image. It uses a different kernel on QEMU's
[virtual ARM platform](https://www.qemu.org/docs/master/system/arm/virt.html).
It does not emulate the board's peripherals. A successful result leaves
the physical boot assertion unrun.

1. Select the `rpi5` image you built above, or set `target=rpi3` to use
   the Pi 3 build. An existing `rpi4` build also works. Only one image
   is needed. Use trusted code. Set `expected` to the 64 lowercase
   hexadecimal digits of the firmware SHA-256 from the build record,
   without the `sha256:` prefix. A checksum alone cannot establish trust.
2. Install the offline inspection tools and `qemu-system-aarch64` with
   TCG, the `virt` machine and the selected CPU. The Pi 5 build uses
   `cortex-a76`. The Pi 3 build uses `cortex-a53` with 32-bit userspace.
   The older compatibility build uses `cortex-a72`.
3. Use the `Image` file from the
   [0.4.2 virtual system](https://github.com/nerves-project/nerves_system_qemu_aarch64/releases/tag/v0.4.2).
   The [isolated guest](#run-an-isolated-guest) uses the same system.
   If you already have this kernel, you can skip building the guest
   firmware. Run the command from the repository root with an unused
   absolute workspace path.

```sh
target=rpi5
host="$PWD/packages/wotex-lab/hosts/nerves"
artifacts="${NERVES_ARTIFACTS_DIR:-$HOME/.nerves/artifacts}"
mix pkg wotex-lab run --no-start bin/check_nerves_runtime.exs \
  --target "$target" \
  --firmware "$host/_build/${target}_dev/nerves/images/wotex_lab_nerves.fw" \
  --sha256 "${expected:?Set the digest from the trusted build record}" \
  --kernel "$artifacts/nerves_system_qemu_aarch64-portable-0.4.2/images/Image" \
  --workspace "$PWD/.board-runtime"
```

The command checks a private copy, starts the inspected root filesystem
read-only and uses a temporary filesystem for data. There is no network
or SD card. The running executable must match the one inspected. Check
`execution` for `qemu-virt` and compare the target and digests with
your build record. Both runs must report a 22.0 proposal, 20.0 before
restart, 21.0 afterwards and no remaining Things. A proposal performs
no Action. A timeout, mismatch or unconfirmed exit fails the check.
The workspace is removed on exit.

## Run an isolated guest

Repeat the assembly with `target=qemu_aarch64`. Install
`qemu-system-aarch64` and use the loader from the matching Nerves system.
From the repository root, run the following against your own trusted build.
Supply absolute paths and a workspace that does not exist yet.

```sh
host="$PWD/packages/wotex-lab/hosts/nerves"
artifacts="${NERVES_ARTIFACTS_DIR:-$HOME/.nerves/artifacts}"
mix pkg wotex-lab run --no-start bin/check_nerves_guest.exs \
  --firmware "$host/_build/qemu_aarch64_dev/nerves/images/wotex_lab_nerves.fw" \
  --loader "$artifacts/nerves_system_qemu_aarch64-portable-0.4.2/images/little_loader.elf" \
  --workspace "${TMPDIR:-/tmp}/wotex-nerves-guest-$$"
```

The command checks the loader digest, archive and target. It creates a
temporary regular disk file, boots one CPU with 384 MiB of RAM and no
network, and reads two records over the serial console. Allow 120 seconds
for startup and 30 seconds for each smoke. The checker compares the source,
lock and fixture digests with the checkout, checks the assertions, stops
the guest and removes its workspace. It prints a JSON report only after
both runs and cleanup succeed. It never writes to media.

## Record board results separately

An operator on an explicitly selected board runs `WotexLabNerves.Smoke.run()`.
The smoke uses `Nx.BinaryBackend`, proposes 22.0 and reads a simulated
Property from two separate loopback Things, first 20.0 then 21.0. It opens
no socket and invokes no Action. It records the compiled target even if a
runtime setting changes. The boot assertion stays `:not_run` and the
hardware outcome stays `"not-run"` on every target.

Record observed startup, board identity, firmware digest, offline behavior,
reconnect and cleanup separately. Keep the unmodified smoke record with
those observations. Installing firmware and testing devices are manual
qualification steps.
