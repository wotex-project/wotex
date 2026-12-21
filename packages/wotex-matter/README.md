# Wotex Matter

**Consumer-neutral Matter interactions for W3C Web of Things consumers.**

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_matter.svg)](https://hex.pm/packages/wotex_matter)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_matter)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_matter.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/LICENSE)

[Installation](#installation) ·
[Implemented profile](#implemented-profile) ·
[Quick start](#quick-start) ·
[Wotex contract](#wotex-contract) ·
[Development](#development) ·
[Software contract](#software-implementation-contract)

---

## Installation

Wotex Matter 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).
Add it to your dependencies; Hex resolves `wotex` and
`wotex_runtime` from the package's own requirements:

```elixir
def deps do
  [
    {:wotex_matter, "~> 0.1"}
  ]
end
```

## Accepted native target

The accepted backend is a first-party persistent C++17 connectedhomeip
controller Port, with an owned durable authority/store, attestation, commissioning,
CASE interactions and subscriptions. P03 implements the controller owner,
durable authority, production attestation verifier and framed Port. P04 adds
finite reads, event reads, writes and invokes through the generated SDK bindings.
P05 adds attribute/event subscriptions, bounded report credit, monitored
receivers and callback-safe cancellation. P06 adds explicitly selected,
bounded recovery with observable continuity loss. P07 adds explicit filtered
on-network commissioning, final CASE confirmation, generated enhanced-window
onboarding material and typed operational ACL values.
The earlier Python factory adapter is removed; runtime controllers use the
first-party native host.

[WMA.08](../../docs/packages/wotex-matter/specs/WMA.08-native-backend.md) fixes source/build pins, typed IPC,
flow control and native ownership. The explicit
[native and software lanes](#native-and-software-lanes) build the controller
and the pinned SDK example peers. The lighting, thermostat and bridge ExUnit
workflows have passed in both Linux BEAM lanes; their exact cohorts are
recorded in
[executable evidence](../../docs/packages/wotex-matter/provenance/executable-evidence.md).
Upstream SDK Python is used only while generating and building native SDK
sources.

## Implemented profile

The implemented package provides fabric-scoped concrete and batch-read paths,
bounded TLV, typed attribute/event reports, a finite descriptor registry, a
bounded endpoint-catalogue value, a validated `Client` behaviour, a first-party
native SDK controller, compatibility callbacks and WoT Form/Runtime
mapping. TLV preserves tags, explicit scalar widths, null and containers while
bounding bytes, nodes and nesting. `read_paths/3` preserves ordered per-path
successes and errors from a selected client. The `Native` client executes the
pinned SDK through an explicitly built C++ host. Its one-shot mode opens an
existing controller store for each concrete read, write or invoke. No Python
runtime or native SDK binary is bundled. The packaged first-party controller
source is built explicitly outside the Hex archive.

The packaged native source includes the P02 `PersistentStorageDelegate`: it
creates or opens an explicitly identified controller store, holds an exclusive
lock, validates bounded versioned state, and commits each opaque SDK value by a
same-directory fsynced rename. P03 connects that store to one first-party
`DeviceCommissioner`, generates or reopens the controller root and Identity
Protection Key with SDK crypto, loads an explicit Product Attestation Authority
trust directory, and runs controller setup and shutdown through a direct BEAM
Port. P04 uses that controller for bounded Interaction Model operations and
Descriptor discovery. P05 uses a subscription `ReadClient` for concrete
attribute/event paths, retains revised intervals and report identity, bounds
native/BEAM delivery, and retires callbacks on cancel, receiver death or
overflow. P06 uses SDK automatic resubscription only when requested, limits a
recovery window to five attempts and 60 seconds, advances delivery generation,
and reports that continuity was lost before a fresh initial snapshot. P07 uses
exact long-discriminator discovery, SDK pairing and final commissioning
callbacks, then requires a CASE probe before success. Enhanced windows use
SDK-generated PIN and salt; returned onboarding material has redacted Inspect.
AccessControl ACL values are typed and exclude PASE as operational authority.
P08 maps controller-profile Property, Action and Event operations to those typed
services. Runtime streams use an explicitly started private relay, retain
DataVersion and Event identity, terminate on session loss, and cancel through
the session and subscription that established the stream. Loading the library
starts no process or native executable. P08a adds pure one-shot and controller
Runtime profile factories, classified failures, pre-acquisition selector/input
validation, and public ConsumedThing coverage for values, deadlines, result
identity, retries, credentials and stream cleanup. P09 executes the pinned
software-peer execution of P07's interop scenarios and the complete controller
workflow. The software acceptance inventory identifies the controller
and server cases separately.

### Exposing Things through a bridge

Choose the server role explicitly. The
[bridge profile](../../docs/packages/wotex-matter/plans/exposed-bridge-profile.md)
covers an On/Off Light and a Temperature Sensor. Start one
`Wotex.Matter.Bridge.Connection` per generation with a consumer-owned
process, a pinned bridge host, a private bootstrap configuration, qualified
clocks, an authorization policy and exact ExposedThing routes. Give the
bridge and each controller distinct stores, credentials and network ports.
Keep the endpoint registry and its retired IDs across restarts.

Decide which Things may be exported before constructing routes. Exclude the
bridge's own advertised endpoints and reject any route through another
bridge that can return to this generation. For example, a consumer that
imports multiple bridges can keep an explicit list of permitted sources
and refuse a source with unknown or cyclic ancestry. Never turn a returned
report into an automatic Action. Check current fabric identity, principal,
operation and concrete path before dispatch. A reused numeric fabric ID
does not transfer approval.

Only the connection owner submits approved observations with
`Wotex.Matter.Bridge.Connection.observe/3`. Check the correlated receipt.
If the channel disappears after a mutation, keep its effect unknown.
Reopen the original stores explicitly and read current state before
deciding whether to authorize further work. Do not retry the lost command
or infer a physical effect from the new session.

## Quick start

```elixir
{:ok, path} = Wotex.Matter.Address.new(%{
  fabric_id: 1, node_id: 2, endpoint: 1, cluster: 6, member: 0
})
{:ok, bytes} = Wotex.Matter.TLV.encode([
  %{tag: {:context, 1}, type: :u8, value: 42}
])
{:ok, [%{tag: {:context, 1}, type: :u8, value: 42}]} = Wotex.Matter.TLV.decode(bytes)
{:ok, %{type: :i16, value: 2150}} =
  Wotex.Matter.Descriptor.to_element(
    :attribute,
    %{fabric_id: 1, node_id: 2, endpoint: 1, cluster: 0x0201, member: 0},
    :read,
    2150
  )

oneshot_profile = Wotex.Matter.profile()
{:ok, controller_profile} = Wotex.Matter.profile(:controller)
```

Use `client: Wotex.Matter.Native` with the explicit native controller options
below. Its C++ host owns SDK startup, secure fabric storage, attestation,
sessions and per-path status validation. See the [client contract](../../docs/packages/wotex-matter/specs/WMA.04-sdk-client.md).
Alternatively, supply a module implementing `Wotex.Matter.Client`; injected
contract tests alone do not establish SDK or device interoperability. Failed
writes/invokes retain unknown effect and are never retried by the library.

To open the P03 controller owner, build `wotex-matter-host` with the separate
native lane and pass its absolute path explicitly:

```elixir
{:ok, session} =
  Wotex.Matter.connect(
    client: Wotex.Matter.Native,
    executable: "/opt/wotex/bin/wotex-matter-host",
    executable_sha256: "<64 lowercase hexadecimal characters>",
    lifecycle: :persistent,
    storage_path: "/var/lib/example-matter/controller-1",
    storage_mode: :open_existing,
    authority: :stored,
    vendor_id: 0xFFF1,
    fabric_id: 1,
    controller_node_id: 2,
    paa_trust_store: "/etc/example-matter/paa"
  )

{:ok, %{"status" => "ready", "fabric_id" => 1}} =
  Wotex.Matter.Native.health(session.handle)

:ok = Wotex.Matter.disconnect(session)
```

To control the local UDP port, add `listen_port: 5701` to the connection
options, replacing 5701 with an available port reserved by your deployment.
Use a distinct port for each simultaneous controller and keep it outside the
system's ephemeral range to avoid conflicts with reusable UDP sockets.
Both lifecycles accept integers from 1 through 65535. Omit the option for
SDK allocation. It does not change peer addressing or controller storage.

Set `lifecycle: :oneshot` with `storage_mode: :open_existing` and `authority: :stored`
to obtain a passive native handle. Each concrete read, write or invoke opens
and closes its own controller within the operation budget. The named API retains
typed results. A Runtime `:oneshot` transport uses the same options and returns
schema values, the string `"written"` for writes, and nil for status-only commands.
Native `:controller` transports require `lifecycle: :persistent`. Both modes use
an explicitly built first-party executable and POSIX `/bin/kill` for owned-child
termination. The [one-shot evidence](../../docs/packages/wotex-matter/provenance/executable-evidence.md)
records actual peer checks on both required Linux toolchains.

Use `storage_mode: :create_new` with `authority: :generate_root` only for an
explicitly authorized new controller directory. P04 provides named operations
on the persistent controller:

```elixir
address = %{
  fabric_id: 1,
  node_id: 3,
  endpoint: 1,
  cluster: 0x0201,
  member: 0
}

{:ok, %Wotex.Matter.AttributeReport{}} =
  Wotex.Matter.read_attribute(session, address)

setpoint = %{address | member: 0x0012}
value = %{tag: :anonymous, type: :i16, value: 2000}

{:ok, %{status: 0}} =
  Wotex.Matter.write_attribute(session, setpoint, value,
    expected_data_version: 7,
    timed_request_timeout_ms: 500
  )
```

P05 subscriptions bind delivery to an explicit receiver and opaque handle:

```elixir
{:ok, subscription} = Wotex.Matter.subscribe(session, %{
  kind: :attribute,
  paths: [address],
  receiver: self(),
  min_interval_s: 1,
  max_interval_s: 60,
  max_queue_length: 1000,
  resubscribe: false
})

receive do
  {:wotex_matter, reference, {:ok, value, metadata}}
      when reference == subscription.reference ->
    {value, metadata}
end

:ok = Wotex.Matter.unsubscribe(session, subscription)
```

With `resubscribe: true`, the receiver first gets
`{:status, :resubscribing, %{continuity: :lost, generation: generation, attempt: attempt}}`.
A successful retry then sends `{:status, :resubscribed, %{continuity: :unknown, ...}}`
before the new initial snapshot. The original opaque handle remains valid for
cancellation. Recovery does not claim event replay or gap-free continuity.

Commissioning and enhanced-window creation are explicit operations on the same
owned controller. The setup PIN is required only for initial on-network
commissioning; window PIN and salt are generated by the SDK:

```elixir
{:ok, %{case: :established}} =
  Wotex.Matter.commission_on_network(session, %{
    node_id: 3,
    setup_pin: setup_pin,
    discriminator: 3840,
    timeout: 60_000
  })

{:ok, %Wotex.Matter.OnboardingMaterial{} = material} =
  Wotex.Matter.open_commissioning_window(session, %{
    node_id: 3,
    timeout_s: 300,
    iteration_count: 1_000,
    discriminator: 1234
  })
```

Treat `material.setup_pin`, `material.manual_code` and `material.qr_code` as
secrets. Commissioning failures retain the numeric SDK status and report an
unknown effect once fabric mutation may have started. The library never resets
the peer, removes its fabric or retries commissioning automatically.

The SDK adapter forwards explicit `timed_request_timeout_ms` for writes/invokes.
Full device qualification needs further integration.
The current `member` field enforces
width and excludes the wildcard; the driver must validate attribute/command
semantics against its pinned data model. No CSA certification is claimed.

## Wotex contract

This is an ordinary Mix library, with no Application callback or implicit runtime
work on dependency load. The consumer supplies credentials, routing policy and
supervision. Telemetry uses `[:wotex, :matter, :request, :stop]`, with bounded status
metadata and duration in native monotonic units; no credentials or values.
Errors are structured and credential-free. Unknown Form extension terms survive
mapping. These development APIs are not yet stable or certified.

The compatibility callbacks are `capabilities/0`, `connect/1`, `send/2`,
`receive/2`, `disconnect/1`, `health_check/1`, `subscribe/2`, `unsubscribe/2`.
`send/2` returns the correlated operation result synchronously. No separate
receive queue is fabricated. Clients without optional subscription callbacks
fail explicitly. Callback names alone do not establish consumer behavioral parity.
Compatibility requires concrete differential scenarios and independently observed
software interactions for each advertised operation.

See [implemented profile](../../docs/packages/wotex-matter/specs/WMA.03-implemented-profile.md),
[primary sources](../../docs/packages/wotex-matter/provenance/primary-sources.md) and
[executable evidence](../../docs/packages/wotex-matter/provenance/executable-evidence.md).

## Development

Run commands from the repository root; the
[contributing guide](https://github.com/wotex-project/wotex/blob/main/CONTRIBUTING.md)
describes the workflow and validation tiers.

```console
mix pkg wotex-matter test test/wotex/matter/tlv_test.exs  # one test file
mix check.fast --package wotex-matter                     # compile, format, Credo, tests
mix pkg wotex-matter check --no-retry                     # full gate
mix native.lint --package wotex-matter                    # clang-format on changed C/C++ lines
mix native.test --package wotex-matter                    # native tests
```

The full gate also checks the first-party C and C++ code: clang-format on the
changed lines, clang-tidy and the native tests, built in a cached workspace
outside the repository; see [Native code](https://github.com/wotex-project/wotex/blob/main/docs/guides/development.md#native-code).
The SDK-bound sources are built, tested and analysed in Docker, in the
image the SDK build uses.

The full gate is the same as `WOTEX_PATH_DEPS=1 mix check --no-retry` inside
`packages/wotex-matter`. It compiles with warnings as errors, checks the lock
and unused dependencies, formatting, `mix deps.audit` and `mix hex.audit`,
Credo, Doctor, `mix docs --warnings-as-errors` (in the `docs` environment),
tests with the 95% coverage floor (`mix coveralls`), Dialyzer and
`git diff --check`, then runs `bin/check_archive.exs` and
`bin/check_application_free.exs`. The archive check builds the exact
`wotex_matter` archive with its Hex dependency identities, verifies that it
ships the native sources, fixtures and software-case inventory but no
documentation, governance or development files, and compiles the extracted
package out of tree. The second check proves that the package defines no
Application callback.

The archive check also installs `wotex`, `wotex_runtime` and `wotex_matter`
into a new Mix project. It checks where their modules compiled and loaded,
then exercises the public bridge with synthetic requests. The cases cover
endpoint restoration, policy and handler order, result capacity, original
deadlines, generation isolation and observation receipts. They use no SDK,
network device or controller. The package check builds the three archives
from the declared dependency paths with sibling selection unset. To check
an existing set, supply all three trusted absolute paths and lowercase
SHA-256 digests in this order.

```sh
mix pkg wotex-matter run --no-start bin/check_archive.exs \
  --archive "$MATTER" --sha256 "$MATTER_SHA256" \
  --runtime-archive "$RUNTIME" --runtime-sha256 "$RUNTIME_SHA256" \
  --core-archive "$CORE" --core-sha256 "$CORE_SHA256"
```

The Matter member set and bytes must match this checkout. The paired
sibling packages are identified by their supplied pins. Run
`mix pkg wotex-matter test bin/archive_members_test.exs --no-start`
to check refusal of mismatched or damaged inputs.

The ordinary test run needs only a POSIX system (`/bin/sh`, `/bin/kill`); it
builds no native code and needs no SDK or Docker. Tests tagged `interop`,
`software` or `hardware` are excluded; they need the software fixture and fail
if selected without it. P08 (`test/wotex/matter/runtime_stream_test.exs`) and
P08a (`test/wotex/matter/runtime_integration_test.exs`) run in this ordinary
suite. P08 exercises typed controller results, capability-backed Runtime
frames, terminal cleanup, original-route cancellation and the explicit read
health probe. P08a executes the checked-in Wotex integration corpus through
public TD, ConsumedThing, Context, Result, Subscription and Retry APIs, plus
negative selection and resource-ownership cases. Neither adds a native build
surface.

### Native and software lanes

Native builds, the software-peer profile and the per-packet native checks run
only when invoked explicitly; none belongs to the gate or to a bounded change.
They need Docker able to run `linux/amd64` containers, `git`, `curl`, `tar` and
`kill` on the host, and network access for the pinned connectedhomeip sources
and OSV advisory queries. Every build runs inside a pinned Linux x86_64 image.

The workspace tasks take one disposable absolute directory outside
`packages/wotex-matter`, without `.` or `..` segments. It must be empty or hold
a matching `workspace-manifest.json`; a `<workspace>.lock` directory beside it
serialises use.

```console
mix wotex.native.build --package wotex-matter --workspace /absolute/disposable/dir
mix pkg wotex-matter wotex.native.build --workspace /absolute/disposable/dir
mix pkg wotex-matter wotex.software.build --workspace /absolute/disposable/dir
mix pkg wotex-matter wotex.software.run --workspace /absolute/disposable/dir
```

The first two lines are equivalent. The native build verifies the pinned
source archives and native advisories, builds the normal and sanitizer
`wotex-matter-host` controllers, runs the native unit tests and records a
content-bound build manifest. The software build uses the same argument
contract and adds the pinned lighting, all-clusters and bridge executables. The
all-clusters and bridge peers include small test-only named-pipe controls for
temperature/null and reachability inputs; the build verifies their exact
upstream source hashes and records the extension and patched-source hashes.
Reuse requires matching source, artifacts and logs; a native-only workspace
needs a fresh workspace for a software build.

The run verifies that build and executes the required suite
(`mix test --include interop --include software --exclude hardware` with
`WOTEX_REQUIRE_SOFTWARE=1`) in separate current (Elixir 1.20.2/OTP 29.0.4) and
minimum sanitizer (Elixir 1.18.4/OTP 27.3.4.15) BEAM containers with owned
fixture state, networks and cleanup. Under `mix pkg` it mounts
`packages/wotex` and `packages/wotex-runtime` and records the path-dependency
mode. Passing command tests alone does not establish P09 acceptance. The
accepted profile has complete two-lane peer, stress, resource-census and matrix
receipts plus clean-source coverage, documentation, package-content and
out-of-tree archive-compilation evidence; exact receipts are recorded in
executable evidence. The fully qualified task names are
`wotex.matter.native.build`, `wotex.matter.software.build` and
`wotex.matter.software.run`.

The separate WMA.09 bridge model can be reproduced from explicit verified SDK
and tool directories into a new output directory:

```console
mix pkg wotex-matter wotex.matter.bridge.model --sdk /absolute/sdk --tools /absolute/tools --workspace /absolute/new-output
```

This task checks the selected source/tool inputs and all seven generated model
artifact digests in the pinned container with networking disabled. It generates
bindings for the bridge target's required light/sensor clusters. The internal
native bridge store has a separate identity/format and persists SDK values,
stable endpoint identities and removal tombstones atomically. The native build
runs its crash/restart tests and actual SDK operational-keystore/certificate
binding test in normal and ASan/UBSan modes. A separate test target starts the
SDK server with explicitly injected resources, disables the generation-only
endpoint and verifies shutdown, identity/credential refusal and fatal
startup/store failures in both modes. Its endpoint tests restore sixteen
light/sensor children with stable endpoint identity, exact cluster metadata,
approved observations, nullable temperature bounds and fabric-scoped group
cleanup. Restored labels and capabilities require explicit consumer
configuration. The separate production process is described below.
Its handoff owner retains sixteen request contexts through delivery, expiry
and closure, with generation-scoped IDs and a 500 ms absolute deadline.
The SDK binding refuses startup with a closed or pending handoff and terminates
before shutdown cleanup if a context remains unconsumed. These custody tests
carry no authenticated request or consumer callback. The internal request
owner copies principal/path metadata and bounded command arguments, retains
actual SDK command handles and requires an explicit completion renderer.
Its tests cover payload limits, expiry, encoding failure and handle cleanup;
synthetic principal fixtures do not establish authenticated admission.
The scoped reply adapter uses captured principal context for delayed native
rendering, restricts replies to the original path and declared response IDs,
and preserves response-encoding failures. Its SDK Groups/Scenes tests inspect
fabric-scoped logical custody with explicit synthetic principal/key fixtures.
The installed provider wrapper preserves generated metadata/root operations,
routes live child operations to an explicit native receiver and forwards SDK
notifications. Its tests verify refused attributes, retained commands without
automatic Success, unchanged approved state and fatal lifecycle failures.
The internal threaded handoff owner uses an explicit elapsed-time clock and
releases its custody mutex during synchronous waits. Its installed-provider
read test holds the actual SDK stack lock while the input thread resolves or
closes custody, and verifies original-deadline timeout without extending it.
Internal result input accepts a separate six-field matter-bridge/result
frame of at most 512 bytes including LF, with exact generation and canonical
request-ID matching. Its bounded reader closes custody on lost, malformed or
cancelled input and wakes waits without an SDK lock. Host and installed-provider
real-pipe tests cover fragmentation, stale IDs, expiry, EOF and cancellation in
normal and sanitizer builds. The [live bridge checks](../../docs/packages/wotex-matter/provenance/authenticated-bridge-2026-12.md)
exercise Port startup and authenticated dispatch with the installed consumer.
The internal output owner retains sixteen bounded request frames and four
reserved controls, including an active write. Its explicitly started writer
never performs I/O in an SDK callback; closure, cancellation and idle or blocked
consumer loss close shared custody without an SDK lock. Host and installed-provider
pipe tests verify capacity, control ordering, copied bytes and cleanup in both
builds. A separate native request codec and `Wotex.Matter.Bridge.Wire` preserve
the original fabric snapshot, complete principal, opaque Thing identity, path,
flags and owned finite write or invoke payload. Its strict decoder requires the
expected generation and one complete LF-delimited frame; result encoding matches
the native six-field result protocol. Cross-language tests execute both directions
and native allocation refusal in normal and sanitizer builds. Decoded requests
are inert; their deadline belongs to the native clock.
`Wotex.Matter.Bridge.ClockProjection` conservatively projects that deadline from
explicit probe samples and a caller-qualified elapsed-time ratio; it does not
qualify host clocks or authenticate probes. `Wotex.Matter.Bridge.Consumer` is an
explicitly started, bounded execution owner with required consumer policy,
exact ExposedThing routes and explicit input/result mapping. Policy precedes
public Runtime dispatch, every stage shares the original deadline, and sixteen
slots include results until receiver collection. Receiver/owner/supervisor loss
and expiry reap owned tasks without retry. The Port owner preserves
request order, monitors the execution owner and closes native custody on loss. The production entry and live cohort separately qualify the selected
bootstrap, authenticated admission and approved-observation paths.
`Wotex.Matter.Bridge.ClockProbe` supplies bounded, generation/ID-correlated
clock controls. Native input samples the same serialized clock and writes
through reserved control capacity without consuming request credit or acquiring
the SDK stack lock. The separate SDK case exercises this exchange while a read
waits for its result; paired codec tests preserve both wire directions. An
exchange does not qualify host clocks or authenticate a native process.
`Wotex.Matter.Bridge.Connection` starts an explicitly selected immutable
executable with a checked SHA-256 and cleared inherited environment. Required
options include the owner, arguments, clock, qualified minimum rate, policy,
routes and handshake timeout. Its generation binds exact pinned ready/closed
receipts, clock probes and sixteen ordered pending requests. It owns private
consumer execution, collects each result once and closes on pipe pressure,
protocol failure or owner/native/consumer loss. Owner-only close joins worker
cleanup, the correlated receipt, zero native exit and Port release. Real-pipe
tests exercise this coordinator with scripted hosts. The separate production
SDK executable owns native startup and approved-observation application. The
live cohort qualifies selected authenticated BEAM/SDK requests and its OS-clock
source; other workflows and clock/deployment cohorts remain open.
Internal write admission owns the four finite writable attribute values and
their callback metadata, preserving SDK type/range errors and shared request
credit through expiry or closure. SDK decoder tests cover this admission in
normal and sanitizer builds; it does not apply values or authorize execution.
Retained invokes require a guard for the current fabric realm, live command
metadata and SDK ACL before admission and completed rendering. Direct SDK tests
cover revocation, credential update/rollback, fabric-index reuse and endpoint
retirement; supplied callback principals remain synthetic test fixtures.
The live checks below exercise commissioning, authenticated dispatch and
subscription reports with a separately built SDK controller. The independent
Matter.js check covers a smaller set of interactions.

The explicit native build also produces `wotex-matter-bridge-host` in each
bridge build's `obj/examples/wotex-matter-host/bin/` directory. Its manifest's
`host` entry records the executable path, SHA-256, fixture SHA-256 and executed
cases. Consumers select the immutable executable/digest explicitly and pass
`["--configuration", "/absolute/private/configuration"]` as connection arguments.
The private JSON configuration uses `wotex.matter.bridge-bootstrap@1` and must
supply all identity, store, interface, commissioning and credential inputs.
There is no default configuration or credential generation. The process uses
stdin/stdout for bridge controls, requests/results and approved observations;
its startup budget is five seconds and joined cleanup retains one second.
SIGINT/SIGTERM cancel the generation. Diagnostics contain only fixed failure
lines. The executable joins the configured driver, guarded consumer receiver
and finite native renderer; it grants no consumer policy. Its black-box tests
execute the actual binary with explicit development material and real pipes.
The software lane joins the public BEAM connection to actual commissioning,
CASE requests, consumer policy/ExposedThing dispatch, approved observations and
subscription reports. An independently built pinned SDK `chip-tool` exercises
the four writable child attributes. The shared-SDK checks cover consumer
denial, SDK ACL refusal before dispatch, original expiry, process loss,
stored fabric and endpoint reuse, the 22 selected commands, two fabrics,
conflicting writes and subscription cancellation. A fresh authenticated
read checks stored authority after an interrupted command. A separate
local health probe checks the controller after idle bridge loss. Controller signing keys persist in the SDK operational
keystore; a challenge verified against the NOC refuses absent or mismatched
stored signing keys before readiness. The explicit Linux cohort checks
that BEAM and the live Port child share the Linux time namespace and
sample `CLOCK_MONOTONIC` directly with a rate ratio of one. This qualifies
only that runtime, kernel and clock source. An installed Matter.js client
read both endpoints, subscribed to the light and checked an approved On,
a refused Off and an approved Off after subscription closure. These checks
leave physical devices, household controllers and certification unqualified.

The per-packet native checks create their own temporary work directory, run in
Docker and resolve sources from `packages/wotex-matter`:

```console
(cd packages/wotex-matter && elixir bin/check_p01_native.exs)
(cd packages/wotex-matter && elixir bin/check_p02_native.exs)
mix pkg wotex-matter run bin/check_p03_native.exs
mix pkg wotex-matter run bin/check_p07_native.exs
mix pkg wotex-matter run bin/check_p02_advisories.exs
mix pkg wotex-matter run bin/check_p03_advisories.exs
```

`check_p01_native.exs` compiles and tests the P01 descriptor/value unit on the
pinned Linux x86_64 reference toolchain with and without AddressSanitizer and
UndefinedBehaviorSanitizer. `check_p02_native.exs` verifies the pinned SDK
source and gitlink inputs, then exercises the durable store under the same
normal and sanitizer toolchains, including lock and crash-boundary behavior.
`check_p03_native.exs` rebuilds the first-party controller from the exact SDK,
gitlink, generator and tool inputs, then runs normal and sanitizer lifecycle,
failure, load and cleanup checks. `check_p04_native.exs` through
`check_p07_native.exs` run the same lane for later packets: P04 adds the
generated cluster bindings, Interaction Model implementation and focused
interaction tests; P05 the SDK subscription owner with lifecycle, credit,
identity and retirement tests; P06 bounded opt-in subscription recovery and
delivery-generation tests; P07 filtered commissioning, the final CASE probe,
enhanced windows and typed ACL paths. The separately selected P07 interop test
requires a real fixture file; the P09 runner builds and executes that fixture.
The two advisory scripts are live OSV queries against the exact P02 and P03
source revisions. They are release checks, not substitutes for the
content-pinned native lanes.

The native corpus runs all 17 cases in both BEAM toolchains. Its process-flow
cases suspend the actual connection, stream owner or receiver while a separate
test executable sends 10000 callbacks derived from an SDK report through
production report credits and delivery. The 128-byte input denotes the encoded JSON value;
callback counts, queue reservations, terminal delivery and cleanup are measured.
The ordinary native executable contains no process-flow instrumentation. Exact
results and the software-profile acceptance receipts are recorded in
[executable evidence](../../docs/packages/wotex-matter/provenance/executable-evidence.md).

The native input owner services report acknowledgements, cancellation and health
while an SDK interaction, subscription or commissioning operation waits. It uses
one bounded nonblocking parser and retains the operation deadline across control dispatch. Close interrupts the wait,
suppresses its late reply and releases SDK contexts before destroying the
controller. The software tests exercise this behavior with pending reads,
subscriptions and commissioning windows.

## Software implementation contract

The [ordered implementation sequence](../../docs/packages/wotex-matter/plans/software-implementation.md)
and [specifications](https://github.com/wotex-project/wotex/tree/main/docs/packages/wotex-matter/specs) define the implemented software
profile with exact behavior, limits, failure transitions and acceptance scenarios.
Required software peers are separate from physical-device tests.

The [standalone client contract](../../docs/packages/wotex-matter/specs/WMA.06-standalone-client-and-preservation.md)
defines the supplied backend, exact native APIs and end-to-end workflows.
Its [concrete corpus](priv/fixtures/contract-v1.json) is fully executed:
the P01 pure cases run in the default suite, the WMA-F07 controller lifecycle
cases run in the P03 native lane, WMA-F11 runs with P04, and the WMA-F08
delivery/cancellation projection runs with P05. WMA-F09 default terminal loss and
the explicit recovery transition run with P06. P07 executes local admission,
native protocol, generated-window and ACL schema behavior and compiles the
production SDK controller path. P09 passes the complete two-lane run of real
good/bad PIN, failed-attestation, expired-window and ACL-denial fixtures together
with interaction, subscription, stress and resource evidence. P08 executes the WMA-V11 typed
transport and Runtime-stream ownership boundary directly. P08a executes the
public ConsumedThing profiles, all WMA-I-F01–F08 cases, the error/retry table,
deadline/credential rejection, malformed result handling and Runtime-owned
stream cleanup. Scenario tables and an unselected interop test alone are not
executable acceptance evidence.

The [specification catalogue](../../docs/packages/wotex-matter/specs/catalogue.yaml) distinguishes implemented
profiles and their evidence. The [Wotex integration contract](../../docs/packages/wotex-matter/specs/WMA.07-wotex-integration.md)
defines explicit Runtime profiles, route/value/error boundaries and real
ConsumedThing acceptance tests. The P08a boundary, pinned software-peer matrix
and isolated immutable-source package checks are executed.

## License

Wotex Matter is released under Apache-2.0. See
[LICENSE](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/LICENSE) and
[NOTICE](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/NOTICE).
