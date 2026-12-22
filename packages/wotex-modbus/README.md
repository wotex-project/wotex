# Wotex Modbus

Read and control industrial equipment over Modbus TCP.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_modbus.svg)](https://hex.pm/packages/wotex_modbus)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_modbus)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_modbus.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-modbus/LICENSE)

Use the client directly, or let Wotex Runtime use it for Things described with Modbus
Forms. It supports the eight common functions: reading and writing coils and
registers, one or many at a time.

Modbus has no passwords or encryption. Anyone who can reach the port can control the
equipment, so keep it on a protected network.

## Installation

Wotex Modbus 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_modbus, "~> 0.1"}
  ]
end
```

## Read and write

```elixir
{:ok, session} = Wotex.Modbus.connect(host: "127.0.0.1", port: 1502, unit_id: 1)

{:ok, [status, speed]} = Wotex.Modbus.read_holding_registers(session, 0, 2)
{:ok, temperature} = Wotex.Modbus.read_float(session, 10)
:ok = Wotex.Modbus.write_holding_register(session, 1, 1_200)

:ok = Wotex.Modbus.disconnect(session)
```

- `host` must be an IP address.
- These functions count from **0**. Many manuals count from 1, and add a digit for the
  register type: "40001" is holding register 0.
- `read_float/2` expects the high word first. If the number looks wrong, the device
  probably uses another order; read the registers and use `Wotex.Modbus.Value.decode/3`.
- A connection handles one request at a time and lets up to 64 wait. Waiting counts
  towards the timeout.
- The connection closes when the process that opened it stops.

| Data | Read | Write |
| --- | --- | --- |
| Coil (on or off) | `read_coils/3` | `write_coil/3`, `write_coils/3` |
| Discrete input (on or off) | `read_discrete_inputs/3` | |
| Holding register (16 bits) | `read_holding_registers/3` | `write_holding_register/3`, `write_holding_registers/3` |
| Input register (16 bits) | `read_input_registers/3` | |

## When a write fails

Look at `effect` in the `Wotex.Modbus.Error`:

| `effect` | Meaning |
| --- | --- |
| `:none` | The write was never sent |
| `:unknown` | The write was sent, but no good reply came back. It may have worked |

The package never repeats a write. After `:unknown`, read the value back before
deciding. Even a successful reply only says that the device accepted the command.

## Describe a device with Forms

```json
{
  "href": "modbus+tcp://192.0.2.10:502/1/11?quantity=2",
  "op": ["readproperty"],
  "modv:entity": "HoldingRegister",
  "modv:type": "xsd:float"
}
```

The path is the unit, then the address. Here, addresses count from **1**, so this Form
reads the same registers as `read_float(session, 10)`. Add
`"modv:zeroBasedAddressing": true` to count from 0 instead.

| Field | Use |
| --- | --- |
| `modv:entity` | `Coil`, `DiscreteInput`, `HoldingRegister` or `InputRegister` |
| `modv:function` | The exact function; required for an Action |
| `modv:type` | A number type such as `xsd:short` or `xsd:float`. Without it you get the raw list |
| `modv:mostSignificantByte`, `modv:mostSignificantWord` | Set to `false` if the low part comes first |

`modv:timeout` and `modv:pollingTime` have no effect: set the timeout on the transport,
and schedule polling in your application. Leave out `contentType`, because Modbus
values are not documents. Give Runtime `Wotex.Modbus.Transport` with
`Wotex.Modbus.profile()`.

These fields come from a W3C draft that can still change.

## Packed decimal registers

Some meters store the digits of a number in registers. `Wotex.Modbus.RegisterCodec`
decodes these without rounding.

If you must run the decoder in a separate program,
`Wotex.Modbus.RegisterCodec.Host` manages it. You supply the driver that starts and
isolates that program; read the
[process codec specification](../../docs/packages/wotex-modbus/specs/WMB.10-process-codec-owner.md)
first.

## Not supported

Serial (RTU) connections, Modbus Security, and automatic polling.

## Development

Run commands from the repository root. The tests need a C compiler.

```console
mix pkg wotex-modbus test test/wotex/modbus/codec_test.exs
mix check.fast --package wotex-modbus
mix pkg wotex-modbus check --no-retry
mix native.lint --package wotex-modbus
mix native.test --package wotex-modbus
```

To test against libmodbus, build its test server and run the checks. This needs Docker,
`curl` and network access:

```console
mix pkg wotex-modbus wotex.software.build --workspace /absolute/empty/directory
mix pkg wotex-modbus wotex.software.run --workspace /absolute/empty/directory
```

The program that cleans up that container has its own memory checks. From
`packages/wotex-modbus`:

```console
docker build --tag wotex-modbus-guardian test/interop/native
docker run --rm wotex-modbus-guardian
```

| Read | For |
| --- | --- |
| [Protocol](../../docs/packages/wotex-modbus/specs/WMB.02-protocol.md) | Exact protocol behavior |
| [Forms](../../docs/packages/wotex-modbus/specs/WMB.03-form-profile.md) | Every supported field |
| [Runtime integration](../../docs/packages/wotex-modbus/specs/WMB.06-wotex-integration.md) | Profiles, values and errors |
| [Test programs](../../docs/packages/wotex-modbus/specs/WMB.07-native-build-and-software-evidence.md) | How the libmodbus checks work |
| [Independent decoders](../../docs/packages/wotex-modbus/specs/WMB.11-independent-register-codecs.md) | The C++ and Rust reference programs |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-modbus/LICENSE).
