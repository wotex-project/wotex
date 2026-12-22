# Wotex BLE

Read, write and follow values on Bluetooth Low Energy devices, from Linux or macOS.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_ble.svg)](https://hex.pm/packages/wotex_ble)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_ble)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_ble.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-ble/LICENSE)

Your application chooses the device. The package connects to it, lists what it offers,
and converts its raw bytes into numbers, text or booleans. Use it directly, or let
Wotex Runtime use it for Things described with Bluetooth Forms.

It does not scan for devices.

## Installation

Wotex BLE 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_ble, "~> 0.1"}
  ]
end
```

## Choose a client

| Client | Runs on | Can do |
| --- | --- | --- |
| `Wotex.BLE.BlueZ` with `lifecycle: :persistent` | Linux | Everything below, including pairing |
| `Wotex.BLE.BlueZ` | Linux | One read or write at a time, through `busctl` |
| `Wotex.BLE.CoreBluetooth` | macOS | Everything below, except pairing |

The first and last use a small native program that you build once:

```console
mix wotex.ble.native.build --workspace /absolute/empty/directory
mix wotex.ble.corebluetooth.build --workspace /absolute/empty/directory
```

Each build writes a manifest with the SHA-256 of every program. You pass those hashes to
`connect/1`, which refuses to start a program that has changed.
[Builds and test lanes](../../docs/packages/wotex-ble/test-lanes.md) lists the tools you
need.

## Read a battery level on Linux

```elixir
alias Wotex.BLE

{:ok, peer} =
  BLE.Peer.new(%{
    adapter: "/org/bluez/hci0",
    address: "AA:BB:CC:DD:EE:FF",
    address_type: :random
  })

{:ok, session} =
  BLE.connect(
    client: BLE.BlueZ,
    lifecycle: :persistent,
    connection: :owned,
    peer: peer,
    bus_address: "unix:path=/run/dbus/system_bus_socket",
    executable: host.path,
    executable_sha256: host.sha256,
    guardian: guardian.path,
    guardian_sha256: guardian.sha256,
    timeout: 5_000
  )

{:ok, page} = BLE.discover(session)
{:ok, battery_level} = BLE.UUID.normalize(0x2A19)
battery = Enum.find(page.characteristics, &(&1.characteristic_uuid == battery_level))
{:ok, address} = BLE.Characteristic.address(battery)

{:ok, percent} = BLE.read(session, address, value_type: :uint8)
```

`host` and `guardian` are the two programs from the build. The guardian stops the host if
your application dies.

- `connection: :owned` lets the package connect and disconnect the device. Use
  `:borrowed` when something else manages the connection.
- Bluetooth does not say what the bytes mean, so choose `value_type` yourself. Numbers
  are read low byte first unless you set `byte_order: :big`.
- `discover/2` returns pages. If `page.cursor` is not `nil`, ask for the next one.
- An address is only valid for the session that found it.

## Write a value

```elixir
{:ok, :written} = BLE.write(session, address, 1, value_type: :uint8)
```

`{:ok, :written}` means that the device confirmed the write. It does not prove that
anything physical happened.

Some devices only accept writes without confirmation. Pass
`write_mode: :without_response` for those. You then learn only that the operating system
queued the write.

If the connection fails during a write, the error has `effect: :unknown`: the device may
have received it. Read the value before trying again.

## Follow a value

```elixir
{:ok, subscription} = BLE.subscribe(session, %{address: address, value_type: :uint8})
reference = subscription.reference

receive do
  {:wotex_ble, ^reference, {:ok, value, _metadata}} -> value
  {:wotex_ble, ^reference, {:error, error}} -> error
after
  5_000 -> :no_change
end

:ok = BLE.unsubscribe(session, subscription)
:ok = BLE.disconnect(session)
```

You get changes, not the current value, so read it first if you need it. An error means
that the subscription has ended. The package does not reconnect by itself.

## Pair a device

On Linux, call `BLE.pair/2` with a module that implements `Wotex.BLE.Agent`. It receives
each question, such as a passkey to confirm, and answers it. There is no automatic
"yes". On macOS, the system asks the user.

## macOS

Use `client: BLE.CoreBluetooth` with these differences:

- `peer` is a `Wotex.BLE.CoreBluetooth.Peer`. It holds the identifier that macOS gives
  the device on this computer; do not put it in a Thing Description.
- Set `pairing: :system`, and a new `generation` number for each connection.
- `permission: :request` lets macOS ask for Bluetooth permission. By default, connecting
  fails if permission is missing.
- The session ends when the computer sleeps. Connect again after it wakes.

## Use it with Wotex Runtime

Give Runtime `Wotex.BLE.Transport` and one of these profiles:

| Profile | For |
| --- | --- |
| `Wotex.BLE.profile()` | Reads and writes |
| `Wotex.BLE.profile(:gatt)` | Also observing and Events; needs a persistent client |

`Wotex.BLE.Mapping` lists the Form fields. Leave out `contentType`, because Bluetooth
values are not documents.

## What has been tested

The Linux client was tested with BlueZ 5.85 and two virtual Bluetooth controllers. The
macOS client was tested with simulated devices. Neither has been certified or tested
over real radio; see the
[test evidence](../../docs/packages/wotex-ble/provenance/executable-evidence.md).

## Development

Run commands from the repository root. The tests need C and C++ compilers, and never
touch a real Bluetooth adapter unless you ask.

```console
mix pkg wotex-ble test test/wotex/ble/mapping_test.exs
mix check.fast --package wotex-ble
mix pkg wotex-ble check --no-retry
mix native.lint --package wotex-ble
mix native.test --package wotex-ble
```

| Read | For |
| --- | --- |
| [Implemented profile](../../docs/packages/wotex-ble/specs/WBL.03-implemented-profile.md) | Exact behavior and limits |
| [Native programs](../../docs/packages/wotex-ble/specs/WBL.07-native-backend.md) | How the Linux host works |
| [macOS and write modes](../../docs/packages/wotex-ble/specs/WBL.08-write-modes-and-native-hosts.md) | How the macOS host works |
| [Runtime integration](../../docs/packages/wotex-ble/specs/WBL.06-wotex-integration.md) | Forms, profiles and errors |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-ble/LICENSE).
