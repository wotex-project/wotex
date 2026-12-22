# Wotex Thread

Inspect and manage Thread networks, the low-power radio networks used by many Matter devices.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_thread.svg)](https://hex.pm/packages/wotex_thread)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_thread)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_thread.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-thread/LICENSE)

Use this package to:

- check the state of a Thread network that is already running;
- create and manage your own network from Linux with a Thread radio;
- let new devices join.

Thread only connects devices. To read a sensor or switch a light on the network, use a
package such as `wotex_matter` or `wotex_coap`.

## Installation

Wotex Thread 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_thread, "~> 0.1"}
  ]
end
```

There are two clients:

| Client | Use it to | Needs |
| --- | --- | --- |
| `Wotex.Thread.Daemon` | Look at a network | A running `ot-daemon` |
| `Wotex.Thread.OpenThread` | Create and manage a network | Linux, a Thread radio and a program that you build |

## Look at a running network

```elixir
{:ok, session} =
  Wotex.Thread.connect(
    client: Wotex.Thread.Daemon,
    socket_path: "/run/openthread-wpan0.sock",
    timeout: 3000
  )

{:ok, role} = Wotex.Thread.send(session, %{type: :state})
:ok = Wotex.Thread.disconnect(session)
```

`role` is, for example, `"leader"` or `"child"`. You can also ask for `:version`,
`:network_name` and `:rloc16`, the device's short address. This client only reads. Use
the session from the process that opened it.

## Manage a network

First build the program on Linux; see
[builds and test lanes](../../docs/packages/wotex-thread/test-lanes.md). Then connect:

```elixir
{:ok, session} =
  Wotex.Thread.connect(
    client: Wotex.Thread.OpenThread,
    executable: host.path,
    executable_sha256: host.sha256,
    radio_url: "spinel+hdlc+uart:///dev/ttyACM0",
    interface: "wpan0",
    storage_path: "/var/lib/example-thread",
    storage_mode: :create_new,
    owner: self(),
    timeout: 5000
  )
```

`storage_mode: :create_new` is for the first time. Later, use `:open_existing` to continue
with the same network.

An Operational Dataset holds the network's name, channel and keys. If you have one as
bytes, use it to form the network:

```elixir
{:ok, dataset} = Wotex.Thread.Dataset.decode(dataset_bytes)
{:ok, %{role: :leader}} = Wotex.Thread.form_network(session, dataset, 10_000)
```

Anyone with the dataset can join the network, so treat it as a password. `inspect/1`
hides its contents, but `Wotex.Thread.Dataset.encode/1` and
`Wotex.Thread.get_dataset/3` return the keys.

## Let a device join

The device's address (EUI-64) and joining password (PSKd) are usually on its label:

```elixir
{:ok, identity} = Wotex.Thread.JoinerIdentity.new(%{eui64: <<0, 11, 87, 255, 254, 1, 2, 3>>})

{:ok, admission} =
  Wotex.Thread.JoinerAdmission.new(%{identity: identity, pskd: "WTEST123", lifetime: 60})

{:ok, %{state: :active}} = Wotex.Thread.commissioner_start(session, timeout: 5000)
{:ok, _} = Wotex.Thread.add_joiner(session, admission, 5000)
```

The device now has 60 seconds to join. A successful call means that it may join, not that
it has. To make your own radio join another network, use `Wotex.Thread.joiner_start/3`.

## Follow the state

```elixir
{:ok, subscription} = Wotex.Thread.subscribe(session, %{type: :state})
reference = subscription.reference

receive do
  {:wotex_thread, ^reference, {:ok, state, _changes}} -> state.role
  {:wotex_thread, ^reference, {:error, error}} -> error
end

:ok = Wotex.Thread.unsubscribe(session, subscription)
:ok = Wotex.Thread.disconnect(session)
```

You get the current state first and then every change. Changes that happen close together
can arrive as one message. An error is always the last message.

## What the results mean

- An accepted dataset update is not active yet. The result says
  `effective: :not_verified`; check the state afterwards.
- A device that has joined may still need time to connect.
- After an error with `effect: :unknown`, the change may have happened. Check the state
  before you try again. The package never repeats a change for you.

## Use a Thing Description

`Wotex.Thread.Transport` lets a ConsumedThing read `/state`, `/version`, `/network-name`
and `/rloc16` from an `ot-daemon` through `thread+unix` Forms. It cannot change anything.
The [integration specification](../../docs/packages/wotex-thread/specs/WTH.06-wotex-integration.md)
describes the Forms.

## Not supported

Managing a border router. Tests with the real OpenThread code use its simulated radios;
there are no results from physical radios yet.

## Development

Run commands from the repository root:

```console
mix pkg wotex-thread test test/wotex/thread/dataset_test.exs
mix check.fast --package wotex-thread
mix pkg wotex-thread check --no-retry
mix native.lint --package wotex-thread
mix native.test --package wotex-thread
```

The ordinary tests need a C compiler at `/usr/bin/cc` and `escript`, which comes with
Erlang, but no radio.

| Read | For |
| --- | --- |
| [Implemented profile](../../docs/packages/wotex-thread/specs/WTH.03-implemented-profile.md) | What works today |
| [Client](../../docs/packages/wotex-thread/specs/WTH.05-standalone-client-and-preservation.md) | Every operation and its errors |
| [Native program](../../docs/packages/wotex-thread/specs/WTH.07-native-backend.md) | How it is built and controlled |
| [Security](../../docs/packages/wotex-thread/security.md) | Keys and updates to OpenThread |
| [Builds and test lanes](../../docs/packages/wotex-thread/test-lanes.md) | Building the program and testing networks |
| [Evidence](../../docs/packages/wotex-thread/provenance/executable-evidence.md) | What was tested, and where |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-thread/LICENSE)
