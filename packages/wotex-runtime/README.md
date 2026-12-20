# Wotex Runtime

**Caller-owned ConsumedThing and ExposedThing mechanics for Elixir.**

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_runtime.svg)](https://hex.pm/packages/wotex_runtime)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_runtime)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_runtime.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-runtime/LICENSE)

[Installation](#installation) ·
[Quick start](#quick-start) ·
[Execution model](#execution-model) ·
[Consumer ports](#consumer-ports) ·
[Subscriptions](#subscriptions) ·
[Boundary](#boundary) ·
[Development](#development)

---

Wotex Runtime turns the values in `wotex` into explicit interaction plans. It
constructs ConsumedThings and ExposedThings, selects compatible Forms and
binding profiles deterministically, resolves credentials through a consumer
port, and delegates protocol exchange to a consumer-supplied transport.

The package does not start an application callback or own a singleton. Ordinary
Property and Action operations run in the caller. Long-lived observations and
Event subscriptions are returned as child specifications so the consumer
chooses their supervision, names, restart policy, and multiplicity.

The same mechanics cover TD 1.1 top-level Forms: aggregate Property reads and
writes, Action status queries, Property observation, and Event subscription.
They remain ordinary transport requests and caller-supervised children rather
than a second state or process model.

## Optional implementation admission

`Wotex.Runtime.Implementation.Descriptor` parses bounded metadata without
starting work. The consumer supplies installed `Registration` values and
current `Verification`, `Trust`, `Policy` and `Inputs` decisions.
`Admission.new/2` checks their exact identities and limits. `Plan.new/4`
binds non-secret configuration through an explicit pure schema validator
and a consumer-assigned `InstanceKey`. It checks the retained descriptor,
registration, deployment, horizon and limits before invoking that validator.
Runtime declares OTP `:crypto` for computing record identities.

Call `Admission.revalidate/2` with current inputs immediately before execution.
Receipt constructors check syntax. For `verified_update`, a consumer verifier
must validate the signatures, root, validity, revocation and saved versions
before supplying a decision. If installations can overlap, serialize
the final version check and publication of the approved receipt. A failed
update never selects a local pin.
For a native start, call `Plan.revalidate_native/3` with the plan, current
inputs and the binding's independent observation of the deployment. Supply
the owner's pinned plan digest and instance key. Reject any substitution
before acquiring a resource. The binding owns native verification, isolation
and process custody. Ordinary
ConsumedThing and ExposedThing use remains independent of descriptors.
`Lifecycle.new/1` constructs a passive admitted instance. `Lifecycle.transition/2`
applies generation-bound observations and keeps cleanup outcomes explicit.
If revalidation fails before startup, pass `:revalidation_failed` with the
admission error code and a nil cleanup outcome. The candidate is terminal
and the consumer can keep the previous route.
To replace a generation, call `Lifecycle.replace/3` with the previous and
candidate `{lifecycle, plan}` pairs and the candidate's current inputs.
A stateless switch drains the previous route while old requests finish.
For an exclusive store, confirm cleanup before starting its successor
and wait for a separate ready event before routing requests.
A later loss or cleanup diagnostic preserves an earlier `effect_unknown`,
even after local resources are confirmed released.
The consumer serializes routing; the binding verifies readiness and resource
release. A stopped generation is terminal. When two observations share a
service, close only the departing owner's handle. A replacement observation
needs a fresh identity and credentials. Report continuity loss to the old
receiver. The archive consumer exercises these transitions on one OTP event
manager. Native execution remains under development.

`Wotex.Runtime.Codec.decode/5` admits bounded bytes and flat metadata before
calling an explicitly supplied executor. In an executor, call
`Wotex.Runtime.Codec.validate_request(input, metadata, call)` before sending
the payload to an owner or worker. A successful check covers request shape
and size. Check the owning Plan, latest permission and deadline separately.
Results carry an inert typed tree
and exact implementation, configuration, generation and request identities.
`Codec.Value` preserves full 64-bit integers and normalized decimals without
floating conversion. Result inspection omits decoded values. Executor errors
may omit descriptor and instance identities. If either names a different
implementation, scope or generation, the facade returns `correlation_failed`
without forwarding the foreign details.

`Wotex.Runtime.Codec.Beam` runs a registered trusted decoder under a separate
local consumer-owned Task.Supervisor with `max_children: 1` per instance. Supply
the decoder module, exact contract reference, supervisor pid, current-input
callback and matching clock callback. One timer covers supervised startup,
decoding and output admission. The executor checks admission before decoder
entry and reply acceptance, kills timed-out workers and reaps them on owner
death. The worker checks that timer after sampling the supplied clock.
The clock must stay nondecreasing through output acceptance, even for
submillisecond changes. Unresolved cleanup returns `cleanup_unconfirmed`.
Trusted BEAM tasks provide no VM or descendant isolation. Protocol
bindings own process executors and native qualification.

`Wotex.Runtime.Codec.Wire` validates and canonically encodes the process-codec
v1 frames. Pass raw bytes, flat metadata, the Call, sequence and remaining
milliseconds to `Wire.encode_request/5`. It checks that the line fits before
expanding bytes to Base64. Use `Wire.encode/2` for other frames with a smaller
byte limit. The LF counts toward that limit.

Use `Wire.feed/2` for a batch or `Wire.feed_one/2` when expecting exactly one
reply. Both support fragmented input. The latter rejects even a partial next
frame. The binding owns handshake state, correlation, deadlines and process
custody.

`Wotex.Runtime.Codec.JSON.decode/1` maps bounded JSON bytes into the same inert
algebra without native floats. Integral tokens retain exact signed/unsigned
64-bit values; fractional and exponent tokens normalize into exact decimals.
Duplicate decoded object keys refuse. `decode/3` implements the decoder port
with empty metadata/configuration; execution still requires the consumer's
explicit registered contract and admission.

## Installation

Wotex Runtime 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).
Add it to your dependencies; it brings `wotex` with it:

```elixir
def deps do
  [
    {:wotex_runtime, "~> 0.1"}
  ]
end
```

## Quick start

Build a binding profile and a ConsumedThing from an already validated Thing
Description:

```elixir
{:ok, profile} =
  Wotex.Runtime.BindingProfile.new(
    id: :https,
    schemes: ["https"],
    operations: [:readproperty, :writeproperty, :invokeaction],
    media_types: ["application/json"]
  )

{:ok, consumed} =
  Wotex.Runtime.ConsumedThing.new(td,
    profiles: [profile],
    transports: %{:https => {MyTransport, transport_options}},
    credentials: {MyCredentials, credential_options}
  )

context =
  Wotex.Runtime.Context.new!(
    request_id: "request-018f",
    deadline: System.monotonic_time(:millisecond) + 5_000,
    metadata: %{trace_id: "trace-42"}
  )

{:ok, result} =
  Wotex.Runtime.ConsumedThing.read_property(consumed, "temperature", context)
```

The consumer creates request identifiers and deadlines. Runtime planning and
retry/budget decisions do not read a clock, generate identity, or infer a default
transport; telemetry reads clocks only to measure events. Fixed Runtime
admission limits are available from `Wotex.Runtime.Limits`: 256 request-id
bytes, 64 top-level metadata entries, 32 binding profiles, and 128 Forms for a
single interaction scan. Nested metadata and interaction payload bounds remain
with the consumer and binding.

## Execution model

Each synchronous operation follows one visible path:

```text
Thing Description + operation
  -> deterministic Form and binding-profile selection
  -> credential-free protocol request
  -> per-request consumer credential resolution
  -> consumer transport call
  -> typed protocol result
```

Supported operation atoms are available from `Wotex.Runtime.operations/0` and
use the TD 1.1 operation vocabulary. A Form declares the requested operation
or receives the TD 1.1 default operations for its interaction context;
Thing-level Forms have no defaults.

Thing-level meta-interactions use top-level Forms. For example:

```elixir
{:ok, result} =
  Wotex.Runtime.ConsumedThing.read_multiple_properties(
    consumed,
    ["temperature", "humidity"],
    context
  )
```

`Wotex.Runtime.thing_operations/0` returns the exact nine TD 1.1 top-level
operation atoms. A binding advertises only the subset it implements.

Form selection proves only that the declarations are compatible. It does not
authorize the interaction. Likewise, a successful transport result proves the
declared protocol exchange, not canonical Property truth or a physical Action
effect.

## Consumer ports

Credential providers implement `Wotex.Runtime.Credentials`:

```elixir
defmodule MyCredentials do
  @behaviour Wotex.Runtime.Credentials

  @impl true
  def resolve(security, form, context, options) do
    # Resolve from consumer-owned custody without adding the material to `context`.
    {:ok, lookup_credential(security, form, context, options)}
  end
end
```

Transports implement `Wotex.Runtime.Transport` and receive the typed request,
an ephemeral execution context, and their consumer configuration:

```elixir
defmodule MyTransport do
  @behaviour Wotex.Runtime.Transport

  @impl true
  def request(request, execution_context, options) do
    # Execute the protocol exchange and return a Wotex.Runtime.Result.
    exchange(request, execution_context, options)
  end

  @impl true
  def subscribe(request, receiver, execution_context, options) do
    subscribe_transport(request, execution_context, receiver, options)
  end

  @impl true
  def unsubscribe(handle, request, execution_context, options) do
    unsubscribe_transport(handle, request, execution_context, options)
  end
end
```

Credential material is resolved immediately before the port call. The returned
credential is not stored in a Thing Description, binding profile, request,
public error, or subscription state. Provider configuration is retained as an
opaque consumer input, so it should identify consumer custody rather than
contain raw credential material.

## ExposedThings

An ExposedThing dispatches only a handler registered for the exact operation
and Interaction Affordance name:

```elixir
handlers = %{
  {:readproperty, "temperature"} => fn _input, context ->
    {:ok, read_temperature(context)}
  end,
  {:invokeaction, "calibrate"} => fn input, context ->
    calibrate(input, context)
  end
}

{:ok, exposed} = Wotex.Runtime.ExposedThing.new(td, handlers)

Wotex.Runtime.ExposedThing.dispatch(
  exposed,
  :readproperty,
  "temperature",
  nil,
  context
)
```

The consumer remains responsible for selecting and validating the inbound
binding/Form, validating interaction data against its schema, and authenticating
and authorizing the caller before dispatch. Runtime validates the operation
family and route described by its ExposedThing contract; it does not turn a
handler lookup into protocol or policy admission.

## Subscriptions

Observations and Event subscriptions return ordinary OTP child specifications:

```elixir
{:ok, child_spec} =
  Wotex.Runtime.ConsumedThing.observation_child_spec(
    consumed,
    "temperature",
    context,
    id: {:temperature, "machine-1"},
    name: MyConsumer.TemperatureObservation,
    receiver: self(),
    restart: :transient
  )

Supervisor.start_child(MyConsumer.Supervisor, child_spec)
```

Constructing the specification starts zero processes and performs no credential
or transport work. The child returns from `init/1` immediately, then resolves
credentials and opens the protocol subscription in a continuation. It monitors
the receiver, forwards every delivery as
`{:wotex_runtime, id, {:ok, value, meta} | {:error, error} | {:status, status}}`,
stops with a `:shutdown` reason when the receiver dies, a linked transport
process exits, or the transport reports `:session_lost`, and always attempts
protocol unsubscription on graceful termination. Pass `max_queue_length` and
`overflow: :drop | :stop` to bound the receiver's mailbox. Simultaneous stop
requests perform one unsubscription; the losing caller receives the typed
`subscription_not_running` error instead of an exit.

Transport errors keep their structured `code`, `phase` and `class` as
`details.cause`, so `Wotex.Runtime.Retry.decision/3` can classify a failure
directly from the returned error. Raised or exited port callbacks become
`port_exception` errors and `[:wotex, :runtime, :port, :exception]` telemetry
events. Those events expose only normalized identity, callback, kind and code,
never the raw reason or stacktrace; see `Wotex.Runtime.Telemetry` for the full
event list.

## Standards baseline

Operation shapes follow the
[W3C Web of Things Scripting API Group Note](https://www.w3.org/TR/wot-scripting-api/)
dated 3 October 2023 and operate on Thing Description 1.1 values from `wotex`.
This package does not claim Scripting API conformance.

## Boundary

Wotex Runtime owns portable interaction planning and explicit runtime port
contracts. A consumer owns:

- persistence, canonical observations, Action-effect evidence, and transactions;
- authorization, tenancy, entitlement, and safety policy;
- credential custody and concrete transport implementations;
- supervision topology, retry scheduling, queues, and delivery guarantees; and
- protocol-specific semantics not declared by an installed binding profile.

No database, endpoint, queue, provider implementation, or application callback
belongs in this package.

## Development

The [specification catalogue](../../docs/packages/wotex-runtime/specs/catalogue.yaml)
and [completion contract](../../docs/packages/wotex-runtime/plans/wotex-runtime-completion.md)
define the work packages, evidence gates and remaining claim obligations.
Local execution tracking is not part of the published contract.

Run commands from the repository root; the
[contributing guide](https://github.com/wotex-project/wotex/blob/main/CONTRIBUTING.md)
describes the workflow and validation tiers.

```bash
mix pkg wotex-runtime test test/wotex/runtime/consumed_thing_test.exs  # one test file
mix check.fast --package wotex-runtime                                 # compile, format, Credo, tests
mix pkg wotex-runtime check --no-retry                                 # full gate
```

The full gate is the same as `WOTEX_PATH_DEPS=1 mix check --no-retry` inside
`packages/wotex-runtime`. It compiles with warnings as errors, checks the lock
and unused dependencies, formatting, `mix deps.audit` and `mix hex.audit`,
Credo, Doctor, `mix docs --warnings-as-errors`, tests with the coverage floor
(`mix coveralls`), Dialyzer, the consumer-neutral source scan
(`elixir bin/check_boundary.exs`) and `git diff --check`, and then runs the
archive check. The archive check (`mix run --no-start bin/check_package.exs`)
builds the Runtime archive and, under `WOTEX_PATH_DEPS=1`, a core archive from
`packages/wotex`, inspects the Runtime archive, and runs a separate minimal
consumer against both unpacked archives. The same check can replay a
[pinned pair](../../docs/packages/wotex-runtime/plans/WRT-C05-release-evidence.md)
using both absolute paths and SHA-256 digests. It verifies the package
contents before compiling them in the consumer and checks that Core and
Runtime stay stopped.

Two lanes run only when invoked explicitly, from `packages/wotex-runtime`,
with an exact core archive:

- [WRT-C04](../../docs/packages/wotex-runtime/plans/WRT-C04-reference-consumer.md),
  the exact-archive reference consumer:
  `WOTEX_CORE_ARCHIVE=/absolute/path/wotex-0.1.0.tar elixir bin/check_reference_consumer.exs`.
  It exercises Runtime under consumer-owned ports and supervision.
- [WRT-C05](../../docs/packages/wotex-runtime/plans/WRT-C05-release-evidence.md),
  the archive, documentation, analysis, audit and compatibility evidence used
  for release readiness.

[WRT-C06](../../docs/packages/wotex-runtime/plans/WRT-C06-stable-api.md) records
the candidate compatibility contract for consumer-visible values, callback
shapes, errors, limits, and lifecycle defaults. This package has no native
build, software profile or container lane.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](https://github.com/wotex-project/wotex/blob/main/CONTRIBUTING.md) before
widening an operation, port, or lifecycle contract.

## License

Wotex Runtime is released under Apache-2.0. See [LICENSE](LICENSE).
