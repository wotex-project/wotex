# Builds and test lanes

How to build the native Matter hosts, what the package gate checks, and which tests need
Docker or a built SDK.

## Package gate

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

## Native and software lanes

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

An advisory against a pinned source fails both builds. Set
`WOTEX_ADVISORIES=warn` to print the findings and continue; CI does. The
manifest then records the findings, and a later build without the variable
refuses the workspace. A failed advisory lookup fails either way.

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

## Bridge model and native bridge tests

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
normal and sanitizer builds. The [live bridge checks](provenance/authenticated-bridge-2026-12.md)
exercise Port startup and authenticated dispatch with the installed consumer.

The internal output owner retains sixteen bounded request frames and four
reserved controls, including an active write. Its explicitly started writer
never performs I/O in an SDK callback; closure, cancellation and idle or blocked
consumer loss close shared custody without an SDK lock. Host and installed-provider
pipe tests verify capacity, control ordering, copied bytes and cleanup in both
builds.

A separate native request codec and `Wotex.Matter.Bridge.Wire` preserve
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

## Bridge host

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
local health probe checks the controller after idle bridge loss.

Controller signing keys persist in the SDK operational
keystore; a challenge verified against the NOC refuses absent or mismatched
stored signing keys before readiness. The explicit Linux cohort checks
that BEAM and the live Port child share the Linux time namespace and
sample `CLOCK_MONOTONIC` directly with a rate ratio of one. This qualifies
only that runtime, kernel and clock source. An installed Matter.js client
read both endpoints, subscribed to the light and checked an approved On,
a refused Off and an approved Off after subscription closure. These checks
leave physical devices, household controllers and certification unqualified.

## Single native checks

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
[executable evidence](provenance/executable-evidence.md).

The native input owner services report acknowledgements, cancellation and health
while an SDK interaction, subscription or commissioning operation waits. It uses
one bounded nonblocking parser and retains the operation deadline across control dispatch. Close interrupts the wait,
suppresses its late reply and releases SDK contexts before destroying the
controller. The software tests exercise this behavior with pending reads,
subscriptions and commissioning windows.

## Contract corpus

The cases come from the
[standalone client contract](specs/WMA.06-standalone-client-and-preservation.md).
The [concrete corpus](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/priv/fixtures/contract-v1.json) is fully executed:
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
