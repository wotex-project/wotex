# Wotex Continuum

Send readings, Action requests and results between edge devices and the cloud, even when
the connection is not always there.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_continuum.svg)](https://hex.pm/packages/wotex_continuum)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_continuum)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_continuum.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-continuum/LICENSE)

When a device is offline, a request may wait for hours and pass through several systems.
Each system must read it in the same way. This package defines those messages: what they
contain, how they are checked and how they look as JSON.

It only creates, checks and converts messages. It does not send, store or carry them out.

## Installation

Wotex Continuum 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_continuum, "~> 0.1"}
  ]
end
```

## Create a message and send it as JSON

This asks a pump to change its level:

```elixir
alias WotexContinuum.{ActionIntent, ActionResult, Codec}

scope = %{
  execution_id: "run-1",
  node_id: "edge-a",
  mode: %{deployment: :air_gapped, connectivity: :disconnected},
  observed_at: "2026-09-02T10:00:00Z"
}

{:ok, intent} =
  ActionIntent.from_map(%{
    intent_id: "intent-1",
    thing_id: "urn:example:pump-7",
    action_name: "setLevel",
    input: %{"level" => 42},
    requested_at: "2026-09-02T10:00:01Z",
    idempotency_key: "set-level-1",
    context: scope
  })

{:ok, json} = Codec.encode(intent)
```

The scope says where the message was made. The receiver can use `idempotency_key` to
notice that it already handled this request.

## Read a message

```elixir
{:ok, %ActionIntent{action_name: "setLevel"} = received} = Codec.decode(json)
```

`decode/2` finds the right type by itself. It limits size and depth, and refuses unknown
fields. Reading a request does not carry it out: first check that the sender may do this.

Then answer with a result:

```elixir
{:ok, result} =
  ActionResult.from_map(%{
    result_id: "result-1",
    intent_id: received.intent_id,
    status: :succeeded,
    output: %{"level" => 42},
    started_at: "2026-09-02T10:05:00Z",
    completed_at: "2026-09-02T10:05:03Z",
    context: scope
  })
```

If you do not know what happened, use the status `:unknown` and find out before you try
again.

## Which message do I need?

| To send | Use |
| --- | --- |
| A reading or an Event | `WotexContinuum.ObservationProposal` |
| A request for an Action, and its result | `WotexContinuum.ActionIntent`, `WotexContinuum.ActionResult` |
| How far a delivery is | `WotexContinuum.Delivery` |
| A reference to evidence stored elsewhere | `WotexContinuum.EvidenceReference` |
| What a program contains and can do | `WotexContinuum.Manifest`, `WotexContinuum.Capability` |
| Whether something is starting, running or stopped | `WotexContinuum.Lifecycle` |
| That something works only partly | `WotexContinuum.Degradation` |
| That data was exported or removed | `WotexContinuum.ExitReceipt` |

## Check whether two systems fit together

```elixir
alias WotexContinuum.{Capability, Compatibility}

{:ok, needs} =
  Compatibility.from_map(%{
    schema_requirement: "~> 2.0",
    required_capabilities: [%{id: "pump.control", version_requirement: "~> 1.2"}]
  })

{:ok, offers} =
  Capability.from_map(%{
    id: "pump.control",
    version: "1.0.0",
    operations: ["setLevel"],
    modes: [:air_gapped],
    network: :none,
    degradation: :fail_closed
  })

{:error, [%{type: :capability_version, actual: "1.0.0"}]} =
  Compatibility.evaluate(needs, WotexContinuum.schema_version(), [offers])
```

You get every mismatch, not only the first. A match compares what both sides say about
themselves; it does not prove that they work.

## Versions

Every message contains a `schema_version`, now 2.0.0. It is separate from the version of
this package. Messages from version 1.0.0 are refused, because a message type was renamed
from `execution_context` to `execution_scope`.

To calculate a digest or a signature, use `Codec.encode(value, canonical: true)`: the same
value then always gives the same bytes. This is the package's own format, not RFC 8785.

For other languages, the package contains
[JSON Schemas and example messages](https://github.com/wotex-project/wotex/tree/main/packages/wotex-continuum/priv).

## Errors

Wrong input returns `{:error, %WotexContinuum.Error{}}` and does not raise. `code` says
what is wrong, and `path` says where, such as `"/context/mode"`.

## Relation to the standard

Thing, Property, Action and Event have their W3C meaning. The messages themselves are
defined by this project; the W3C has no standard for them.

## Development

Run commands from the repository root:

```console
mix pkg wotex-continuum test test/wotex_continuum/codec_test.exs
mix check.fast --package wotex-continuum
mix pkg wotex-continuum check --no-retry
```

The complete check also builds the package and installs it in separate test applications.

| Read | For |
| --- | --- |
| [Manifests and capabilities](../../docs/packages/wotex-continuum/specs/WCT.01-manifest-context-capability.md) | Programs, scopes and compatibility |
| [Messages](../../docs/packages/wotex-continuum/specs/WCT.02-exchange-values.md) | Readings, Actions, evidence and delivery |
| [Modes and lifecycle](../../docs/packages/wotex-continuum/specs/WCT.03-mode-lifecycle-exit.md) | States and how they may change |
| [Every field](../../docs/packages/wotex-continuum/plans/WCT-C01-contract-map.md) | Defaults, `null` and errors, with their tests |
| [Limits when reading](../../docs/packages/wotex-continuum/plans/WCT-C02-admission-map.md) | What is accepted from Elixir and from JSON |
| [Archive test](../../docs/packages/wotex-continuum/plans/WCT-C04-archive-consumer.md) | How the finished package is tested |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-continuum/LICENSE)
