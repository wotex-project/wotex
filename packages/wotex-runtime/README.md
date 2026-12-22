# Wotex Runtime

Read, write and observe Things without tying your code to one protocol.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_runtime.svg)](https://hex.pm/packages/wotex_runtime)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_runtime)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_runtime.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-runtime/LICENSE)

A Thing Description says what a device offers and how to reach it. Runtime picks a way
that you support, gets the credential, and calls the protocol package for you. Your
code asks for `"temperature"`, and does not need to know whether the answer came over
HTTP, MQTT or CoAP.

Calls run in your own process. Runtime starts nothing when loaded, and a subscription
is a child that you put under your own supervisor.

## Installation

Wotex Runtime 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).
You also need a protocol package, such as `wotex_binding_http`, or a transport of your
own.

```elixir
def deps do
  [
    {:wotex_runtime, "~> 0.1"}
  ]
end
```

## A complete example

A transport carries out one request. This one answers from memory, which is also handy
in tests:

```elixir
defmodule MyApp.MemoryTransport do
  @behaviour Wotex.Runtime.Transport

  alias Wotex.Runtime.Result

  @impl true
  def request(request, _execution_context, values) do
    Result.new(request.request_id, request.operation, values[request.affordance_name])
  end

  @impl true
  def subscribe(request, owner, _execution_context, values) do
    send(owner, {:wotex_transport, {:ok, values[request.affordance_name], %{}}})
    {:ok, :subscription}
  end

  @impl true
  def unsubscribe(:subscription, _request, _execution_context, _values), do: :ok
end

defmodule MyApp.NoCredentials do
  @behaviour Wotex.Runtime.Credentials

  @impl true
  def resolve(_security, _form, _context, _options), do: {:ok, nil}
end
```

Combine it with a Thing Description, then read a Property:

```elixir
alias Wotex.Runtime.{BindingProfile, ConsumedThing, Context}

{:ok, thing} =
  Wotex.ThingDescription.from_map(%{
    "@context" => Wotex.td_context_1_1(),
    "title" => "Room sensor",
    "securityDefinitions" => %{"none" => %{"scheme" => "nosec"}},
    "security" => ["none"],
    "properties" => %{
      "temperature" => %{
        "type" => "number",
        "observable" => true,
        "forms" => [
          %{
            "href" => "https://sensor.example/temperature",
            "op" => ["readproperty", "observeproperty", "unobserveproperty"]
          }
        ]
      }
    }
  })

{:ok, profile} =
  BindingProfile.new(
    id: :memory,
    schemes: ["https"],
    operations: [:readproperty, :observeproperty, :unobserveproperty],
    media_types: ["application/json"]
  )

{:ok, sensor} =
  ConsumedThing.new(thing,
    profiles: [profile],
    transports: %{memory: {MyApp.MemoryTransport, %{"temperature" => 21.5}}},
    credentials: {MyApp.NoCredentials, []}
  )

context =
  Context.new!(
    request_id: "read-1",
    deadline: System.monotonic_time(:millisecond) + 5_000
  )

{:ok, result} = ConsumedThing.read_property(sensor, "temperature", context)
21.5 = result.payload
```

You choose the request ID and deadline. When several Forms would work, the same one is
always chosen, in the order the Thing Description lists them.

Writing, Actions and reading several Properties at once work the same way; see
`Wotex.Runtime.ConsumedThing`.

## Follow a Property or Event

```elixir
{:ok, child} =
  ConsumedThing.observation_child_spec(sensor, "temperature", context,
    id: :room_temperature,
    receiver: self(),
    restart: :transient
  )

{:ok, supervisor} = Supervisor.start_link([child], strategy: :one_for_one)

receive do
  {:wotex_runtime, :room_temperature, {:ok, 21.5, _metadata}} -> :ok
after
  1_000 -> raise "no reading"
end

:ok = Supervisor.stop(supervisor)
```

| Message | Meaning |
| --- | --- |
| `{:ok, value, metadata}` | A new value |
| `{:error, error}` | One message could not be used, or the subscription failed |
| `{:status, status}` | The connection changed, such as `:reconnected` |

- The subscription stops when the receiver stops.
- It also stops after `:session_lost` or `:transport_down`. Your supervisor's restart
  setting decides what happens next.
- If the receiver may fall behind, set `max_queue_length` with `overflow: :drop` or
  `:stop`.

## Offer a Thing

`Wotex.Runtime.ExposedThing` is the other side. Register a function for each operation:

```elixir
handlers = %{
  {:readproperty, "temperature"} => fn _input, _context -> {:ok, 21.5} end
}

{:ok, exposed} = Wotex.Runtime.ExposedThing.new(thing, handlers)

{:ok, 21.5} =
  Wotex.Runtime.ExposedThing.dispatch(exposed, :readproperty, "temperature", nil, context)
```

Runtime only finds the function and calls it. Before that, your server must check who is
asking, whether they may, and whether the input is valid.

## Errors, credentials and retries

- Errors are `Wotex.Runtime.Error` values. A protocol error is under `details.cause`.
- `Wotex.Runtime.Retry.decision/3` says whether a failure is worth retrying. Runtime
  never retries by itself.
- Credentials are fetched for each request and passed straight to the transport. They
  are not kept in results, errors or telemetry. Do not put secrets in the `context`.
- `Wotex.Runtime.Telemetry` lists the events to monitor.

A successful result means that the protocol exchange worked. It does not prove that a
device moved, or that a caller was allowed to ask.

## Optional: decoders and drivers you install

Some systems load vendor decoders or native drivers, and need to know exactly which
version is running. These modules check that. Nothing above needs them.

| Module | Use it to |
| --- | --- |
| `Wotex.Runtime.Implementation.Admission` | Check a component against your trust and policy decisions |
| `Wotex.Runtime.Implementation.Plan` | Fix its version and configuration |
| `Wotex.Runtime.Implementation.Lifecycle` | Replace a running version safely |
| `Wotex.Runtime.Codec` | Decode bytes with an approved decoder |
| `Wotex.Runtime.Codec.Beam` | Run a trusted Elixir decoder with a time limit |
| `Wotex.Runtime.Codec.Wire` | Exchange messages with a decoder in another process |
| `Wotex.Runtime.Codec.JSON` | Decode JSON without rounding numbers |

Read the specifications for [admission](../../docs/packages/wotex-runtime/specs/WRT.04-implementation-admission.md),
[replacement](../../docs/packages/wotex-runtime/specs/WRT.05-implementation-lifecycle.md) and
[decoding](../../docs/packages/wotex-runtime/specs/WRT.06-bounded-codec.md) before using
them. A decoder that runs inside the BEAM is not sandboxed.

## Standards

Operations follow Thing Description 1.1. The API resembles the
[W3C Scripting API note](https://www.w3.org/TR/wot-scripting-api/) of 3 October 2023
but does not claim to conform to it.

## Development

Run commands from the repository root:

```console
mix pkg wotex-runtime test test/wotex/runtime/consumed_thing_test.exs
mix check.fast --package wotex-runtime
mix pkg wotex-runtime check --no-retry
```

Read [CONTRIBUTING.md](https://github.com/wotex-project/wotex/blob/main/CONTRIBUTING.md)
before changing an operation or callback. Two slower release checks are described in
[WRT-C04](../../docs/packages/wotex-runtime/plans/WRT-C04-reference-consumer.md) and
[WRT-C05](../../docs/packages/wotex-runtime/plans/WRT-C05-release-evidence.md).

## License

[Apache-2.0](LICENSE).
