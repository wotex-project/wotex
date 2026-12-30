---
id: zigbee-nerves-guest
---

# Run the serial driver without a board

Use this optional development check for one selected Nerves system. It
runs a production build of a verified archive against the independent
pseudoterminal peer and the offline recovery store. It never opens a real
serial device. No package dependency, deployment or CI job requires it.

## Prepare a private build

Start at the repository root with the current Elixir/OTP lane, the
[Nerves prerequisites](https://hexdocs.pm/nerves/installation.html) for
cross-compilation and Docker able to run the selected Linux architecture.
An emulated guest can take longer. The build downloads locked Hex packages
and the selected portable system and toolchain unless they are cached.
The two guests each run with a read-only root, no network, no added devices
and their own temporary files. Docker must have access to the build,
Nerves artifacts and Elixir installation on the same host.

Use a subshell and isolate **both** Mix paths. A tool manager can otherwise
select its shared archive directory even when `MIX_HOME` is private.

```sh
(
  set -eu
  target=rpi5
  platform=linux/arm64
  root=$(mktemp -d)
  root=$(cd "$root" && pwd -P)
  printf 'Private build at %s\n' "$root"
  export MIX_HOME="$root/mix" MIX_ARCHIVES="$root/mix/archives"
  export NERVES_ARTIFACTS_DIR="$root/artifacts" NERVES_DL_DIR="$root/downloads"
  mkdir -p "$MIX_ARCHIVES" "$NERVES_ARTIFACTS_DIR" "$NERVES_DL_DIR"
  mix local.hex 2.8.0 --force
  mix archive.install hex nerves_bootstrap 1.15.0 --force
  docker pull --platform "$platform" \
    python@sha256:df5f432ededef71dda688441d1e57f631b2427541ac6cce5cf65da41745d3f76
  archive="$root/wotex_zigbee.tar"
  mix pkg wotex-zigbee hex.build --output "$archive"
  shasum -a 256 "$archive" | cut -c1-64 > "$root/expected"
  MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_nerves.exs \
    --target "$target" --workspace "$root/guest" \
    --archive "$archive" --sha256 "$(cat "$root/expected")"
)
```

For the existing 32-bit target change both assignments to `target=rpi3`
and `platform=linux/arm/v7`. The optional `rpi4` compatibility build
uses `linux/arm64`. Neither is required to test the Pi 5. For a supplied
archive use its independently retained digest and skip the local build
and digest creation. Choose a new workspace for every attempt. Keep the
parent private (mode 0700) and use a canonical path without commas,
colons or quotes. Never reuse a previous result after changing an input.

## Read the result

Check `guest/guest.json` after successful exit. Require the exact clean
revision for evidence. A changed package is marked `development`. Check
the selected target, driver, runtime, guest image and SHA-256 values.
The UART suite must pass 19 cases and recovery must pass 13. Both compare
installed code origins and driver bytes before and after the cases.
A guest failure or mismatched count does not produce a passing receipt.
Retain the archive, digest and receipt privately before removing the
disposable workspace.

The runtime checks pin the staging files from the Nerves 2.1.2 portable
releases for [Pi 5](https://github.com/nerves-project/nerves_system_rpi5/releases/tag/v2.1.2),
[Pi 3](https://github.com/nerves-project/nerves_system_rpi3/releases/tag/v2.1.2)
and the [older target](https://github.com/nerves-project/nerves_system_rpi4/releases/tag/v2.1.2).
The selected Nerves toolchain compiles Circuits.UART. Docker supplies the
Linux kernel and the independent Python peer. These checks cover no board
boot, USB identity, real coordinator, battery behavior or radio timing.
The receipt always says `physical_acceptance` is `not_assessed`.
