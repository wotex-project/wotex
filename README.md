# WoTEx

Connect Elixir applications to IoT devices, with one way of working for every protocol.

[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/badge/license-Apache--2.0-blue.svg)](LICENSE)
![Status: Experimental](https://img.shields.io/badge/status-experimental-orange.svg)

> [!WARNING]
> **WoTEx is experimental.** It is not on Hex yet, and its functions may still change. No
> package is certified.

WoTEx follows the W3C Web of Things. In that standard, a *Thing Description* says what a
device can do and how to reach it: values that you can read (Properties), things that it
can do (Actions) and things that it reports (Events).

Your application says "read the temperature". WoTEx finds out whether that means an HTTP
request, a Modbus register or a Bluetooth characteristic.

## How it works

1. `wotex` reads the Thing Description and checks it.
2. `wotex_runtime` chooses how to reach the device.
3. A protocol package sends the request and reads the answer.

## Packages

Install only what you need. Each package has its own version, tests and README with
examples.

| Task | Packages |
| --- | --- |
| Read and write Thing Descriptions | [`wotex`](packages/wotex/README.md) |
| Use a Thing, or offer one | [`wotex-runtime`](packages/wotex-runtime/README.md) |
| Keep a list of Things | [`wotex-directory`](packages/wotex-directory/README.md) |
| Talk to devices and servers | [HTTP](packages/wotex-binding-http/README.md), [MQTT](packages/wotex-binding-mqtt/README.md), [CoAP](packages/wotex-coap/README.md), [OPC UA](packages/wotex-opcua/README.md), [Modbus](packages/wotex-modbus/README.md), [BACnet](packages/wotex-bacnet/README.md) |
| Talk to wireless devices | [Bluetooth Low Energy](packages/wotex-ble/README.md), [Matter](packages/wotex-matter/README.md), [Zigbee](packages/wotex-zigbee/README.md) |
| Inspect Thread networks | [`wotex-thread`](packages/wotex-thread/README.md) |
| Build your own protocol on UDP | [`wotex-udp`](packages/wotex-udp/README.md) |
| Receive media and data streams | [`wotex-streams`](packages/wotex-streams/README.md) |
| Decode readings from device profiles | [`wotex-profiles`](packages/wotex-profiles/README.md) |
| Run schedules and automations | [`wotex-routines`](packages/wotex-routines/README.md) |
| Exchange messages between edge and cloud | [`wotex-continuum`](packages/wotex-continuum/README.md) |
| Prepare readings for Nx models | [`wotex-nx`](packages/wotex-nx/README.md) |
| Test a library against the W3C standard | [`wotex-conformance`](packages/wotex-conformance/README.md) |
| Try everything in a browser or on a board | [`wotex-lab`](packages/wotex-lab/README.md) |

Some protocols use an existing native program, such as open62541, BlueZ or
connectedhomeip. It runs outside the Erlang VM, so a crash there does not stop your
application.

The [package graph](docs/architecture/package-graph.md) shows which package needs which.

## Install

Before the packages are published, an application can depend on a package at a
specific repository commit:

```elixir
@wotex_ref "<commit>"

def deps do
  [
    {:wotex,
     git: "https://github.com/wotex-project/wotex.git",
     ref: @wotex_ref,
     sparse: "packages/wotex",
     override: true}
  ]
end
```

Use the same commit for every WoTEx package. Most packages need other WoTEx packages; the
[consumer guide](docs/guides/consumer.md) shows how to add those, and how to work with a
local copy.

## What stays in your application

Adding a package starts nothing, reads no configuration and opens no connection. Your
application decides:

- when processes start and stop;
- who may read, write or invoke something;
- where passwords and data are stored; and
- whether to try again after a failure.

Every failure is a value with a stable code. A successful request means that the device
answered, not that a valve really moved.

## What is finished?

Every package has specifications, and a list that says what is implemented and tested.
The [combined list](docs/catalogue.yaml) shows all of them, and the
[documentation](docs/README.md) links to the details. Some parts still need a test with
real hardware; the list says so.

## Contribute

```console
git clone https://github.com/wotex-project/wotex.git
cd wotex
mix setup
mix pkg wotex test
```

The repository has twenty-one separate Mix projects in `packages/`; it is not an umbrella
project. Read [CONTRIBUTING.md](CONTRIBUTING.md) before you change something.

[Governance](GOVERNANCE.md) · [Security](SECURITY.md) ·
[Code of Conduct](CODE_OF_CONDUCT.md) · [License](LICENSE)
