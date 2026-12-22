# Wotex Nx

Turn sensor readings into tensors for Nx models, and model output back into readable values.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_nx.svg)](https://hex.pm/packages/wotex_nx)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_nx)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_nx.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-nx/LICENSE)

A model needs numbers in a fixed order. Readings from Things arrive at different times, in
different units, and sometimes not at all. This package puts them in rows, checks units
and quality, marks what is missing and builds an `Nx.Batch`. Afterwards it turns the
model's output into a prediction, an anomaly or a suggested Action.

It does not train, choose or run models, and never carries out an Action.

## Installation

Wotex Nx 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_nx, "~> 0.1"}
  ]
end
```

It uses Nx 0.13.1.

## From readings to a suggestion

This example takes two temperature readings, calculates their average, and suggests it as
a new target temperature.

**1. Describe the input.** A feature is one input of the model. Its type and unit come
from the Property's DataSchema:

```elixir
alias Wotex.DataSchema
alias Wotex.Nx.{Decoder, Encoder, Feature, Observation, OutputSchema, Schema, Window}

{:ok, celsius} = DataSchema.new(%{"type" => "number", "unit" => "Cel"})

{:ok, temperature} =
  Feature.new(
    name: "temperature",
    thing_id: "urn:example:room",
    affordance_type: :property,
    affordance_name: "temperature",
    data_schema: celsius,
    accepted_quality: [:good],
    missing: :error
  )

{:ok, schema} = Schema.new(features: [temperature], max_rows: 128)
```

**2. Add the readings.** Times are whole numbers; here they are milliseconds:

```elixir
readings =
  for {time, value} <- [{0, 20.0}, {60_000, 22.0}] do
    {:ok, reading} =
      Observation.new(
        id: "reading-#{time}",
        thing_id: "urn:example:room",
        affordance_type: :property,
        affordance_name: "temperature",
        observed_at: time,
        value: value,
        unit: "Cel"
      )

    reading
  end
```

**3. Put them in rows and encode them.** This window has one row for each minute and uses
the latest reading at that time:

```elixir
{:ok, window} = Window.new(start: 0, step: 60_000, count: 2, strategy: :latest)
{:ok, rows} = Window.resample(readings, schema, window)
{:ok, encoded} = Encoder.encode(rows, schema)
```

**4. Run your model.** It gets the values, the masks and the quality of every row:

```elixir
average = fn {{temperatures}, {_observed}, _quality} -> Nx.mean(temperatures) end
output = Nx.Defn.jit_apply(average, [encoded])
```

**5. Turn the output into a suggestion:**

```elixir
{:ok, output_schema} =
  OutputSchema.new(
    kind: :action_proposal,
    thing_id: "urn:example:room",
    affordance_type: :action,
    affordance_name: "setTarget",
    data_schema: celsius
  )

{:ok, proposal} = Decoder.decode(output, output_schema, id: "suggestion-1", proposed_at: 60_000)
21.0 = proposal.input
```

`proposal` is only data. Your application decides whether to invoke the Action.

## Missing and unusual readings

You decide for each feature what happens:

| Option of `Feature.new/1` | Decides |
| --- | --- |
| `missing` | Whether a missing reading is an error or gets a fill value |
| `accepted_quality` | Which readings are good enough: `:good`, `:uncertain`, `:bad` |
| `normalization` | Whether and how to scale values, with numbers that you give |

Units are never guessed. A reading in another unit is an error, unless you pass your own
`Wotex.Nx.UnitConverter` to `Encoder.encode/3` as `unit_converter: {module, config}`.

In a mask, 1 means that the value was measured and 0 means that it was filled in.

## Use it with a serving or Axon

All rows together are one sample. With `Nx.Serving`, set `batch_size` to at least
`Encoded.row_count(encoded)`. Otherwise the rows are split up and the result is wrong,
without an error.

`Encoded.template/1` returns the shapes for an `Axon.input` or a serving. The values are
on the Nx backend that was the default when you encoded them.

## Errors

Functions return `{:error, %Wotex.Nx.Error{}}` with the step (`phase`) and a `code`.
Everything is checked before a tensor is built, and the limits in `Schema.new/1` stop a
request that is too large.

## Development

Run commands from the repository root:

```console
mix pkg wotex-nx test test/wotex/nx/window_encoder_test.exs
mix check.fast --package wotex-nx
mix pkg wotex-nx check --no-retry
```

| Read | For |
| --- | --- |
| [Specification](../../docs/packages/wotex-nx/specs/WNX.01-observation-numerical-boundary.md) | Every rule |
| [Tested versions](../../docs/packages/wotex-nx/provenance/runtime-backend-cohort.md) | Results are only compared on Nx's own backend |
| [Batches and output](../../docs/packages/wotex-nx/decisions/0002-batch-and-output-contract.md) | Why it works this way |

Observations, predictions, anomalies and suggestions are terms of this package, not of the
W3C.

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-nx/LICENSE)
