# Wotex BACnet

Read, write and follow values on BACnet/IP devices, such as heating, ventilation and lighting controllers.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_bacnet.svg)](https://hex.pm/packages/wotex_bacnet)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_bacnet)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_bacnet.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-bacnet/LICENSE)

This package is a BACnet client written in Elixir. It reads and writes object Properties,
finds devices on the network and subscribes to changes. You can use it directly or
through a Thing Description. It needs no native program.

## Installation

Wotex BACnet 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_bacnet, "~> 0.1"}
  ]
end
```

## Connect

```elixir
{:ok, session} =
  Wotex.BACnet.connect(
    client: Wotex.BACnet.IPv4,
    local_ip: {192, 0, 2, 10},
    local_port: 47_809,
    destination: {{192, 0, 2, 20}, 47_808},
    discovery: %{destination: {{192, 0, 2, 255}, 47_808}, timeout_ms: 1000, max_devices: 50},
    timeout: 3000
  )
```

`local_ip` is the address of your own network interface, and `destination` is the device.
A session talks to one device; open one for each. `discovery` is only needed to search
for devices.

You cannot use `127.0.0.1` as `local_ip`. For tests on one machine, use
`local_ip: :none`, which listens on every interface.

## Read and write

In BACnet a device has objects, such as "analog output 0", and each object has
Properties, such as its present value:

```elixir
{:ok, reading} = Wotex.BACnet.read_property(session, :analog_output, 0, :present_value)
21.5 = reading.value

{:ok, setpoint} = Wotex.BACnet.Value.encode(22.0, %{"@type" => "bacv:Real"})
:ok = Wotex.BACnet.write_property(session, :analog_output, 0, :present_value, setpoint)
```

Every value has a BACnet type, here a real number. You always give the type when you
write, by its name in the BACnet vocabulary for Thing Descriptions.

`Wotex.BACnet.read_properties/4` reads up to 64 Properties of an object, one after
another. If one fails, you get an error instead of part of the values.

To write with a priority, or to read one element of an array, use `Wotex.BACnet.send/2`:

```elixir
{:ok, :written} =
  Wotex.BACnet.send(session, %{
    type: :write_property,
    object_type: :analog_output,
    instance: 0,
    property: :present_value,
    priority: 8,
    value: setpoint
  })
```

An accepted write does not prove that anything moved. If a write fails with
`effect: :unknown`, for example after a timeout, the device may still have carried it out.
Read the value before you try again; the package never repeats a write.

## Find devices

```elixir
{:ok, devices} = Wotex.BACnet.who_is(session)
```

Each entry has the device's number (`instance`) and address (`source`). Any device on the
network can answer, so check an address before you connect to it. The current session
keeps talking to its own device.

## Follow a value

```elixir
{:ok, subscription} =
  Wotex.BACnet.subscribe(session, %{
    type: :cov,
    device_instance: 123,
    object_type: :analog_output,
    instance: 0,
    lifetime: 300,
    renew: true,
    receiver: self()
  })

reference = subscription.reference

receive do
  {:wotex_bacnet, ^reference, {:ok, values, _metadata}} -> values
  {:wotex_bacnet, ^reference, {:error, error}} -> error
end

:ok = Wotex.BACnet.unsubscribe(session, subscription)
:ok = Wotex.BACnet.disconnect(session)
```

This is BACnet's Change of Value (COV). A subscription lasts `lifetime` seconds, and
`renew: true` extends it. An error is always the last message.

Use `type: :cov_property` with a `property` to follow one Property. Not every device
supports it.

## Use a BACstack client that you already have

`Wotex.BACnet.BACstack` works with a BACstack client that you started yourself, and never
stops it. Turn off its retries, and pass `writes: true` if it may write. It can only read
and write, unless it runs on this package's own transport.

## Use a Thing Description

`Wotex.BACnet.Transport` connects the package to `wotex_runtime`:

| Profile | Supports |
| --- | --- |
| `Wotex.BACnet.profile()` | Reading and writing Properties |
| `Wotex.BACnet.profile(:ip_cov)` | The same plus observing Properties |

Forms must not contain `contentType`, because values are BACnet values, not JSON. The
[integration specification](../../docs/packages/wotex-bacnet/specs/WBA.06-wotex-integration.md)
describes the Forms.

## Not supported

Routing between BACnet networks, BBMD, MS/TP and BACnet/SC. The package has been tested
with an independent BACnet implementation in software, not with physical devices, and is
not certified.

## Development

Run commands from the repository root:

```console
mix pkg wotex-bacnet test test/wotex/bacnet/value_test.exs
mix check.fast --package wotex-bacnet
mix pkg wotex-bacnet check --no-retry
```

The ordinary tests need a C compiler (`cc`) but no device.

| Read | For |
| --- | --- |
| [Implemented profile](../../docs/packages/wotex-bacnet/specs/WBA.03-implemented-profile.md) | What works, in detail |
| [Client](../../docs/packages/wotex-bacnet/specs/WBA.05-standalone-client-and-preservation.md) | Every operation, its limits and errors |
| [Security](../../docs/packages/wotex-bacnet/security.md) | BACnet/IP has no encryption or login |
| [Test lanes](../../docs/packages/wotex-bacnet/test-lanes.md) | Testing with an independent device |
| [Evidence](../../docs/packages/wotex-bacnet/provenance/executable-evidence.md) | What was tested, and where |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-bacnet/LICENSE)
