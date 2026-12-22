# Wotex Matter

Read and control Matter devices from Elixir, or offer your own Things to Matter controllers.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_matter.svg)](https://hex.pm/packages/wotex_matter)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_matter)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_matter.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/LICENSE)

With this package an Elixir application can be a Matter controller: it adds devices to its
own fabric, reads and writes their attributes, sends commands and follows changes. It can
also be a bridge, which makes your lights and temperature sensors visible to other
controllers.

Matter itself is handled by the official SDK in a separate program that you build from the
included C++ source. The package has been tested with the SDK's example devices, not with
physical ones, and is not certified.

## Installation

Wotex Matter 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_matter, "~> 0.1"}
  ]
end
```

To talk to devices you also need the controller program, `wotex-matter-host`. Building it
needs Docker; see
[builds and test lanes](../../docs/packages/wotex-matter/test-lanes.md).

## Start a controller

```elixir
{:ok, session} =
  Wotex.Matter.connect(
    client: Wotex.Matter.Native,
    executable: host.path,
    executable_sha256: host.sha256,
    lifecycle: :persistent,
    storage_path: "/var/lib/example-matter/controller-1",
    storage_mode: :create_new,
    authority: :generate_root,
    vendor_id: 0xFFF1,
    fabric_id: 1,
    controller_node_id: 2,
    paa_trust_store: "/etc/example-matter/paa"
  )
```

`host` holds the program's path and its SHA-256, which is checked before it starts.
`paa_trust_store` is a directory with the root certificates of the device makers you
trust.

This creates a new fabric. The next time, open the same one with
`storage_mode: :open_existing` and `authority: :stored`. Keep the storage directory safe:
it holds the fabric's keys, and without it you have to add every device again.

| `lifecycle` | Use it for |
| --- | --- |
| `:persistent` | Everything. The controller runs until you disconnect |
| `:oneshot` | Occasional reads, writes and commands on an existing fabric. It starts a controller for each |

If you run several controllers, give each its own `listen_port`, outside the system's
ephemeral range. Without it, the SDK picks a port.

## Add a device

The device must be on your network and ready for pairing. The code and discriminator are
on its label:

```elixir
{:ok, %{case: :established}} =
  Wotex.Matter.commission_on_network(session, %{
    node_id: 3,
    setup_pin: 20_202_021,
    discriminator: 3840,
    timeout: 60_000
  })
```

If this fails with `effect: :unknown`, the device may already have joined. The package
does not reset it or try again.

## Read and write

An address names the device (`node_id`), a part of it (`endpoint`), a group of functions
(`cluster`) and one attribute (`member`). This is a thermostat:

```elixir
temperature = %{fabric_id: 1, node_id: 3, endpoint: 1, cluster: 0x0201, member: 0x0000}
setpoint = %{temperature | member: 0x0012}

{:ok, report} = Wotex.Matter.read_attribute(session, temperature)
2150 = report.value.value

{:ok, %{status: 0}} =
  Wotex.Matter.write_attribute(session, setpoint, %{tag: :anonymous, type: :i16, value: 2000})
```

Matter temperatures are in hundredths of a degree, so 2150 is 21.5 °C.

| Function | Does |
| --- | --- |
| `read_paths/3` | Reads several attributes; each has its own result or error |
| `invoke_command/4` | Sends a command |
| `read_events/3` | Reads events that the device has stored |
| `discover_endpoints/3` | Lists the parts of a device |

Status 0 means the device accepted the request, not that anything moved or warmed up. If
a write or command fails with `effect: :unknown`, it may have been carried out. Read the
current state before you try again; the package never repeats it for you.

## Follow changes

```elixir
{:ok, subscription} =
  Wotex.Matter.subscribe(session, %{
    kind: :attribute,
    paths: [temperature],
    receiver: self(),
    min_interval_s: 1,
    max_interval_s: 60,
    max_queue_length: 1000,
    resubscribe: false
  })

reference = subscription.reference

receive do
  {:wotex_matter, ^reference, {:ok, value, _metadata}} -> value
end

:ok = Wotex.Matter.unsubscribe(session, subscription)
```

With `resubscribe: true`, a lost subscription is tried again up to five times within 60
seconds. You are told when it is lost and when it is back, and then receive the current
values. Changes in between are gone.

## Share a device

To let another controller add the same device, open a pairing window:

```elixir
{:ok, material} =
  Wotex.Matter.open_commissioning_window(session, %{
    node_id: 3,
    timeout_s: 300,
    iteration_count: 1_000,
    discriminator: 1234
  })

:ok = Wotex.Matter.disconnect(session)
```

`material` contains a new PIN, a pairing code and a QR code. Treat them as passwords.
`inspect/1` hides them.

## Use a Thing Description

`Wotex.Matter.Transport` connects the package to `wotex_runtime`, so that Properties,
Actions and Events work through a ConsumedThing.

| Profile | Supports |
| --- | --- |
| `Wotex.Matter.profile()` | Reading, writing and Actions, with `lifecycle: :oneshot` |
| `Wotex.Matter.profile(:controller)` | The same plus observing and Events, with `lifecycle: :persistent` |

The [integration specification](../../docs/packages/wotex-matter/specs/WMA.07-wotex-integration.md)
describes the Forms, values and errors.

## Offer your Things to other controllers

A bridge shows your Things to other Matter controllers as On/Off lights and temperature
sensors. Start `Wotex.Matter.Bridge.Connection` with the separate bridge program and a
policy that decides who may do what.

- Give the bridge and each controller their own storage, credentials and ports.
- Keep the endpoint registry, including removed endpoints, when you restart.
- Choose which Things to offer. Leave out the bridge itself, and anything that could lead
  back to it through another bridge.
- In your policy, check the fabric, the caller, the operation and the path. Two different
  fabrics can use the same number, so a number alone proves nothing.
- Report new values with `observe/3` from the process that owns the connection, and check
  the receipt. Never turn a report into a command automatically.
- If the bridge stops during a change, the result is unknown. Start it again and read the
  current state first.

The [bridge profile](../../docs/packages/wotex-matter/plans/exposed-bridge-profile.md)
has the details.

## Development

Run commands from the repository root:

```console
mix pkg wotex-matter test test/wotex/matter/tlv_test.exs
mix check.fast --package wotex-matter
mix pkg wotex-matter check --no-retry
mix native.lint --package wotex-matter
mix native.test --package wotex-matter
```

The ordinary tests need no Docker or SDK.

| Read | For |
| --- | --- |
| [Implemented profile](../../docs/packages/wotex-matter/specs/WMA.03-implemented-profile.md) | What works today |
| [Client contract](../../docs/packages/wotex-matter/specs/WMA.04-sdk-client.md) | Writing your own client |
| [Native backend](../../docs/packages/wotex-matter/specs/WMA.08-native-backend.md) | The controller program and its limits |
| [Security](../../docs/packages/wotex-matter/security.md) | Keys, storage and trust |
| [Builds and test lanes](../../docs/packages/wotex-matter/test-lanes.md) | Building the programs and testing with example devices |
| [Evidence](../../docs/packages/wotex-matter/provenance/executable-evidence.md) | What was tested, and with which versions |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/LICENSE)
