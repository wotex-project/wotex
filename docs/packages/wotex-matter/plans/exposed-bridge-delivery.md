# Exposed bridge delivery plan

Version: 1.42.1. This plan covers the WMA.09 server target. The controller
contract remains separate. The catalogue records execution status.

The pure endpoint registry now allocates monotonically, tombstones removed
endpoints, validates restart snapshots and fails on exhaustion. Its tests
simulate 256 identities, exhaust the entire range and reject incomplete,
improper, duplicate, rewound or overlapping histories. The benchmark
measures only BEAM-side custody. The native bridge
store persists SDK values and endpoint custody together with a separate
immutable bridge/model identity. An internal SDK server binding owns startup
and shutdown resources. Bounded BEAM consumer execution and explicit BEAM
process coordination and the production SDK process host are implemented;
the live software cohort below joins authenticated requests to consumer execution.
Wider independent-controller and installed-host qualification remain open.
The internal native process coordinator joins bounded open/ready controls,
separate result/clock input, reserved output, original startup time and one
cleanup deadline through an explicit SDK composition port. Its real-pipe
fixture covers twenty-five case families, including independent processes,
pre-ready input, consumer loss and watchdog termination with custody locked.
Input loss and explicit close arm the cleanup deadline before custody can block;
input retirement and later cleanup stages preserve that same deadline.
An internal SDK process driver now owns explicit private loading, SDK memory,
configured resources and receiver attachment before event-loop startup. It joins
the loop and retires resources, providers and private owners before memory
shutdown. Its required receiver port owns partial-attachment cleanup and context
draining under the SDK stack lock; input notifications remain bounded and take
no SDK lock. Sixteen guarded real-pipe cases cover fresh/reopened stores, valid
ready/probe/close, pending and resolved custody, missing private input, interface
and attachment refusal, cancellation, pipe loss, stale generation and fatal
cleanup refusal. The lifecycle receiver fixture refuses child operations and supplies no
authenticated consumer execution. The separate production entry below assembles
the guarded receiver and renderer; the live cohort qualifies selected authenticated requests.
The internal SDK driver separately owns approved-observation
input and application, with sixty-four receipt reservations retained through
complete output transmission. A joined worker acquires SDK custody outside the
input reader, preserving result/probe service while the SDK lock is held.
The [SDK process-driver record](../provenance/bridge-sdk-process-2026-10.md)
binds the sixteen ordinary/sanitizer SDK cases, portable coordinator regressions,
source/binary identities and qualification limits.
The [process coordination record](../provenance/bridge-process-2026-10.md)
binds its exact inputs, normal/sanitizer results on macOS and Linux ARM64,
package/archive checks and qualification limits.
The [finite software profile](exposed-bridge-profile.md) pins the source,
Matter 1.6 data model, root/aggregator layout, both bridged Device Types,
mandatory light/sensor clusters, generated model artifacts, build options,
handoff limits, test-attestation inputs and independent controller peer source.
Reproducible model generation and native store custody are implemented.
The native build exercises the server and dynamic endpoint bindings separately
from the controller. The live cohort separately exercises native-to-consumer handoff and peer receipts.

## Scope

A controller interacting with an upstream bridge example is not itself a bridge server. Keep the new server role in a separately owned native process/store profile. Reuse pure path/TLV/descriptor values only where the role semantics match. The current controller SDK pin is a starting reference, not automatic qualification of the server build or new device types.

## 1. Close the server profile before coding

Select the exact connectedhomeip source, Matter specification and Device Type/cluster revisions. Document which bridge root/aggregator/bridged-node constructs and interaction operations are included. List unsupported types and optional features. Generated cluster data, build options, credentials and test peers are part of the profile identity.

The selected consumer handoff is bounded to 500 ms, with sixteen pending
requests and sixty-four approved observations. Five fabrics and fifteen
subscriptions are bounded, with three per fabric. Production credentials have
no sample-provider fallback; the selected SDK test attestation belongs to a
separate test build. No production or certification claim follows from model
generation or sample credentials working. Implement and verify these limits
at the native receiver before accepting server execution.

## 2. Stable endpoint custody

Allocate durable endpoint identities for consumer-owned Thing identities. Persist the mapping with the server store, retain removal tombstones and define exhaustion behavior. Restart must not bind an existing controller's endpoint to a different Thing. Restore includes fabric and endpoint-store compatibility; it is not just re-enumerating devices into arbitrary numeric slots.

Map reachable/unknown/unavailable explicitly. One reachable bridge does not make each child reachable. A consumer supplies capabilities and state; the native server cannot infer the truth of a physical effect from an accepted callback.

The public BEAM registry uses explicit version 1 snapshots. Check the
number of active and retired records against the number issued before
building the two indexes. A missing record must stop restoration. Preserve
each active binding, allocate a new ID when a removed Thing returns and
refuse further allocation at exhaustion. A complete old snapshot still
requires a consumer freshness check.

Exercise the public bridge API from three extracted packages in a fresh
Mix project. Verify the archive identities, compiled paths and passive
loading before restoring endpoints or accepting synthetic input. Confirm
policy, input, handler and result order for a light and temperature sensor.
Exercise denial on another fabric and on a retired endpoint, all sixteen
result slots, generation isolation, original deadline expiry with a blocked
handler and explicit observation receipts. These are BEAM consumer checks.
The [installed BEAM record](../provenance/installed-bridge-2026-12.md)
covers these six cases on three toolchains and two sets of pinned archives.
Native installation and independent controller qualification remain separate.

In the consumer tests, let a write handler finish and pause the final
clock sample past the VM deadline. Hold the supplied clock fixed. Require
one unknown result, no repeat dispatch and a usable slot for the next ID.

The internal `wotex::matter::BridgeStorage` implements native custody. Its
`wotex.matter.bridge-store` version 1 format contains immutable opaque bridge
identity, model SHA-256, vendor/product IDs, active Thing/endpoint/Device Type
records, a monotonic next-endpoint counter and SDK key/value data. Every
inactive ID below the counter is retired; tombstone storage does not grow with
removal history. Opaque Thing identities retain arbitrary bytes, with a
256-byte bound. Sixteen live endpoints and IDs 3 through 65534 are enforced.
Changing a live Thing's Device Type is refused.

The bridge and controller formats reject each other. They share the existing
owner-only directory, nonblocking exclusive lock and temporary-file/intent,
fsync/rename commit mechanism without changing controller serialization.
Bridge mutations publish their output only after that commit succeeds. An
ambiguous crash refuses reopening; a durable crash retains SDK values and the
endpoint mapping. A failed write poisons both SDK and endpoint access. The
server binding terminates its process on that failure before SDK caches can
continue serving. This format is local persistence, not an authenticated
backup/import protocol or a transaction spanning several SDK storage calls.

[`bridge_storage_test.cpp`](../../../../packages/wotex-matter/test/native/bridge_storage_test.cpp)
exercises role/identity mismatch, locking, private modes, opaque identities,
restart/remove/re-add, Device Type refusal, capacity, exhaustion, malformed
state, poisoning and all eight allocation/removal commit cutpoints.
[`sdk_bridge_storage_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_storage_test.cpp)
binds the actual pinned SDK operational keystore and certificate store,
generates an ephemeral test CA and operational key, verifies signatures and
certificates across reopen, discards uncommitted keys and preserves endpoint
custody after SDK fabric-key/certificate removal. The explicit native build
runs this executable in normal and ASan/UBSan modes; it starts neither the
server nor controller singleton. These store tests do not establish server
commissioning, ACL admission or interaction behavior.

The internal
[`SdkBridgeServerBinding`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_server.hpp)
injects the bridge store, operational keystore/certificate store, group and
session providers, ACL storage, report scheduler, generated model, explicit
Ethernet driver, interface and port into the SDK server. The process owner
initializes memory/platform and credentials and serializes startup/shutdown
under the SDK stack lock. Normal shutdown stops the event loop, shuts down
the server and fabric table, and retires model/persistence references. Partial
SDK initialization or destruction without serialized shutdown exits with 70;
a poisoned store exits with 74 before returning to cached SDK service.
The future native Port owner must reap and classify these exits.

The internal
[`SdkBridgeCredentials`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_credentials.hpp)
owns explicitly supplied DAC/PAI/declaration bytes, a matching P-256 key,
immutable commissioning inputs and the derived PASE verifier. It validates
certificate format and VID/PID, signs and verifies a key-possession challenge,
refuses missing or excessive inputs and clears retained secrets on retirement.
It installs no provider and selects no example credentials or salt. Caller
inputs remain caller-owned. PAA trust and declaration validity are separate
provisioning obligations; this owner establishes neither certification nor
peer interoperability.

[`sdk_bridge_credentials_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_credentials_test.cpp)
uses explicit pinned SDK development material only in the separate test target.
Its credential case covers format/identity/key refusal, an imported matching
public key with an unrelated private key, commissioning bounds, immutable
getters/setters, derived verifier/signature checks, owned input copies and
retired-provider refusal with unchanged outputs. SDK server lifecycle cases
install this owner explicitly instead of installing the example provider.
The production bootstrap and private loader are separately assembled; the live
cohort qualifies selected authenticated consumer requests.

The internal
[`BridgePrivateFile`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_private_file.hpp)
owns a bounded private regular-file snapshot, refuses symlink traversal,
incorrect UID/mode/link custody and observed read-time changes, and clears its
exact byte allocation before release. The
[`BridgeCommissioningInput`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_commissioning_input.hpp)
copies and clears the explicit binary PIN/salt record without selecting defaults
or installing a provider. Structural decoding leaves SDK PIN validation to the
credential owner. Neither primitive establishes filesystem immutability or
starts a server. The consumer owns original disk material and other copies.

[`bridge_private_file_test.cpp`](../../../../packages/wotex-matter/test/native/bridge_private_file_test.cpp)
covers binary ownership, path/UID/mode/link/type refusal, byte bounds, real
allocation failures and wipe before deallocation.
[`bridge_private_file_fault_test.cpp`](../../../../packages/wotex-matter/test/native/bridge_private_file_fault_test.cpp)
uses Linux-only linker interposition for actual short/interrupted reads, errors,
early EOF, extension/truncation, same-size rewrites, permission changes and final
metadata failure, checking refusal, prior-owner preservation and temporary
buffer clearing. Production code exposes no fault hook.
[`bridge_commissioning_input_test.cpp`](../../../../packages/wotex-matter/test/native/bridge_commissioning_input_test.cpp)
covers the exact byte layout, truncation/excess, boundary values, independent
copies, structural-only PIN handling and cleared retirement. The owning CMake
native lane includes these tests; the production entry separately owns SDK bootstrap.

The internal
[`BridgeConfiguration`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_configuration.hpp)
decoder owns the exact bounded package bootstrap JSON values: pinned identity,
explicit public names/hardware, store mode/path, interface/service port, private
material paths, a closed or finite commissioning-window setting and zero to
sixteen finite device configurations. It preserves opaque identity bytes and
explicit null capability bounds. Refusal leaves the previous owner intact.
Decode performs no file access, provider installation or SDK startup. The
process host owns actual loading, network/window startup and cleanup.

[`bridge_configuration_test.cpp`](../../../../packages/wotex-matter/native/testing/bridge_configuration_test.cpp)
is a separate GN executable with its own allocator fault injection. It covers
all required fields, unknown/duplicate/nested input, UTF-8 and scalar types,
exact byte/numeric/device bounds, signed integer zero, node-label byte meaning
and every real allocation cutpoint before successful replacement. The native
build runs it normally and with ASan/UBSan/leak checks, verifies its exact fixed
output and records its binary digest. These decode tests establish no SDK
initialization, authenticated consumer execution or independent-peer result.

The internal
[`BridgeBootstrap`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_bootstrap.hpp)
loader snapshots one explicit private configuration and its five selected
material files, decodes the package layout and creates owned SDK credentials.
It clears temporary private input on success and failure, preserves the prior
owner on refusal and returns fixed classifications. The caller initializes SDK
memory and retires provider references before replacing or releasing an owner.
Loading installs no provider and starts no platform, store, network or server.

[`bridge_bootstrap_test.cpp`](../../../../packages/wotex-matter/native/testing/bridge_bootstrap_test.cpp)
is a separate guarded GN fixture using development material obtained through
pinned SDK APIs/symbols. It covers all six missing files, malformed input,
permission/PIN refusal, copied signing after original-file removal, preserved
DAC/commissioning providers, real C++ allocation cutpoints and private byte
clearing before deallocation. The separate
[`bridge_logging.cpp`](../../../../packages/wotex-matter/native/src/bridge_logging.cpp)
hook discards SDK log inputs without processing them; the fixture checks a
`%n` argument, a null format and exact fixed output. Normal and sanitizer builds
record their actual binary digests. These checks establish no SDK process host,
authenticated consumer execution or independent-peer result.

The internal
[`SdkBridgeBootstrap`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_sdk_bootstrap.hpp)
borrows loaded private material and explicitly owns configured SDK startup,
store-directory custody, providers, endpoints, one closed/finite commissioning
window and the event-loop lifetime. Its caller owns memory, immutable
configuration, receiver and request closure/drain. It refuses closed/busy custody,
invalid interfaces, unavailable stores and pre-platform allocation failure.
New-store startup durably allocates the explicit initial devices; reopen restores
the compatible existing mappings without allocating absent devices.
Partial startup and active destruction terminate with 70. Normal cleanup joins
the loop, stops discovery and releases allocated advertising records before
SDK memory shutdown, retires borrowed SDK references, restores the original process
directory and releases the store lock.

[`BridgeDeviceInfo`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_device_info.hpp)
uses the explicit VID/PID, public names and hardware identity, refuses absent
factory metadata and preserves outputs after retirement.
[`BridgeEthernet`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_ethernet.hpp)
samples only the selected externally configured interface and exposes a bounded
one-entry iterator. It performs no network discovery, configuration or retry.

[`sdk_bridge_bootstrap_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_bootstrap_test.cpp)
is a separate guarded GN fixture using the actual private loader and suppressed
SDK logging. Its fifteen normal/sanitizer cases cover configured light/sensor
metadata and durable IDs, root identity TLV reads, provider/interface boundaries,
event-loop work, closed/finite windows, actual
180-second expiry, reused/closed/busy refusal, unavailable/locked stores,
allocation refusal, exact/missing reopen mappings, directory/store-lock cleanup
and fatal omitted or unsafe cleanup. The advertising case allocates two
operational service records through the pinned SDK, then requires normal
teardown and process exit after SDK memory shutdown. It uses synthetic mDNS
identities and establishes no commissioning or authenticated peer result.
Receipts require exact fixed output and
record the actual binary digest.
Fatal cases establish refusal, not leak finalization or successful cleanup.
These checks establish no production SDK Port host, authenticated consumer
execution, actual clock-rate qualification or independent-peer result.

[`sdk_bridge_server_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_server_test.cpp)
is a separate test-only target using explicit SDK example attestation and
generated private onboarding material. Its eleven cases cover startup, real
event-loop work, normal/reopened-store shutdown, missing interface/port/DAC,
model/vendor/product mismatch, occupied-port startup failure, omitted shutdown
and SDK/allocation/removal storage failure. The native builder generates the
pinned model and runs every case in normal and ASan/UBSan builds. Endpoints 0
and 1 have the selected Root Node/Aggregator declarations; dummy endpoint 2
is disabled. This lifecycle target does not exercise a commissioning exchange,
authenticated request, consumer callback or independent peer.

The internal
[`SdkBridgeEndpointBinding`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_endpoints.hpp)
borrows that server's authoritative bridge store and serializes sixteen dynamic
children under the SDK stack lock. Durable endpoint identity does not depend
on the SDK slot chosen after restart. Restore validates the complete explicit
consumer configuration before registration. Add/remove commits identity first;
an incomplete SDK registration terminates the process. Child reachability,
On/Off state and nullable temperature measurements come from explicit approved
observations matching both Thing and endpoint identity. Measurements start
unavailable after restart. Temperature bounds remain fixed while registered.
The binding enumerates the finite Device Type/cluster/command metadata and
registers independent Bridged Device Basic Information servers. It does not
implement authenticated consumer command/write dispatch.

[`sdk_bridge_endpoints_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_endpoints_test.cpp)
adds five cases to the separate server target. Fresh/reopened hosts exercise
all sixteen children, exact clusters, revisions and command lists, Descriptor
PartsList, opaque identity, nullable and one-sided bounds, invalid observations,
remove/re-add without endpoint reuse and actual event-loop observations. Direct
SDK group seeding verifies fabric-scoped persistence and permanent removal;
it does not establish commissioned-fabric or ACL admission. Normal shutdown
retires every child registration while preserving group custody. Omitted
shutdown and failed add/remove commits verify the fatal owner paths. These
cases run in normal and ASan/UBSan builds through the native builder.

## 3. Request and report path

Inbound fabric/ACL admission precedes consumer authorization. Supply exact endpoint/cluster/operation, principal/fabric context, request identity and deadline to the consumer. A controller is not entitled to bypass the consumer's policy because commissioning succeeded.

The internal
[`BridgeConsumerHandoff`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_handoff.hpp)
owns sixteen slots, an explicit process generation, non-reused request IDs and
absolute deadlines bounded to 500 ms. It retains admission credit until the
native owner consumes a context, including after expiry. Clock regression,
foreign tickets, duplicate replies and consumer-forged timeout/closure outcomes
are refused. Delayed consumption cannot publish a staged result after expiry;
closure cannot publish a staged result or admit another request. Server shutdown
closes the handoff and terminates before SDK cleanup if any context is unconsumed.
This is request custody, not authenticated consumer dispatch or observation
authority.

[`bridge_handoff_test.cpp`](../../../../packages/wotex-matter/test/native/bridge_handoff_test.cpp)
exercises capacity, exact deadlines, all logical results, delayed delivery,
closure, generation mismatch, clock regression and request-counter exhaustion.
The separate SDK server target adds event-loop handoff, closed/pending startup
refusal and unconsumed-shutdown termination cases. The owner supplies explicit
test times; these cases do not exercise an authenticated Matter request or an
ExposedThing callback.

The internal
[`BridgeHandoffOwner`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_handoff_owner.hpp)
borrows custody and an explicit `BridgeHandoffClock`, sampling elapsed time
inside the same mutex that serializes custody calls. SDK context operations
run through a nonblocking serialized callback; borrowed custody cannot escape
it. A synchronous waiter releases that mutex while blocked, so input resolution
and closure require no SDK stack lock. Every wake rechecks the original absolute
deadline. Closure through SDK context cleanup also wakes waiters. The caller
closes admission, drains contexts and joins all users before destruction or
direct server shutdown accesses the borrowed custody. Destruction with pending
contexts terminates with 70. The owner does not schedule asynchronous SDK work
or grant consumer authorization.

[`bridge_handoff_owner_test.cpp`](../../../../packages/wotex-matter/test/native/bridge_handoff_owner_test.cpp)
tests concurrent sixteen-context admission, input resolution while a simulated
SDK lock is held, exact expiry, regressed clocks, foreign generations, closure
through both paths, spurious notifications and unconsumed destruction. The
separate server target's
[`sdk_bridge_wait_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_wait_test.cpp)
runs installed-provider reads under the actual SDK event-loop stack lock while
the input thread resolves or closes custody independently. Explicit completion
reads an already approved value; denial, absent-reply timeout and closure return
their corresponding statuses and release context credit. The native builder
runs the SDK case in normal and ASan/UBSan builds. Synthetic principals and
completion inputs establish waiting ownership, not authenticated admission,
consumer policy or ExposedThing dispatch.

The internal
[BridgeResultInput](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_input.hpp)
borrows threaded custody, its exact generation and a mandatory nonblocking
notification sink. Its scalar-only SAX decoder admits the six-field
matter-bridge/result frame specified by WMA.09, bounded to 512 bytes including
LF, without a JSON DOM. Decode failure preserves output. Staged duplicates and
consumed/unknown identities are ignored; late notification cannot extend the
original deadline or release context credit. Notifications run after custody
unlocks and may not acquire the SDK stack lock. An asynchronous SDK work owner
must coalesce late notifications within sixteen pending contexts.

Input retains a fixed partial frame. Its explicit descriptor reader enables
nonblocking reads temporarily, restores flags and polls with a caller-owned stop
flag every 50 ms. EOF, partial EOF, malformed/oversized input, failed
allocation/clock/notification, read failure and cancellation close custody and
wake waiters; SDK context drain remains the SDK owner's responsibility.
The reader joins before its caller closes the descriptor or releases custody.
[bridge_input_test.cpp](../../../../packages/wotex-matter/test/native/bridge_input_test.cpp)
tests strict field/type/identity and size boundaries, unchanged failure output,
fragmented/batched input, shared sixteen-slot credit, original expiry,
staged-result loss, stale identities, pipe EOF, cancellation with an open writer,
read failure and descriptor restoration. Four additional separate SDK server
cases resolve fragmented real-pipe results while an installed-provider read
holds the actual SDK stack lock, then verify absent-reply timeout and wake on
EOF, malformed input, partial EOF or cancellation. The native builder runs them
in normal and ASan/UBSan modes. This bounded input foundation has no
consumer-facing Port host, authenticated consumer policy or ExposedThing dispatch.

The internal
[BridgeOutputOwner](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_output.hpp)
copies bounded frame bytes through nonblocking try-lock admission and writes
them on one explicitly owned thread. Sixteen request frames of at most 262144
bytes and four reserved control frames of at most 512 bytes include LF. The
selected encoder owns JSON/schema/role checks. Active writes retain their slot
and byte credit until written or discarded; controls precede queued requests
without interleaving frames, and each class preserves FIFO. SDK admission never
waits for output, silently retries or turns queued/written bytes into Success.
Shared request custody persists until the SDK consumes its result.

Cancellation, explicit closure or consumer loss, including idle loss, closes
admission and shared custody and discards queued bytes. Closure unlocks the
queue before acquiring custody or invoking the required notification sink,
preventing a cycle with SDK admission inside a serialized custody callback.
Notification occurs once after custody closes; the SDK owner separately drains
contexts. The writer temporarily uses nonblocking pipe or stream socket flags
and restores settable file status flags, with 50 ms write-poll and idle-wait
timeouts. Callers own SIGPIPE behavior and join all users before closing
descriptors or destroying output. Queued
bytes or an active writer at destruction terminate with 70. Close does not flush.

Native process controls have separate bounded open and ready/closed codecs.
The reader accepts generation-scoped close, validates the actual shared custody
generation and closes admission before cleanup. After cleanup, the owner can
explicitly finish output: queued frames are discarded, the active frame reaches
its LF and one terminal control follows. Finish refuses later admission and
preserves queues on allocation/counter failure; cancellation or consumer loss
still aborts. Native input/output tests cover malformed controls, allocation
cutpoints, full control capacity, an active maximum-sized frame and terminal
loss/cancellation. These mechanisms do not perform SDK cleanup or make a closed
receipt valid before the process owner completes that cleanup.

[bridge_output_test.cpp](../../../../packages/wotex-matter/test/native/bridge_output_test.cpp)
executes exact frame limits, malformed bytes, allocation/lock/capacity refusal,
copied ownership, concurrent producers, active credit, reserved controls,
ordering without byte interleaving, idle/blocked loss, cancellation, flag
restoration, duplicate-run refusal, custody-lock ordering and fatal missing
close. Hold the writer mutex and submit sixteen requests without retry.
Refuse a seventeenth request as full and admit a control. Hold the producer
mutex separately to verify a busy refusal. With the writer running, compare
64 batches of 15 distinct request frames with the exact bytes read from the
pipe. Each batch leaves space for a previous frame that the writer has
sent but has yet to retire. Publish after an empty scan and before the
writer polls. Require one readable wake for two frames. Repeat with an
already full wake pipe. In a separate process, deny descriptor allocation
and require a write failure, one closure notification, no emitted bytes
and unchanged descriptor flags.

Three additional installed-provider cases fill the final output slot
inside actual SDK read admission, then wait under the SDK stack lock while an
independent pipe writer closes on explicit closure, cancellation or consumer
loss. The native builder runs them in normal and ASan/UBSan builds. Their opaque
stress bytes prove writer ownership, not a request codec, consumer-facing Port
bootstrap, authenticated admission or ExposedThing dispatch.

The separate
[native request codec](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_request_frame.hpp)
and `Wotex.Matter.Bridge.Wire` implement the exact fifteen-field request and
six-field result representations in both directions. They preserve original
fabric scope, complete principal, opaque Thing identity, selected flags, finite
write values and owned invoke arguments. Retained invoke export copies its
admission-time scope without consulting the current fabric table. The native
encoder leaves failure output unchanged; the BEAM decoder requires the expected
generation and rejects duplicate, missing, extra and unsupported cells.
Native deadlines remain native time. The TLV scan enforces SDK tag/container
rules without an implicit profile; command fields, profile identifiers and
scalar values remain opaque.

[bridge_request_frame_test.cpp](../../../../packages/wotex-matter/native/testing/bridge_request_frame_test.cpp)
passes thirteen native requests through the actual BEAM decoder and eight
BEAM results through the native decoder, including finite scalar/null values
and exact invoke byte/depth/node bounds. Eighty-five tag/container cases compare
BEAM acceptance and refusal with the pinned SDK, including special qualified
tags. Its standalone target isolates real
allocation-failure injection from SDK server fixtures. Both normal and
ASan/UBSan builds execute this pair. The builder validates exact fixture
metadata, counts, order and completion, rejects sanitizer findings, and records
the codec binary and both result and argument input hashes. The
[BEAM wire tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_wire_test.exs)
cover strict framing, malformed/unsupported cells and arbitrary-byte totality.
These codecs supply inert representations. The separate BEAM execution owner
requires conservative clock projection and mandatory consumer policy before
public ExposedThing dispatch. Native Port bootstrap remains required.

[`ClockProjection`](../../../../packages/wotex-matter/lib/wotex/matter/bridge/clock_projection.ex)
preserves the generation and explicit probe samples without equating clock
epochs. It requires a caller-qualified lower elapsed-time ratio and applies
quantization/transit margins within the original 500 ms deadline. It samples
no clock and authenticates no probe.
[`Consumer`](../../../../packages/wotex-matter/lib/wotex/matter/bridge/consumer.ex)
owns a private bounded task supervisor, required policy, exact ExposedThing
routes and explicit input/result mapping. Only its receiver submits ordered
IDs or collects results; sixteen slots include uncollected results. Policy,
mapping, handler execution and result acceptance share one conservative
deadline. Missing routes deny; callback exceptions fail closed or retain unknown
effect according to execution stage. Expiry and receiver/owner/supervisor loss
reap owned workers without retry, and diagnostic status redacts request data.

[projection tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_clock_projection_test.exs)
model independent epochs, qualified rates and both clock quantizations.
[consumer tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_consumer_test.exs)
execute real public Runtime dispatch with synthetic request metadata, test
policy-before-handler ordering, deadline consumption, backpressure, one-time
retirement, invalid clocks/protocols and cleanup including trapped exits.
They do not qualify real host clocks or authenticate Matter peers. The native
Port owner must preserve admission order, qualify/authenticate probe exchange,
monitor execution custody and close native custody on loss. The live cohort
qualifies selected authenticated SDK execution and its explicit OS-clock source.

[`ClockProbe`](../../../../packages/wotex-matter/lib/wotex/matter/bridge/clock_probe.ex)
supplies exact bounded probe/sample controls for an expected generation and
probe ID. The native input reader handles five-field probes separately from
results, refuses reused/reversed probe IDs and samples under the custody mutex.
Generation and clock history are checked even without a pending request. No
probe changes request credit, results or deadlines. A required reply sink runs
after custody unlocks and copies the sample into reserved output; refusal or
clock/protocol failure closes custody and wakes pending waits.

[probe tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_clock_probe_test.exs)
exercise exact fields, roles, correlation, canonical uint64 bounds and framing.
The native input tests cover idle/pending sampling, separate identity namespaces,
clock/generation refusal, replay, expiry and real allocation failures. Paired
codec tests decode two BEAM probes natively and two native samples on BEAM. The
`wait_clock_probes` SDK case sends fragmented probes while an actual SDK read
holds the stack lock, writes correlated samples through reserved control output
and completes the read only after a result. This exchange supplies no actual
host-clock rate qualification, peer authentication or native process bootstrap.

[`Connection`](../../../../packages/wotex-matter/lib/wotex/matter/bridge/connection.ex)
owns one explicitly selected process and private consumer. Required options
supply the live owner, immutable executable/digest, arguments, clock, qualified
rate, policy, routes and bounded handshake timeout. Artifact refusal starts no
native execution; launch clears inherited environment variables. A random
generation binds the exact
[`Control`](../../../../packages/wotex-matter/lib/wotex/matter/bridge/control.ex)
open/ready and close/closed receipts, clock probes and all requests/results.
Startup requires the pinned model/revision receipt and one correlated sample
before executing buffered requests. Refusal cleans up and returns a structured
error to the linked starter.

Queued and running requests share sixteen slots and strictly increasing native
IDs. One pending probe serves the ordered queue, and at most one fresh probe per
request prevents an insufficient sample from causing a probe loop. Regressing
samples close the generation. Expired work returns unknown before policy;
accepted work uses the private consumer and one-time result collection. Native
writes never suspend this owner. Owner, consumer or native loss closes execution
and reaps the child; status/error reports redact bootstrap and request contents.
The configured owner also supplies approved observations through `observe/3`.
Each of sixty-four independent slots retains a non-reused generation-scoped ID
and an absolute configured-clock deadline at most 500 ms away. Matching receipts
release credit; missing, late, malformed or replayed receipts close custody.
Receipt acceptance checks the original real elapsed-time budget after clock
sampling. Invalid values/deadlines consume no ID, and exhaustion closes without
wrapping. A result mapper explicitly obtains any required observation receipt
before returning completed.

Explicit close cancels observation callers once and stops workers, accepts only
bounded in-flight requests, one pending sample or one exact receipt per canceled
observation, and joins an exact closed receipt, zero exit and Port release within
one second of native close admission. Failed grace or protocol forces cleanup.

[connection tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_connection_test.exs)
run a real scripted process with public Runtime read/write/invoke dispatch,
policy denial, deadline expiry, fresh probes, replay/overflow refusal, missing
receipts, early/nonzero exits, clock regression, explicit owner/consumer loss,
trapped workers, abrupt connection death, close bounds and redacted diagnostics.
[control tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_control_test.exs)
exercise exact fields, pinned receipts, duplicate refusal and LF/512-byte bounds.
[process tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_port_process_test.exs)
verify artifact refusal and real pipe pressure without suspending the caller.
[Observation delivery tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_connection_observation_test.exs)
exercise owner-only delivery, independent credit, applied/refused correlation,
non-reused and exhausted IDs, clock failure, original deadline preservation,
replay, explicit close, owner/native loss and result ordering through public
Runtime dispatch. These tests establish the BEAM coordinator against scripted
hosts. The separate production SDK executable owns bootstrap, closed custody
and approved-state application. The live cohort qualifies selected authenticated
BEAM/SDK dispatch, its OS-clock source and SDK peer receipts; scripted
ready/principal fixtures supply none of that evidence.

The internal
[`SdkBridgeInvokeContexts`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_requests.hpp)
copies callback principal/path metadata and bounded command arguments before
retaining an SDK `CommandHandler::Handle`. Copies preserve fabric, authentication
mode, subject, CASE Authenticated Tags, commissioning context and operation
flags. Attribute metadata additionally preserves list operation/index and an
optional data version. Owned command arguments use an anonymous-root Structure
of at most 65536 bytes, 24 container levels and 4096 nodes including the root.
Malformed arguments, mismatched handler context and excess capacity acquire no
SDK handle. The owner consumes results on the SDK thread, uses an explicit
command-specific renderer for completion, returns refusal/timeout statuses and
releases the handle even when response encoding fails. An invalidated SDK
handle cannot receive a response. Closure drains this owner's handles before
the event loop stops and preserves other owners' closed handoff contexts.

[`sdk_bridge_requests_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_requests_test.cpp)
adds request-owner cases to the separate SDK server target. Synthetic principal
fixtures exercise owned metadata for CASE, group and commissioning contexts;
the actual SDK Handle interface exercises sixteen retained commands, bounded
payload copies, reader-position preservation, stale tickets, clock regression,
delayed expiry, explicit reply rendering, encoding failure and valid/invalidated
handle cleanup. Omitting shutdown terminates with 70. Normal and ASan/UBSan
builds run these cases through the native builder. This is internal context
ownership; the live cohort separately qualifies selected authenticated SDK
admission, native Port delivery and BEAM execution.

The required
[`SdkBridgeInvokeGuard`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_guard.hpp)
now binds admission and completed rendering to the current SDK fabric, live
command metadata and actual ACL. Its fabric-table delegate assigns non-reused
epochs and captures the exact root key, fabric/node IDs and NOC digest; the
digest also detects rollback without a delegate notification. A retired realm,
removed endpoint, changed command contract or revoked ACL prevents the
completed renderer. Metadata errors remain distinct, and every consumed handle
drains even when refusal encoding fails. The borrowed guard and fabric table
outlive contexts; drain contexts and detach the delegate before SDK shutdown.

[`sdk_bridge_guard_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_guard_test.cpp)
uses generated test certificates, direct SDK fabric/ACL APIs and synthetic
CASE/group callback principals. It runs the retained owner with the actual
guard, testing explicit grants, privilege/target refusal, staged-result ACL
revocation, metadata failures, timed-command requirements, credential update
and rollback, same-realm index reuse, endpoint retirement and missing detach.
The native builder runs its normal and ASan/UBSan cases. Ownership-only tests
use an explicit test-build guard fixture; no permissive production default is
provided. The live cohort separately qualifies selected authenticated admission,
consumer policy/dispatch and SDK peer workflows.

The internal
[`SdkBridgeAttributeGuard`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_guard.hpp)
captures the original fabric/principal and live attribute contract before a
synchronous receiver admits payload or custody. It retains both privileges and
all five SDK quality flags, checks the current ACL, enforces timed writes and
supplied data versions, and preserves the previous scope on refusal. Validation
after a consumer wait repeats realm/path/contract/version/ACL checks before
completed encoding or mutation. No decoding, request reservation or state change
occurs in this guard. Its borrowed provider/fabric attachment remain alive under
the SDK stack lock throughout each captured scope.

The actual SDK guard fixture checks readable OnOff/global metadata, writable
OnTime, absent read/write privilege, timed/data-version refusal, changed quality,
metadata errors, full principal agreement, ACL revocation and fabric update.
Normal and sanitizer builder receipts require the attribute phase as well as
existing invoke and delegate-cleanup phases. These synthetic callback tests
establish no authenticated transport, consumer policy or production receiver.

The internal
[`StartBridgeWrite`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_writes.hpp)
copies complete callback metadata and the finite profile's four writable
attributes before reserving shared request custody. IdentifyTime, OnTime and
OffWaitTime retain unsigned 16-bit values; StartUpOnOff retains null or its
defined Off/On/Toggle values. Unsupported paths, list operations and mismatched
decoder principals are refused before decoding. SDK type/range errors acquire
no slot and leave the output unchanged. Admission neither applies an attribute
value nor establishes authorization; a synchronous receiver must consume the
ticket at its original deadline before returning its SDK write response.

[`sdk_bridge_writes_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_writes_test.cpp)
uses actual SDK attribute decoders with synthetic principal inputs. It checks
owned metadata/scalars after callback storage changes, exact nullable/range/type
errors, refusal before decoding, sixteen-slot admission, staged-result credit,
deadline and clock refusal, expiry, closure and non-reused identities. Normal
and ASan/UBSan server builds run this case. It establishes internal write
admission; the live cohort separately qualifies selected authenticated SDK
requests and native-to-consumer execution.

The internal
[`SdkBridgeCommandReply`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_replies.hpp)
adapts native command-specific rendering to the retained context's copied
principal and timed flag. It copies at most eight permitted response IDs,
restricts replies to the original path and writes at most one reply. Invalid
scope/path prevents further response service. A missing reply and the original
encoding failure remain observable, including when the SDK-defined fallback
Failure status is written. Metadata does not query an asynchronous SDK handler
or its exchange, and retaining a child handle from this scoped adapter exits
with 70 before the adapter can escape its renderer-call lifetime.

[`sdk_bridge_replies_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_replies_test.cpp)
adds two cases to the separate server target. Synthetic principal and group-key
fixtures exercise the actual SDK Groups and Scenes handlers after context
retention, inspect fabric-scoped group/scene custody and verify context cleanup
after response-encoding failure. The scoped adapter tests reject invalid and
excessive response IDs, invalid operations/paths, foreign or duplicate replies,
missing responses, failed encoding/fallback and escaped handles. Normal and
ASan/UBSan builds run these cases through the native builder. These direct
provider calls establish native rendering behavior; commissioned fabric/ACL
admission and consumer policy/dispatch remain required.

The internal
[`SdkBridgeProviderBinding`](../../../../packages/wotex-matter/native/include/wotex_matter/bridge_provider.hpp)
is the installed SDK data-model provider. It borrows the generated provider
and an explicit `BridgeReceiver`, preserves metadata/root operations and
routes live child reads, writes, invokes and list-write notifications to that
receiver without a cluster-execution fallback. Metadata is copied before
delivery. An absent/disabled endpoint cannot reach the receiver, and metadata
allocation failure preserves its error meaning. Attribute/endpoint change
notifications cross the wrapper under the SDK stack lock. Shutdown unregisters
the borrowed listener and closes this provider lifetime. The SDK otherwise
logs provider lifecycle failures and continues; this wrapper terminates with
70 on partial startup, failed shutdown or active destruction.

[`sdk_bridge_provider_test.cpp`](../../../../packages/wotex-matter/native/testing/sdk_bridge_provider_test.cpp)
adds four cases to the separate server target. An explicit test receiver
refuses child attributes before native decoding, retains an invoke without
returning automatic Success and renders only an explicit completion fixture.
The resulting status leaves the approved On/Off Property value unchanged.
Tests verify installed-provider identity, root delegation, copied metadata,
notification forwarding, metadata-allocation errors, closed-provider refusal
and all three fatal lifecycle paths in normal and ASan/UBSan builds. Synthetic
principal inputs do not establish SDK fabric/ACL admission or consumer policy;
the live cohort separately exercises the production Port and BEAM execution.

Return only the result the selected Matter command semantics can support. A long or uncertain physical effect must not be reported as completed merely because it was queued. Attribute reports originate in consumer-approved observations. Bound report credit and per-fabric subscriptions; reconnect must refresh state rather than hide continuity loss.

Keep duplicate command handling separate from exactly-once claims: the underlying device may not support idempotency. Rejections and unknown outcomes require software-peer fixtures before physical integration.

The explicit observation transport codecs are implemented independently of
process delivery. [`Observation`](../../../../packages/wotex-matter/lib/wotex/matter/bridge/observation.ex)
encodes all five approved-state fields and checks exact correlated applied or
refused receipts. The [native codec](../../../../packages/wotex-matter/native/src/bridge_observation.cpp)
uses scalar-only SAX parsing, owns opaque Thing bytes and preserves caller
output on malformed input or allocation refusal. Parsing starts no SDK resource
and mutates no endpoint. Its [separate fixture](../../../../packages/wotex-matter/native/testing/bridge_observation_test.cpp)
checks exact bounds, decoded duplicate keys and real allocation cutpoints;
the normal and sanitizer GN runs pair eight BEAM observations with native
decoding and four native receipts with the BEAM checker. The builder requires
exact fixture order and fixed completion markers and records binary/input
digests. [BEAM boundary tests](../../../../packages/wotex-matter/test/wotex/matter/bridge_observation_test.exs)
cover nullable values, generation/ID correlation, malformed fields and framing.
The BEAM connection separately owns observation credit, non-reused IDs and
receipt deadlines. These codecs and scripted delivery tests supply no
authenticated execution or physical-effect authority.

The native process reader now accepts the existing observation codec alongside
the unchanged 512-byte result/clock/close controls. It validates current generation,
clock and strictly increasing observation IDs before transferring owned values.
The SDK driver's observation worker reserves one of sixty-four distinct output
receipt slots before queue admission; the slot stays charged during SDK waiting,
application and complete receipt transmission. Four control and sixteen request
slots remain separate. The input reader takes no SDK lock, so queued observations
cannot prevent delivery of a result needed by an SDK callback. Queue/output locks
are released before SDK acquisition and descriptor I/O.

The worker checks live custody under the SDK lock, applies the exact current
Thing/endpoint/capability and emits applied/refused only after the endpoint owner
returns. Semantic refusal preserves prior approved state and reachability.
Invalid framing, generation, replay or full admission ends the process generation.
Output/encoding loss after application closes without retry; a missing receipt
retains an uncertain application outcome. Closure prevents queued application and
joins the worker outside SDK locks before receiver or SDK cleanup. Terminal output
discards unstarted reservations while completing an active frame through LF.

The guarded SDK process fixture adds eleven observation case families to the sixteen
lifecycle families. These cover nullable light/sensor state, a maximum-size opaque
Thing identity beyond the result-frame bound, value bounds and semantic
refusal, actual SDK attribute readback, sixty-four queued observations while the
SDK lock is held, result/probe progress under that lock, sixty-fifth admission
refusal, duplicate/generation/framing rejection and queued close/cancellation.
The portable input/output fixtures cover exact 1024/512-byte limits, allocation
refusal, separate ID namespaces, receipt reservations, stale tickets, isolated
control/request capacity and active-receipt framing on a full real pipe.
The production entry and live cohort separately qualify selected authenticated
consumer requests and report flow. Wider independent reporting remains open.
The [SDK observation record](../provenance/bridge-sdk-observations-2026-10.md)
binds the committed source, 54 process-case executions, affected SDK regressions,
portable normal/sanitizer builds, package/archive checks and qualification limits.

Synchronous SDK callbacks can explicitly pass the observation progress owner to
their custody wait. Progress runs outside the custody mutex while retaining the
callback's SDK lock and borrowed encoder/decoder lifetime. The wait checks its
original deadline after every progress step and wake; refusal closes custody.
The ordinary observer worker uses nonblocking SDK lock acquisition and leaves
queued work available to the SDK callback. Each progress call applies at most
one queued observation. A separate finite publication queue lets the worker
encode/send its receipt without acquiring the callback-held SDK lock. Both queues
share the original sixty-four outstanding receipt reservations and preserve order.

The SDK driver supplies the passive observation owner during receiver attachment
and starts its worker only after the event loop starts. Cleanup stops that worker
before receiver retirement but keeps the borrowed owner alive through receiver
Finish and joined SDK shutdown. A returning synchronous progress call cannot
outlive its owner.

Six additional process families execute a real installed-provider SDK read on
the SDK event loop. Consumer completion follows an actual applied observation
receipt, including a complete 64-observation sequence and a semantic refusal
followed by valid state. Separate expiry, close and cancellation cases preserve
the original deadline and drain the synchronous context. The fixed callback
uses synthetic request metadata and supplies no fabric authentication or consumer
authorization. The fixture now has thirty-three process families; authenticated
receiver assembly remains a separate obligation.
The [synchronous progress record](../provenance/bridge-sdk-progress-2026-10.md)
binds the reproduced failure, committed fix, 66 SDK process-case executions,
portable deadline/lifecycle checks and affected regression evidence.

### Installed guarded consumer receiver

The internal `SdkBridgeConsumerReceiver` joins the installed provider to the
existing scoped request/result pipes. Before admission it captures actual
fabric/credential/ACL/metadata scope and resolves the current opaque Thing.
Reads and copied finite scalar writes wait with observation progress, then
revalidate current scope before native service. The receiver reconstructs a
fresh decoder from the admitted scalar; it does not reuse the borrowed decoder.
An approved external OnOff change now advances the SDK cluster data version,
so an intervening observation invalidates a supplied stale write version.
Native StartUpOnOff configuration persists before publication and restores in a
fresh process. Consumer completion does not change canonical OnOff state.

Invokes retain up to sixteen copied contexts and require an explicit native
command renderer. A completion worker holds the SDK lock while consuming current
results and validating/rendering; the custody mutex is released before native
rendering or handler retirement. The input thread only notifies. Original expiry
requires no consumer result. Cleanup retires and joins this worker outside SDK
locks before final context/fabric cleanup under that lock, preserving the process
cleanup deadline and observer lifetime.

Twenty-six guarded real-pipe cases cover successful SDK read/write/invoke,
denied/failed/unknown outcomes, original timeout, observation-before-completion,
stale write versions, nullable/invalid writes, foreign decoders, PASE/missing ACL,
invalid endpoints, sixteen-context exhaustion, pending close, ACL revocation and
renderer failure. Actual SDK Groups execution uses an explicitly installed test
fabric/group-key fixture and verifies actual group membership. A separate
fresh-process pair verifies StartUpOnOff persistence. These direct callbacks use
synthetic CASE principals. They establish no authenticated transport or consumer
authorization, complete command renderer, production executable, independent
controller/reporting peer or complete WMA.09 claim.
The [guarded receiver record](../provenance/bridge-sdk-receiver-2026-10.md)
binds the committed source, 52 receiver-case executions, 106 affected process/SDK
regressions, exact archive and qualification limits.

### Command field admission

The retained invoke guard now has a required argument-validation phase between
bounded copying and request/handler admission. The SDK implementation checks all
22 selected Identify, Groups, On/Off and Scenes Management command schemas.
Mandatory fields cannot become generated decoder defaults; duplicate context
fields refuse, unique unknown fields remain in the copied payload, and the SDK
decoders retain their type-error meanings. Every lazy typed list is traversed,
including nested scene extension fields and attribute/value pairs. Selected
group/name, timed-command and scene scalar bounds and the scene value choice
are checked before consumer execution. This phase changes no native state and
grants no consumer authority.

The independent literal corpus exercises every command and every one of its
35 required fields, including removal, duplication and incorrect type. Further
cases cover range boundaries, nested required/choice/type failures, malformed
list tails, optional nullable transition time and unknown fields. It explicitly
shows that the pinned SDK decoder alone accepts an empty OnWithTimedOff payload
as zero defaults. Four additional installed-provider/pipe families check missing
fields, lazy-list type errors, duplicates and successful admission after refusal.
The latter requires request ID 1 and exact retained unknown-field bytes.
Stateful native rendering is supplied by the finite renderer below;
authenticated transport qualification remains a separate obligation.
The [command field record](../provenance/bridge-command-fields-2026-10.md)
binds the committed source, command corpus, 166 native case executions, exact
archive and qualification limits.

### Finite native command rendering

The explicitly attached `SdkBridgeCommandRenderer` renders completed, currently
guarded invocations through the native delegate with the captured principal and
timed context. It admits only the selected commands and their individual response
IDs. It never reenters the installed consumer provider; native data/status failures
and missing replies remain errors. Construction starts no SDK or thread work,
and borrowed endpoint attachment retires after receiver completion work drains.

Each child owns Identify with logical IdentifyType None; only lights expose
TriggerEffect. Groups is explicitly joined to that child's Identify and Scenes
owners. Each light registers the SDK lighting state machine and a separate scene
handler. Lighting controls, effects and timers update protocol bookkeeping while
OnOff reads and scene snapshots use only approved observations. Command/timer
OnOff persistence is filtered out. An actual approved change synchronizes native
bookkeeping, advances the registered cluster's data version and invalidates stale
scene validity. StartUpOnOff writes retain persist-before-publication behavior.
Consumer execution owns physical effects and delayed behavior; native bookkeeping
establishes no physical state or timing result.

The guarded command fixture drives all 22 light command paths plus sensor Identify
through the installed provider, real consumer pipes and actual native responses.
Literal response fields require group/scene storage, copy/removal, conditional
group addition, approved scene snapshots, Identify values and lighting control
state. Eleven ordinary/sanitizer families include denial, timeout, ACL revocation,
encoding failure after mutation, fresh-process store reopen, missing approved
state, timer expiry, active endpoint removal and two simultaneous lights with
distinct scene snapshots. They require unchanged canonical OnOff until an explicit
observation and absence of persisted inferred OnOff values. These direct synthetic
principal cases supply no authenticated network or independent-controller result.
The live cohort separately qualifies selected process/probe and authenticated
BEAM/SDK integration, its OS-clock source and SDK controller/report flow. Other
clock/deployment cohorts and independent ecosystems remain open.
The [command rendering record](../provenance/bridge-command-rendering-2026-10.md)
binds the committed adapters, eleven ordinary/sanitizer command families,
188 total native case-family executions, exact archive and qualification limits.

### Production executable

The explicit `wotex-matter-bridge-host` GN target joins the configured SDK driver,
guarded consumer receiver and finite command renderer without fixture hooks.
It requires exactly `--configuration /absolute/private/configuration`; private
loading retains existing path/material custody. Stdin/stdout carry the existing
protocol, with one five-second startup budget, checked monotonic samples and the
coordinator's one-second cleanup deadline. SIGINT/SIGTERM only publish lock-free
cancellation; SIGPIPE is ignored. Fixed diagnostics retain no private input.
Renderer attachment precedes consumer attachment. Consumer work joins outside SDK
locking, then both attachments finish under that lock before endpoint retirement.

Twenty-six black-box families execute the actual binary with explicit development
material, separate stdout/stderr pipes and bounded reaping. They cover argument
refusal, first-open gating, startup expiry, private-file/credential/interface
refusal, exact ready/probe/observation/closed receipts, semantic observation
refusal, fresh/reopened/locked/existing stores, both signals before open and after
ready, input/output loss, malformed/partial/generation input and probe replay.
The native builder compiles this production target separately and records its
binary/fixture digests and case receipts. These process cases establish no live
authenticated request, independent report flow or actual clock-rate qualification.
The [production executable record](../provenance/bridge-host-2026-10.md) binds
these 52 ordinary/sanitizer case-family executions and exact source/artifact
identities.

### Authenticated consumer cohort

The explicit software lane uses the production host and public BEAM connection
with a consumer-owned GenServer, required CASE policy and public ExposedThing
handlers. Four case families cover actual commissioning, light/sensor reads,
On/Off commands, observation receipts before completion, subscription changes,
consumer denial, SDK ACL refusal before consumer delivery, expiry, killed native
mutation and stored fabric/endpoint reuse. A separately compiled pinned
`chip-tool`, with interactive and Perfetto diagnostics disabled, exercises all
four admitted child writes and preserved StartUpOnOff after denial. Both roles
use the same SDK revision; this establishes no independent-stack claim.

The controller's own operational key is generated through the SDK keystore CSR
path and committed with its NOC. A fresh controller process establishes CASE
against a fresh bridge process using stored authority and stable endpoints;
replacing it with another valid key or removing it causes startup refusal
without regeneration. Startup signs a fresh local challenge and verifies it
against the stored NOC public key.

The cohort's explicit clock samples the documented ERTS OS monotonic-time value,
checks its function, clock ID, range and resolution, and converts native units
to milliseconds. The selected child uses the same Linux `CLOCK_MONOTONIC` in the
same time namespace, so the relative rate is one. ERTS's frequency-corrected
clock is not substituted. This qualification applies only to the selected
runtime/kernel/source cohort; other deployments require their own evidence.
The software inventory has forty-four cases, including these four, the two
command and fabric families and the two conflict and replacement cases below.
Focused execution does not renew the complete software-lane receipt.
The [authenticated consumer record](../provenance/bridge-consumer-2026-10.md)
binds these eight live executions, signing-key refusals and exact cohort/artifacts.

### Authenticated command and fabric cohort

The separate command interop file drives all twenty-two selected native command
paths through the public connection, CASE policy and ExposedThing handlers. It
checks command-specific status/data, group membership, scene copy/removal and
StoreScene snapshots of approved state. The explicit protocol-bookkeeping
Action publishes no physical observation. Root Group Key Management provisions
keys/mappings through the controller; missing mappings retain SDK refusal.

Two independent controller stores commission distinct fabrics through an
enhanced window. Captured fabric indices, roots and NOC digests differ. Overlapping
group/scene IDs retain separate entries; removal and consumer denial in one
fabric preserve the other. Authenticated root fabric removal prevents subsequent
consumer delivery from the removed controller, while the survivor still works.
This shared-SDK cohort does not establish independent-stack or installed-host
qualification, and does not renew the complete historical software-lane receipt.
The [command and fabric record](../provenance/bridge-command-fabrics-2026-10.md)
binds both new families and the four renewed consumer families in ordinary and
sanitizer runs, with exact source and artifact identities.

### Competing writes, reports and replacement authority

Use a first-party controller and the separately built SDK peer against the
same production process. Commission the second fabric through an enhanced
window. Capture an OnOff cluster version, change OnOff through the first
fabric and present the stale version with a StartUpOnOff write on the second.
Require status `0x92` and no policy or handler delivery. Supply the newly
read version in a separate request. Verify the handler input and the
subsequent version change, then present the superseded version and read back
the approved setting. Keep the two controller stores separate.

Monitor OnOff from the first fabric. Deny a change from the second, check
the unchanged version and value, then permit a new command. Correlate the
approved observation with the handler request, the subscriber's report with
the concrete path and the version with a fresh read. Unsubscribe and require
silence for the retired reference through a later approved change.

In a separate case, remove the second fabric after it stores a group and
scene. Recommission from a different store using the same numeric identities.
The explicit consumer pins the generation, principal and fabric scope of the
original controller. Verify refusal before handler entry, a distinct epoch,
root and NOC digest, and an explicit new approval for the replacement. After
provisioning a new group key mapping, check the missing group, recreate the
group and check the missing scene. Probe the retired controller again and
check both surviving authorities. These are shared-SDK checks. They do not
establish independent ecosystem or physical results.

## 4. Isolation and recovery

Test commissioning window expiry, revoked fabric, malformed TLV, resource
exhaustion, native process loss, store failure and consumer timeout. Server
failure must not corrupt the independently owned controller role.
Self-discovery and bridge-of-bridge compositions need an explicit consumer
policy so reported state cannot loop into repeated commands.

Interrupt an authorized command after handler entry. Require an unknown
effect, a retired worker and no approval. Reopen both stores without
commissioning. Read the other endpoint under the same controller principal,
root and operational certificate in a fresh bridge generation. Check the
observation receipt and absence of replay. After the work drains, stop
the bridge process again and require a successful local controller probe.
An idle bridge loss and an outstanding mutation have different effects.
Do not require a controller transport that timed out to remain open.

### Exact-artifact integration

After the shared-SDK controller checks, test the archive installer with
a missing lock, changed bridge or test input, extra member, duplicate
member, invalid path, failed checksum and wrong pin. Require refusal
before loading candidate code. Run the authenticated cases in the
[installed profile](exposed-bridge-profile.md#installed-software-inputs)
with both binary selections. Confirm that a changed software pin, source
identity or installed measurement cannot select a native process. The
existing six synthetic consumer cases continue to run independently.
Record the build revision and tree, harness revision, all artifact
digests, offline lock, runtime image, test and module counts, duration,
cleanup and excluded targets. Require the exact live Port and Linux
time namespace check during each startup, including stored reopen.

### Independent client

Run the [independent controller](exposed-bridge-profile.md#independent-software-controller)
against the installed server in both modes. Check a wrong controller pin
and a substituted file before commissioning. Record the controller source,
runtime and dependency identities separately from the native payload.
Require the same authenticated subject across reads, subscription and
commands. Compare the client's reports, command statuses and fresh
reads with the server's policy and handler records. Require a clean exit,
no skipped case and no leftover process or controller state. A separate
implementation on one software target provides no evidence about other
products, radios or physical actuators.

## 5. Evidence order

1. Pure endpoint and cluster mapping vectors, with typed unknown/unsupported cases.
2. Native source/store lifecycle tests under sanitizers where supported.
3. Independent SDK controller peers exercising a bridge with at least a light and one different admitted type.
4. Fabric/ACL, multi-controller conflict, restart/remove/re-add and report-flow tests.
5. Exact-artifact consumer integration, then real independent ecosystem controllers.
6. Separate platform distribution, certification and installed-host acceptance.

The [installed bridge evidence](../provenance/authenticated-bridge-2026-12.md)
covers the finite software profile through the independent Matter.js
client in step 5. The shared-SDK checks cover all selected commands.
The independent client covers light and temperature reads, light reports
and commands, and a policy refusal. Household controllers, physical
qualification and step 6 remain separate. Passing controller-side
WMA.01-WMA.08 tests cannot establish server behavior. Loading a library
does not start its native dependencies.
