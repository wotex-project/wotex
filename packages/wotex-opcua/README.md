# Wotex OPC UA

Read, write and follow values on OPC UA servers, such as PLCs and other industrial controllers.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_opcua.svg)](https://hex.pm/packages/wotex_opcua)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_opcua)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_opcua.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-opcua/LICENSE)

This package is an OPC UA client. It connects securely, reads and writes values, calls
methods, lists what a server offers and follows changes. You can use it directly or
through a Thing Description.

The protocol is handled by open62541, a C library, in a separate program that you build
once. If that program crashes, your Elixir application keeps running.

## Installation

Wotex OPC UA 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes in
[`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_opcua, "~> 0.1"}
  ]
end
```

Then build the program, on Linux (x86_64 or arm64) or a Mac with Apple silicon:

```console
mix wotex.opcua.native.build --workspace /absolute/workspace
```

The directory must be new, empty or from an earlier build. The build downloads fixed
versions of open62541 and OpenSSL and checks them. It needs a C11 compiler, CMake 3.20 or
later, make, Perl, Python 3 and curl 8.4 or later. Python is not needed afterwards.

The result, `wotex-native-build.json`, lists two programs with their SHA-256: the client
and a guardian, which stops the client if your application dies.

## Connect

```elixir
{:ok, session} =
  Wotex.OPCUA.connect(
    client: Wotex.OPCUA.Open62541,
    executable: host.path,
    executable_digest: host.sha256,
    guardian: guardian.path,
    guardian_digest: guardian.sha256,
    endpoint: "opc.tcp://plc.example:4840",
    security_policy: :basic256sha256,
    security_mode: :sign_and_encrypt,
    client_uri: "urn:example:client",
    server_uri: "urn:example:plc",
    certificate: "/etc/example-opcua/client.der",
    private_key: "/etc/example-opcua/client.key.der",
    server_certificate: "/etc/example-opcua/server.der",
    trust_certificate: "/etc/example-opcua/ca.der",
    crl: "/etc/example-opcua/ca.crl",
    authentication: %{type: :anonymous}
  )
```

Connections are always signed and encrypted. You can log in anonymously, with a user name
or with a certificate. The
[secure profile](../../docs/packages/wotex-opcua/specs/WOP.04-software-contract.md) lists
the security policies.

The session belongs to the process that opened it and closes when that process ends.
Other processes can read, write and call through it. With `lifecycle: :oneshot`, each
request opens and closes its own connection instead.

## Read, write and call

OPC UA names everything with a node ID, such as `ns=2;s=temperature`:

```elixir
{:ok, %{"value" => %{"type" => "Double", "value" => 21.5}}} =
  Wotex.OPCUA.send(session, %{type: :read, node_id: "ns=2;s=temperature"})

{:ok, %{"status" => 0}} =
  Wotex.OPCUA.send(session, %{
    type: :write,
    node_id: "ns=2;s=setpoint",
    value: %{type: "Double", value: 22.0}
  })

{:ok, %{"outputs" => [%{"value" => 4.5}]}} =
  Wotex.OPCUA.send(session, %{
    type: :call,
    node_id: "ns=2;s=add",
    value: %{
      object_id: "ns=0;i=85",
      arguments: [%{type: "Double", value: 1.25}, %{type: "Double", value: 3.25}]
    }
  })
```

Always give the type of a value that you write. The package does not guess it, because
`22` could be any of ten number types.

Status 0 means that the server accepted the request, not that a machine moved. If a write
or call fails with `effect: :unknown`, it may have been carried out. Read the current
value before you try again; the package never repeats it for you.

## See what a server offers

```elixir
{:ok, children} = Wotex.OPCUA.send(session, %{type: :browse, node_id: "ns=0;i=85"})
```

`ns=0;i=85` is the Objects folder, where most servers keep their data.
`Wotex.OPCUA.Browse.references/3` also returns names and types, page by page.

## Follow a value

```elixir
{:ok, subscription} =
  Wotex.OPCUA.subscribe(session, %{
    node_id: "ns=2;s=temperature",
    publishing_interval_ms: 1000,
    sampling_interval_ms: 1000
  })

reference = subscription.reference

receive do
  {:wotex_opcua, ^reference, {:ok, data_value, _metadata}} -> data_value
  {:wotex_opcua, ^reference, {:error, error}} -> error
end

:ok = Wotex.OPCUA.unsubscribe(session, subscription)
:ok = Wotex.OPCUA.disconnect(session)
```

An error is always the last message. If the connection is lost, every subscription and
waiting request fails. Connect again and subscribe again; nothing is restored for you.

## Use a Thing Description

`Wotex.OPCUA.Transport` connects the package to `wotex_runtime`:

| Profile | Supports |
| --- | --- |
| `Wotex.OPCUA.profile()` | Reading and writing Properties, with a connection for each |
| `Wotex.OPCUA.profile(:session)` | The same plus observing Properties |
| `Wotex.OPCUA.profile(:interactions)` | Method calls as Actions and subscriptions to Events |

The endpoint in the Form must match the one you configured. Forms must not contain
a `contentType` field. Browse is a direct client operation.

### Call a Method and subscribe to Events

Use the separate `:interactions` profile and a persistent SignAndEncrypt
connection. Construct the routes once per validated Thing Description. For
example, for the supplied `priv/fixtures/interactions/thing.json` use

```elixir
alias Wotex.OPCUA.Interactions

namespaces = %{2 => "urn:cell"}
routes = [
  %{kind: :action, name: "subtract", object_id: "ns=2;i=100", namespaces: namespaces,
    href: "opc.tcp://127.0.0.1:4840/server?id=ns%3D2%3Bi%3D101",
    inputs: [{"left", "Int32"}, {"right", "Int32"}], outputs: [{"difference", "Int32"}]},
  %{kind: :event, name: "alarm", namespaces: namespaces,
    href: "opc.tcp://127.0.0.1:4840/server?id=ns%3D0%3Bi%3D2253"}
]
{:ok, config} = Interactions.new(td, routes)
```

Add `interactions: config` and the matching `:target` to the client options
for `Wotex.OPCUA.Transport`. Use `ConsumedThing.invoke_action/4` with
`%{"left" => 11, "right" => 3}`. The example Method returns a named
`difference`. The route checks both the exact Variant type and the
Action's DataSchema. In the example, `left` can be at most 100. A request
with `left` set to 101 fails before opening a Session. The output maximum
is 8. If the server returns 9, the Call has already been sent and its
effect is unknown. Reconcile with an independent read before deciding
what to do next.

The adapter checks constants, enumerations, inclusive and exclusive
bounds, `multipleOf` and exactly one matching `oneOf` alternative when
present. Decimal steps use the shortest decimal that round-trips to a
Double. For a step of 0.1, the adapter accepts 0.3 and rejects
0.30000000000000004. The wire value is still a Double.

Supervise the child from `ConsumedThing.event_subscription_child_spec/4`
and stop it with `Wotex.Runtime.Subscription.stop/1`. Every Event has
a binary EventId, typed EventType and SourceNode, raw Time ticks, Message
and Severity. A gap requires an explicitly acquired replacement. Keep
the original Action outcome separate from these observations.

## Work with values alone

These functions need no program and no server:

```elixir
{:ok, node} = Wotex.OPCUA.Address.new("ns=2;s=temperature")
{:ok, bytes} = Wotex.OPCUA.Binary.encode_node_id(node)
{:ok, ^node, <<>>} = Wotex.OPCUA.Binary.decode_node_id(bytes)
```

## Not supported

History, PubSub, custom EventFilters, switching to a redundant server and reverse connect.
The package is not certified by the OPC Foundation.

## Development

Run commands from the repository root:

```console
mix pkg wotex-opcua test test/wotex/opcua/value_test.exs
mix check.fast --package wotex-opcua
mix pkg wotex-opcua check --no-retry
mix native.lint --package wotex-opcua
```

The ordinary tests need a C compiler (`cc`) but no server.

| Read | For |
| --- | --- |
| [Implemented profile](../../docs/packages/wotex-opcua/specs/WOP.03-implemented-profile.md) | What works, in detail |
| [Client](../../docs/packages/wotex-opcua/specs/WOP.05-standalone-client-and-preservation.md) | Requests, results and errors |
| [Thing Descriptions](../../docs/packages/wotex-opcua/specs/WOP.06-wotex-integration.md) | Forms and profiles |
| [Native program](../../docs/packages/wotex-opcua/specs/WOP.07-native-executable.md) | How it is built and controlled |
| [Security](../../docs/packages/wotex-opcua/security.md) | Certificates, keys and trust |
| [Qualification](../../docs/packages/wotex-opcua/plans/qualification.md) | Testing with real server software |
| [Evidence](../../docs/packages/wotex-opcua/provenance/executable-evidence.md) | What was tested, and where |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-opcua/LICENSE)
