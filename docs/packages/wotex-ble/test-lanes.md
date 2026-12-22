# Builds and test lanes

How to build the native programs and run the tests that need more than Elixir and a
C++ compiler. Run every command from the repository root unless it says otherwise.

The package gate runs none of these. Each takes a disposable absolute workspace
directory; a completed matching workspace is verified read-only, and an
unrelated, locked or failed one is refused.

## Linux native build

Native build (Linux only, no cross compilation). It needs `cmake`, `ninja`,
`pkg-config`, `cc`, `c++`, `readelf` and `xz` on `PATH`, the Expat development
files for libdbus, and network access to download the pinned libdbus 1.16.6
archive. It writes the host, runtime guardian, private-bus `dbus-daemon`,
shared libdbus and `native-manifest.json`. `test/native/Dockerfile` defines the
Debian 12 image used for the recorded runs (`BEAM_LANE=lower` or `upper`).

```console
mix wotex.native.build --package wotex-ble --workspace /absolute/disposable/dir
mix pkg wotex-ble wotex.ble.native.build --workspace /absolute/disposable/dir
```

## macOS native build

The CoreBluetooth native process builds offline on macOS with an installed
Apple SDK and toolchain. It targets macOS 14, embeds a generic Bluetooth usage
description and writes its host, runtime guardian and identity manifest. The
closed-input probe makes no permission request or peripheral connection. This
build supplies the files that `Wotex.BLE.CoreBluetooth` needs.

```console
mix pkg wotex-ble wotex.ble.corebluetooth.build --workspace /absolute/disposable/dir
```

## Memory checks and built programs

Native component lanes rerun the tests that compile component executables
(`test/wotex/ble/native_{frame,credit,bytes,output,pages,reports,custody,guardian_startup,command}_test.exs`
and the private-bus test) with `WOTEX_BLE_NATIVE_LANE=sanitizers` (ASan/UBSan)
or `leak_audit` (LeakSanitizer, Linux only). The built-host and private-bus
tests (tag `interop`) need a completed native workspace:

```console
WOTEX_BLE_NATIVE_LANE=sanitizers mix pkg wotex-ble test test/wotex/ble/native_frame_test.exs
WOTEX_BLE_NATIVE_WORKSPACE=/absolute/disposable/dir \
  mix pkg wotex-ble test --only interop test/interop/native_host_test.exs
WOTEX_BLE_DBUS_SOURCE=/absolute/disposable/dir/sources/libdbus/dbus-1.16.6 \
WOTEX_BLE_DBUS_BUILD=/absolute/disposable/dir/build/libdbus \
  mix pkg wotex-ble test --only interop test/interop/native_bus_test.exs
```

## BlueZ with virtual controllers

BlueZ virtual-controller software lane. It needs Docker able to build and run
`linux/arm64` images, `cc` for the command guardian, and network access for the
pinned BlueZ, Hex and Rebar3 source archives. The build hashes the fixture
assets in `test/interop/virtual/` and the sources of `packages/wotex`,
`packages/wotex-runtime` and this package, builds the `Dockerfile.system`,
`Dockerfile.bluez` and `Dockerfile.public` images and a 6 GiB guest disk. The
run boots one QEMU guest per BEAM lane with two virtual LE controllers and runs
the public BLE, Runtime and stress tests against the Mix-built host.

```console
mix pkg wotex-ble wotex.software.build --workspace /absolute/disposable/dir
mix pkg wotex-ble wotex.software.run --workspace /absolute/disposable/dir
```

## A real device

The hardware test (`test/interop/bluez_device_test.exs`, tag `hardware`) reads a
selected Battery Level characteristic and needs `WOTEX_BLE_BUSCTL` and
`WOTEX_BLE_CHARACTERISTIC_PATH`. Inside `packages/wotex-ble`, the task aliases
`wotex.native.build`, `wotex.software.build` and `wotex.software.run` name the
same qualified tasks.
