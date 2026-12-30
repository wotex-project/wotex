# Wotex Lab

Try out connected Things and numerical models together, without needing any hardware.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_lab.svg)](https://hex.pm/packages/wotex_lab)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_lab)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_lab.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/LICENSE)

Lab shows how the WoTEx packages fit together. A simulated sensor reports a temperature,
an Nx function works on it, and the result is a suggestion that your own code may accept
or reject. You can follow every value on the way.

Use it to learn the packages, to test an idea, or as a starting point for your own
application. It is not a production framework.

## Installation

Wotex Lab 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_lab, "~> 0.1"}
  ]
end
```

This installs `wotex`, `wotex_nx`, Nx and telemetry, and needs no C compiler. Add other
packages when you want what they do:

| Add | To use |
| --- | --- |
| `wotex_runtime` | Simulated Things |
| `wotex_binding_http`, `req` | Things over HTTP |
| `wotex_binding_mqtt`, `emqtt` | Things over MQTT |
| `wotex_directory`, `exqlite` | A Directory that finds Things, stored in SQLite |
| `wotex_continuum` | Messages between a simulated edge and cloud |
| `axon`, `exla` | Trained models and faster arithmetic |
| `explorer` | Tables and summaries of a run |
| `ex_maude` | A search for unsafe sequences of decisions |

Without them, those features return an error that names what is missing. If you add
`emqtt`, set `BUILD_WITHOUT_QUIC=1` when you compile, unless you want it to build its
QUIC library.

For a Thing with one named HTTPS header key, supply
`Wotex.Lab.Adapters.HTTP.HeaderKey` as the Runtime credential provider.
Set the same HTTPS origin on the provider and on
`Wotex.Lab.Adapters.HTTP.ReqClient`. Resolve the key on demand with
your own lookup function. The provider documentation has a complete
configuration example.

## Your first experiment

```elixir
{:ok, result} = Wotex.Lab.Examples.Thermal.run()

["temperature"] = Wotex.Nx.Encoded.feature_order(result.encoded)
"setTarget" = result.proposal.action_name
22.0 = result.proposal.input
```

This takes two readings in kelvin, converts them to Celsius, runs a small Nx function
and suggests a target temperature. Nothing is sent to a device: `proposal` is only data.
The function is a simple formula, not a trained model.

[`Thermal`](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/lib/wotex/lab/examples/thermal.ex)
is short and shows every step.

## Notebooks

Sixteen Livebook notebooks in
[`priv/cookbooks`](https://github.com/wotex-project/wotex/tree/main/packages/wotex-lab/priv/cookbooks)
each teach one thing. Start with these:

| Notebook | You will |
| --- | --- |
| `parse-td` | Read a Thing Description |
| `consume-http` | Read a Thing over HTTP |
| `thermal-nx` | Turn readings into a suggestion |
| `smart-room` | Combine three devices and a power budget |
| `window-anomaly` | Find unusual readings |

Each notebook also breaks something on purpose, so that you see how it fails. Two of
them, `formal-control` and `nerves-and-mcp`, contain steps that you can read but not run.

## The Workbench

The Workbench is a web page for running experiments, watching Things and comparing
results. It is a separate Phoenix application in
[`hosts/workbench`](https://github.com/wotex-project/wotex/tree/main/packages/wotex-lab/hosts/workbench);
its README explains how to start it.

It keeps recent measurements in memory. For host metrics, you can serve
[Prometheus text on a protected local port](../../docs/packages/wotex-lab/workbench-operations.md#run-an-external-collector)
to a reader of your choice. GreptimeDB is an optional storage backend.
The Workbench can also answer questions about a run with a language model
you configure. The model can read measurements but cannot control anything.

[`hosts/nerves`](https://github.com/wotex-project/wotex/tree/main/packages/wotex-lab/hosts/nerves)
uses a Raspberry Pi 5 as the reference board. You can also select a Pi 3 B/B+,
Pi 4 or an isolated AArch64 guest. Device qualification is separate.

## Run your own experiments

Put a Lab under your supervisor. Several can run side by side:

```elixir
children = [
  {Wotex.Lab, id: "room-a", max_children: 32},
  {Wotex.Lab, id: "room-b", max_children: 32}
]

{:ok, supervisor} = Supervisor.start_link(children, strategy: :one_for_one)
2 = length(Supervisor.which_children(supervisor))
```

Add your own processes to one with `Wotex.Lab.start_child/3`. Loading the package starts
no Lab.

A scenario describes an experiment, so that it can be repeated with the same result:

```elixir
{:ok, scenario} =
  Wotex.Lab.Scenario.new(
    id: "thermal-nx",
    title: "Temperature to inert proposal",
    capabilities: ["nx.encode", "nx.evaluate", "nx.decode"],
    seed: 42,
    max_steps: 100
  )
```

`Wotex.Lab.Runner` runs one, with time limits and faults that you choose.
`mix wotex.lab.scenarios` lists the scenarios that come with the package.

## Find your way around

```mermaid
flowchart TD
  T[Readings from Things] --> N[Nx rows and batches]
  N --> X[Your function or model]
  X --> P[Suggested Action]
  P --> A[Your rules]
  M[Optional search for unsafe sequences] -.-> A
  A --> E[Simulated Action]
```

| Module | For |
| --- | --- |
| `Wotex.Lab.Reference.Thing` | A simulated Thing |
| `Wotex.Lab.SmartRoom.Scenario` | The complete smart room example |
| `Wotex.Lab.SmartRoom.Policy` | Deciding on a suggestion exactly once |
| `Wotex.Lab.Evidence.Record` | Recording what a run used and produced |
| `Wotex.Lab.MCP` | Letting an AI assistant read Lab data; read-only unless you allow more |
| `Wotex.Lab.Formal.Profile` | Searching for unsafe sequences of decisions |

A result from a model or a search never gives permission to act.

## Development

Run commands from the repository root:

```console
mix pkg wotex-lab test test/wotex/lab/thermal_test.exs
mix check.fast --package wotex-lab
mix pkg wotex-lab check --no-retry
mix native.lint --package wotex-lab
mix native.test --package wotex-lab
```

| Read | For |
| --- | --- |
| [Operate the Workbench](../../docs/packages/wotex-lab/workbench-operations.md) | Metrics, access for others and the container |
| [Test lanes](../../docs/packages/wotex-lab/test-lanes.md) | Checks that need Docker, Rust, Node or Maude |
| [Protocol labs](../../docs/packages/wotex-lab/labs/README.md) | Experiments with real hardware |
| [Metrics and AI](../../docs/packages/wotex-lab/specs/WLB.10-metrics-storage-and-ai-inspection.md) | Limits, privacy and storage |
| [Workbench design](../../docs/packages/wotex-lab/specs/WLB.11-workbench-and-design-system.md) | Components and accessibility |
| [Catalogue](../../docs/packages/wotex-lab/specs/catalogue.yaml) | What is implemented, tested and released |

## License

[Apache-2.0](LICENSE). Maude has its own license (GPL-2.0) and is not included.
