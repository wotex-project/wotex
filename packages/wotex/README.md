# Wotex

Read, check and write W3C Thing Descriptions in Elixir.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex.svg)](https://hex.pm/packages/wotex)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex/LICENSE)

A Thing Description is a JSON document that says what a device can do and how to reach it.
This package turns it into an Elixir value, tells you what is wrong with it, and writes it
back without losing anything.

It does not talk to devices. For that, use
[`wotex_runtime`](https://hexdocs.pm/wotex_runtime) and a protocol package.

## Installation

Wotex 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex, "~> 0.1"}
  ]
end
```

## Read a Thing Description

```elixir
json = ~S({
  "@context":"https://www.w3.org/2022/wot/td/v1.1",
  "title":"Weather station",
  "security":["nosec_sc"],
  "securityDefinitions":{"nosec_sc":{"scheme":"nosec"}},
  "properties":{
    "temperature":{
      "type":"number",
      "forms":[{"href":"https://example.test/temperature","op":"readproperty"}]
    }
  }
})

{:ok, td} = Wotex.ThingDescription.parse(json)
"Weather station" = Wotex.ThingDescription.to_map(td)["title"]
{:ok, ^json} = Wotex.ThingDescription.encode(td, :source)
{:ok, canonical} = Wotex.ThingDescription.encode(td, :canonical)
```

`:source` returns the original text. It is available until you change the value.
`:canonical` sorts the keys, so that equal documents give equal text. This is the
package's own format, not RFC 8785.

## Create one

```elixir
{:ok, td} =
  Wotex.ThingDescription.from_map(%{
    "@context" => Wotex.td_context_1_1(),
    "title" => "Motor",
    "security" => ["nosec_sc"],
    "securityDefinitions" => %{"nosec_sc" => %{"scheme" => "nosec"}}
  })

{:ok, changed} = Wotex.ThingDescription.put_id(td, "urn:example:motor:1")
"urn:example:motor:1" = Wotex.ThingDescription.id(changed)
```

## Work with a part of it

```elixir
{:ok, form} =
  Wotex.Form.new(%{
    "href" => "/properties/temperature",
    "op" => ["readproperty"],
    "x-vendor-hint" => %{"quality" => "high"}
  })

"/properties/temperature" = Wotex.Form.href(form)
["readproperty"] = Wotex.Form.operations(form)

%{"x-vendor-hint" => %{"quality" => "high"}} =
  Map.take(Wotex.Form.to_map(form), ["x-vendor-hint"])
```

There are similar modules for a DataSchema, Property, Action, Event and security scheme. Use
their functions instead of the struct fields, which may change.

Members that the package does not know, such as `x-vendor-hint`, are kept as they are.

If a Form has no `op`, `Wotex.Form.operations/2` returns the default from the standard.

## Read a Thing Model

A Thing Model is a template for many devices. It is not a device that you can use:

```elixir
model_json = ~S({
  "@context":"https://www.w3.org/2022/wot/td/v1.1",
  "@type":"tm:ThingModel",
  "title":"Thermostat model",
  "properties":{"temperature":{"type":"number","unit":"Cel"}},
  "tm:optional":["/properties/temperature"]
})

{:ok, model} = Wotex.ThingModel.parse(model_json)
"Thermostat model" = Wotex.ThingModel.to_map(model)["title"]
```

## Errors

Wrong input returns an error and does not raise:

```elixir
{:error, %Wotex.Error{code: :object_required, phase: :value, path: "/"}} =
  Wotex.ThingDescription.from_map([])
```

Use `code`, `phase` and `path` in your code. The text of a message may change. `details` can
contain parts of the document, so check it before you write it to a log.

## Limits

| Option | Default |
| --- | --- |
| `max_bytes` | 1 MiB |
| `max_depth` | 64 levels |
| `max_nodes` | 100,000 values |
| `max_string_bytes` | 256 KiB for each string |
| `max_collection_size` | 10,000 members for each object or list |

Choose lower limits for documents from others:

```elixir
Wotex.ThingDescription.parse(json,
  max_bytes: 64_000,
  max_depth: 24,
  max_nodes: 10_000,
  max_string_bytes: 4_096,
  max_collection_size: 512
)
```

With `validate: false` you can load a document that is not complete yet. The limits still
apply.

## Supported standards

| Standard | Support |
| --- | --- |
| [Thing Description 1.1](https://www.w3.org/TR/wot-thing-description11/), 5 December 2023 | `application/td+json` |
| Thing Model 1.1, from the same document | `application/tm+json` |
| Turtle, RDF/XML and Thing Description 2.0 | Not supported |

The package checks documents against the W3C's own JSON Schema and some further rules. It
never downloads a JSON-LD context.

## Development

Run commands from the repository root:

```console
mix pkg wotex test test/wotex/thing_description_test.exs
mix check.fast --package wotex
mix pkg wotex check --no-retry
```

The complete check also builds the package and tests it in a separate application.

| Read | For |
| --- | --- |
| [Specifications](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex/specs/catalogue.yaml) | Every rule and what is implemented |
| [Test documents](../../docs/packages/wotex/provenance/reference-corpus.md) | Correct and incorrect examples that are tested |
| [Release evidence](../../docs/packages/wotex/provenance/release-evidence.md) | Tested versions and what the results mean |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex/LICENSE). The
W3C files in `priv/w3c/` have the W3C Software and Document License; see [NOTICE](NOTICE).
