# Exposed bridge software profile

Version: 1.41.1. Finite WMA.09 implementation target. The
[catalogue](../specs/catalogue.yaml) records implementation separately.
Model generation, native storage, internal SDK server lifecycle and dynamic
endpoint bindings, bounded BEAM consumer execution and explicit BEAM process
coordination are implemented. An internal SDK process driver owns explicit
private loading, receiver attachment and joined SDK retirement through that
coordinator. It requires an explicit child receiver and supplies no default
request dispatch. It separately owns bounded approved-observation application
and correlated receipts through a joined worker and sixty-four pre-reserved
output slots. An internal guarded consumer receiver joins current SDK
fabric/ACL/metadata checks, opaque Thing resolution, synchronous read/write
progress and retained invokes to the existing pipes. It requires an explicit
native command renderer. An explicitly attached finite SDK renderer is implemented;
it is never selected implicitly. An explicit production entry composes that
renderer, guarded receiver and configured driver with private configuration,
checked monotonic time, fixed diagnostics and signal cancellation. Live BEAM/SDK
admission and selected authenticated requests are exercised by the live software
cohort. A separate shared-SDK cohort exercises all twenty-two selected commands,
response/state checks, two independently commissioned fabrics, scoped group/scene
custody, consumer denial and root fabric removal. The
[installed server results](../provenance/authenticated-bridge-2026-12.md)
also cover competing writes, cross-fabric reports and replacement of a
controller after removal. Matter.js independently exercised commissioning,
reads, reports, commands and policy refusal on the two endpoint types.
The [two-fabric check](../provenance/two-fabric-bridge-2026-12.md)
used separate Matter.js controllers for conditional writes, immediate
reports, overlapping group and scene identifiers, store recovery,
fabric replacement and interruption in both bridge builds.
Household controllers and deployment approval remain separate. The
[command and fabric record](../provenance/bridge-command-fabrics-2026-10.md)
binds the executed shared-SDK scope and exact identities.

The live process-loss case interrupts a command during consumer dispatch.
It checks stored recovery with an authenticated Temperature Sensor read,
then stops the idle bridge and probes the independently owned controller.
Neither the new generation nor a successful local probe determines the
effect of the interrupted command.

The installed invoke guard validates command fields after bounded copying and
before request/handler admission. All 22 selected commands require their declared
mandatory fields, unique context fields and SDK field types; nested lazy lists
are traversed completely. Group/name, timed-command and scene scalar bounds and
the scene value choice are checked before consumer execution. Unique unknown
fields stay in the owned payload. This changes no native state or policy;
stateful command semantics and responses belong to the native renderer after
consumer completion.
The [command field record](../provenance/bridge-command-fields-2026-10.md)
binds the literal corpus, native pipe checks and exact source/artifact identities.

The finite renderer admits one command-specific response ID, retains captured
principal/timed context and dispatches the native delegate after completed consumer
outcome and current scope validation. Each child owns logical IdentifyType None,
with TriggerEffect only on lights. Groups has explicit Identify/Scenes joins.
Each light owns SDK lighting controls/timers and a distinct scene handler. Public
OnOff and scene snapshots read only approved observations; command/timer OnOff
writes are volatile protocol bookkeeping and are never persisted. Approved changes
advance the registered cluster version and invalidate stale scene validity.
Keep the registered version stable across both immediate and delayed
scene recall. Use the command fixture to compare it against a fresh
observation. Retain its no-feedback and volatile-state checks.
StartUpOnOff remains durable configuration. Consumer execution owns physical and
delayed effects. Native timers establish no installed clock-rate or physical result.
The [command rendering record](../provenance/bridge-command-rendering-2026-10.md)
binds actual SDK command/response, timer/retirement and fresh-process results.

## Installed software inputs

Use the [installed bridge check](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/bin/installed/live/installed-bridge.md)
only with a verified software workspace and separately pinned archives.
Its fixed projection contains both build manifests, the two public test
anchors, chip-tool, both controller programs, both bridge programs and both
test-material helpers. Select matching binaries for each mode. The test
case set is four authenticated read, write and recovery cases, three
command and fabric cases and one competing-controller case. The production
host inventory does not include this test projection. Record the test
image and selected dependencies separately.

The Linux fixture reads the [OS monotonic time source](https://www.erlang.org/doc/apps/erts/erlang.html#system_info/1)
and checks that the native unit represents one nanosecond. Compare the
[device and inode](https://man7.org/linux/man-pages/man7/namespaces.7.html)
of the BEAM process's [time namespace](https://man7.org/linux/man-pages/man7/time_namespaces.7.html),
its child namespace and the live bridge's namespace. Match the clock type
and inode in each procfs link. This binds the two readers to the same
kernel clock for this fixture. A missing procfs entry cannot select a
different clock.

### Independent output admission

Keep one writer and the existing per-class capacities. Serialize only
publishers sharing a class. A caller in an SDK callback must never wait
for another producer to release a lock. Atomic sequence allocation keeps
the order of accepted work and refuses wrap. Close, terminal delivery
and destruction must synchronize with all publishers. Keep the wake
descriptor alive until every potential notifier has finished.

In the native output test, hold each producer separately and admit work
in both other classes. Force independent producers to compete at the last
identity. Check that only one wins, the remainder report exhaustion,
nothing wraps and the refused request owns no bytes. Preserve the existing
writer, capacity, ordering, cancellation and terminal tests. In the
[installed two-controller cases](../specs/WMA.10-independent-bridge.md),
request immediate reporting so an approved change can race its receipt.
Record any bridge exit as a failure. Do not retry the command or defer
a report to avoid testing the overlap.

### Independent software controller

Use the [independent controller check](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/bin/installed/independent/independent-controller.md)
with the same installed consumer. Select Matter.js 0.18.2 on Node.js
26.15.1 for Linux x86-64. Keep the controller, lock, offline installation
and runtime on a separate read-only mount. Check its exact file inventory
and contents before and after each run. Supply both approved measurements
from outside the installation. Use a fresh private network and store for
each binary selection.

Use only the two pinned development roots. Disable remote certificate and
ledger lookups. Require the exact informational pair `CertificationTypeTest`
and `PaaTrustStoreTimeMismatch` for this fixture. Reject any other findings.
This exception applies only to commissioning this test server.

## Source and generated data

`connectedhomeip` v1.6.0.0, commit
`250a9e6c50ee2068107f3c4808b680f5f2925415`, is the source baseline. The
[source manifest](../../../../packages/wotex-matter/test/support/software/sources.json)
pins the SDK archive, dependencies, GN and ZAP packages. The
[bridge model profile](../../../../packages/wotex-matter/test/support/software/bridge-model.json)
pins the selected Matter 1.6 XML and upstream ZAP inputs, the derived model,
all seven generated C++/IDL artifacts, build options, test-attestation inputs
and independent `chip-tool` peer sources.

The [model fixture](../../../../packages/wotex-matter/test/support/software/bridge-model-zap.json)
derives from the SDK's Apache-2.0 bridge, lighting and all-clusters ZAP
examples. Its attribution is in the package `NOTICE`. The CSA specification
XML is reviewed by digest; its contents are not redistributed in the fixture.
The SDK's example attribute defaults are not authoritative for the selected
Matter 1.6 revision. In particular, the model selects On/Off revision 6 and
Temperature Measurement revision 6.

Endpoint 0 is Root Node `0x0016` r4, with Descriptor, Access Control, Basic
Information, General Commissioning, Network Commissioning, General Diagnostics,
Administrator Commissioning, Operational Credentials and Group Key Management.
The Linux profile uses an externally configured Ethernet/IP network; it
enables neither BLE nor Thread. Endpoint 1 is Aggregator `0x000E` r2, with
Descriptor. Endpoint 2 contains disabled generation-only dummy data.
Bridged endpoints begin at 3, admit at most 16 live identities and cannot
reuse a removed ID. Exhaustion at 65534 is terminal for further allocation.

The public BEAM registry models the lifetime range. Each issued ID in
its version 1 snapshot needs a live binding or a tombstone, even when
the other list is empty. The native store tracks retirement implicitly
through its counter and active bindings. The software profile retains
the sixteen-live-endpoint limit.

Each live child declares Bridged Node `0x0013` r3 and its actual functional
Device Type. A child does not acquire Matter certification by being bridged.
The internal endpoint binding registers the SDK's independent Bridged Device
Basic Information server for each child. Its stable opaque UniqueID derives
from the immutable bridge identity and Thing identity. A restored consumer
configuration supplies the label and temperature bounds explicitly; the store
persists endpoint and Device Type custody, not that semantic configuration.

## Finite interaction set

| Device | Cluster and revision | Required profile behavior |
| --- | --- | --- |
| Every child | Descriptor `0x001D` r3; Bridged Device Basic Information `0x0039` r6 | Device/parts lists, stable identity and approved reachable observations; child reachability is independent of bridge reachability. |
| On/Off Light `0x0100` r3 | Identify `0x0003` r6; Groups `0x0004` r4; On/Off `0x0006` r6 with Lighting; Scenes Management `0x0062` r1 | Identify and TriggerEffect; finite fabric-scoped group and scene operations including CopyScene; Off, On, Toggle, OffWithEffect, OnWithRecallGlobalScene and OnWithTimedOff; mandatory lighting attributes and permitted writes. |
| Temperature Sensor `0x0302` r3 | Identify `0x0003` r6; Temperature Measurement `0x0402` r6 | Identify; read/report MeasuredValue with explicit unavailable/null handling and declared bounds. |

IdentifyTime and the Lighting feature's OnTime, OffWaitTime and StartUpOnOff
writes pass the same fabric ACL and consumer authorization boundary as commands.
The shared-SDK conflict case checks a stale and a current StartUpOnOff
write against OnOff cluster data versions and follows a cross-fabric
subscription through denial, approval and cancellation. The replacement
case pins the old controller's generation, principal and fabric scope before
removal and requires a fresh decision after commissioning another controller
with the same numeric identities. Group and scene changes retain fabric
identity and bounded durable custody. Recall must preserve consumer
authorization and cannot establish a physical effect.
Group names, Scene Names, Level Control, binding, OTA, fabric synchronization,
power-source information and additional Device Types are outside this profile.
Generated union bindings can contain a command needed by one Device Type;
each live endpoint must expose only its own admitted command list.

The endpoint binding fixes temperature capabilities for each registered
lifetime and reads approved measurements without persisting them. An absent
bound is unknown, and an absent measurement is unavailable/null. The pinned
SDK's modern Temperature Measurement implementation declares revision 4;
the binding wraps its read surface for the selected revision 6 while retaining
the SDK's cluster ownership and cleanup. The owner exposes no capability-range
mutation. Dynamic metadata enumerates the selected mandatory commands; their
authenticated consumer execution remains a separate delivery obligation.

## Native ownership and limits

The selected normal and ASan/UBSan builds use the profile's exact GN options
and an independent server process/store identity. Five fabrics and fifteen
subscriptions are bounded, with three subscriptions per fabric. At most
sixteen consumer requests and sixty-four approved observations may be pending.
An inbound request carries the SDK-authenticated principal/fabric, exact
endpoint/cluster/operation, request identity and one absolute deadline.
Consumer handoff expires after 500 ms. Queue admission does not justify a
successful command status; denial, timeout and unknown outcome remain explicit.
Approved logical state and physical-effect truth remain distinct.

The internal handoff owner accepts an explicit 16-byte process generation and
uses non-reused 64-bit request IDs. Its serialized native caller supplies time
from one monotonic clock; the handoff refuses regression and deadline extension.
Sixteen slots include staged and expired results until their native contexts
are consumed. A result delivered at the original deadline becomes a timeout,
even if received earlier. Closure discards staged results, refuses new requests
and preserves context credit until consumed. The server binding borrows this
owner and terminates before SDK cleanup if any context remains unconsumed.
The separate SDK request owner copies principal, path and operation metadata
before the callback's borrowed values expire. Invoke contexts retain an actual
SDK command handle and an owned anonymous-root TLV Structure, bounded to 65536
encoded bytes, 24 container levels and 4096 nodes including the root. Excessive
or malformed payloads acquire no handoff slot or SDK handle. A completed result
requires an explicit command-specific renderer; refusal and expiry produce
their corresponding failure status. Encoding failure releases the consumed
handle. Invalidated handles receive no response. Closure discards staged
completion and drains retained handles under the SDK stack lock before the
event loop stops; destruction with a retained handle terminates the process.
The scoped reply adapter copies the captured principal/timed context and up
to eight distinct permitted response IDs. It writes one reply for the original
request path, reports a missing reply or encoding failure and preserves that
failure when the SDK-defined fallback status is written. It never queries the
original asynchronous handler's session or exchange. Retaining a child handle
from the scoped adapter terminates the process before it can escape rendering.
The installed provider wrapper delegates generated metadata and root
operations, delivers live child operations to an explicit native receiver
and relays attribute/endpoint notifications. Disabled or absent endpoints
are refused, and metadata allocation failures remain errors. The receiver
owns copied principal/operation metadata; borrowed encoders, decoders and
argument readers remain callback-scoped. Retained invokes return no automatic
Success. Startup/shutdown failure and destruction while active terminate the
process; shutdown unregisters the delegate listener and prevents reopening.
The internal threaded handoff owner borrows custody and an explicit elapsed-time
clock. It samples time inside the custody lock, releases that lock during
synchronous waiting and wakes on input resolution or closure. Every wake
rechecks the original deadline, including spurious notifications and delayed
completion. SDK cleanup through a serialized callback also wakes waiters.
Callers close admission, drain contexts and join reader/SDK callers before
releasing the owner or its borrowed inputs. Unconsumed destruction terminates
the process. This owner neither schedules SDK work nor grants policy authority.
These internal owners have no consumer Port. The separate BEAM execution owner
does not connect them to authenticated request admission. Capturing synthetic
principal values does not establish that admission.

Internal result input uses a separate matter-bridge role and at most 512
bytes per LF-delimited frame, including LF. Its six scalar fields bind version
1, result, the exact lowercase hexadecimal process generation, a nonzero
canonical uint64 decimal ID string and one of completed/denied/failed/unknown.
A bounded SAX decoder refuses duplicate/missing/extra fields, nested or wrong
types, role/generation mismatch, trailing documents, NUL and CR, preserving
output on failure. Unknown or consumed IDs and staged duplicates are ignored;
late results retain the original deadline and context credit.
The reader owns a fixed partial frame and borrows an exclusive descriptor.
It temporarily uses nonblocking reads, restores descriptor flags and uses a
50 ms poll timeout to check a caller-owned stop flag. EOF,
partial EOF, malformed or excessive input, failed allocation/clock/notification,
read failure and cancellation close custody and wake waits without an SDK lock.
An explicit nonblocking notification port runs after custody unlocks; an
asynchronous SDK owner must coalesce late notifications within sixteen slots.
The caller joins input before closing its descriptor or releasing custody.
This input foundation supplies no consumer-facing Port startup or authenticated
execution integration.

Internal output uses one explicitly started writer and nonblocking SDK
try-lock admission. Producers use a separate admission mutex. The writer
never takes it to choose or retire a frame. Publication transfers the
complete frame to the writer. A slot remains charged until the writer
discards its bytes and marks it free. Each selection pass considers only
identities issued by the start of that pass. This prevents a frame in a
later slot from overtaking a new frame in a slot already scanned. Finish
and closure synchronize with both sides before discarding work.

The running writer owns one private nonblocking pipe. Before selecting
a frame it arms the write end for one wake. Publication either precedes
the scan or posts a byte that stays readable until the writer polls.
Further publications can share that wake. A full pipe already has a
wake pending. The 50 ms poll bound still checks cancellation and
consumer loss, including after an interrupted signal. Both ends close
after admission stops. A failed setup terminates output with a write
failure, discards pending frames and leaves the caller's flags intact.

Sixteen request frames of at most 262144 bytes and four
reserved control frames of at most 512 bytes include final LF; CR, NUL, embedded
LF and excess length are refused before copying. JSON/schema/role validation
belongs to the selected encoder. An active frame keeps its slot and byte credit
until every byte is written or discarded. Queued controls have priority over
queued requests; each class preserves FIFO, and frames never interleave.
Queue admission and completed output do not release shared request custody.
The SDK driver's observation path separately reserves sixty-four receipt slots
before queueing owned observations. These slots stay charged through SDK work
and complete receipt transmission, with a 512-byte frame bound. Observation
submission and completion take short output-queue locks outside SDK/custody
locks. They consume neither request nor control slots. Controls retain priority;
other ready frames follow output admission order. Terminal finish cancels
unstarted reservations and completes any active receipt before closed.

The writer borrows an exclusive pipe or stream socket descriptor, temporarily
enables nonblocking writes, restores settable file status flags and uses 50 ms
poll/idle-wait timeouts. Cancellation, explicit closure, write failure and
consumer loss while writing or idle close
admission and shared custody and discard queued frames. Queue closure releases
its mutex before closing custody or calling the required notification sink.
The sink runs once after custody closes and never performs SDK cleanup.
Callers arrange SIGPIPE behavior, join every user and then close the descriptor
or retire output. Destruction with queued bytes or an active writer exits with
70. A separate request codec supplies the wire representation; the production
entry and live cohort separately qualify selected bootstrap and authenticated execution.

The paired codec uses exact version-1 `matter-bridge/request` objects with
fifteen fields and LF, within the 262144-byte output limit. Native encoding and
`Wotex.Matter.Bridge.Wire` decoding preserve the original fabric snapshot,
complete CASE/group principal including all three CAT slots, opaque Thing bytes,
path, operation flags, optional write data version and owned payload. Decimal
uint64 strings and lowercase hexadecimal retain exact identity widths. Finite
write payloads preserve unsigned 16-bit values and explicit null/0–2 enum values;
invoke arguments retain the SDK's anonymous Structure, 65536-byte, 24-level and
4096-node syntax bounds, including SDK tag/container rules without an implicit
profile. Command fields, profile identifiers and scalar values remain opaque.
Representation checks perform no credential verification or live ACL lookup.

Native failures leave caller output unchanged and distinguish malformed, excess
and allocation refusal. The BEAM decoder requires the expected generation and
returns structured errors for duplicate, missing, extra or unsupported cells.
It exposes `deadline_native_ms` without equating it to BEAM time. The matching
BEAM result encoder supplies the existing six-field frame within 512 bytes.
Neither codec authorizes dispatch, samples clocks or mutates custody.

`Wotex.Matter.Bridge.ClockProjection` is a pure generation-scoped exchange value.
BEAM samples are signed 64-bit milliseconds and the native sample is uint64.
The exchange covers at most 500 BEAM milliseconds and the deadline at most 500
native milliseconds after the probe. An explicit qualified lower BEAM/native
elapsed-time ratio `{n, d}` has `0 < n <= d <= 1000000`; it has no default.
For native expiry `D`, native sample `N` and earlier BEAM sample `B`, the
conservative deadline is `B + floor((D - N - 1) * n / d) - 1`. Transit and
processing consume that budget. Expired, foreign, malformed or overflowing
projections are refused; a later native expiry requires a fresh probe without
extending the original deadline. The caller owns probe authentication, both
sampling-error bounds and rate qualification through expiry. One exchange or
a shared host does not qualify the rate.

`Wotex.Matter.Bridge.ClockProbe` encodes five-field `clock-probe` controls and
decodes six-field `clock-sample` replies for an exact generation/probe ID.
Canonical uint64 decimal strings preserve both identity bounds and a zero
native sample. Each scalar-only frame includes LF within 512 bytes. The native
input reader accepts these controls separately from six-field results; its
result-only decoder still refuses probes. Probe IDs increase strictly in their
own namespace and retain no unbounded history.

The native reader samples through the custody owner's mutex, validates its
generation even while idle and advances the same non-regressing clock history.
It reserves or retires no request credit and extends no deadline. Its explicit
reply sink runs after custody unlocks and copies a bounded sample into reserved
control output. Malformed/replayed probes, invalid clocks and reply refusal
close input/custody and wake waits. Sampling requires no SDK stack lock or
descriptor I/O. The Port owner owns exact reply correlation, BEAM exchange
samples, authenticated process/probe admission and rate/error qualification.

`Wotex.Matter.Bridge.Consumer` starts explicitly with one generation, receiver,
nonblocking BEAM clock, required policy and exact routes. Its temporary child
specification never restarts a generation. Only that receiver may submit or
collect. Native admission order must survive encoding and enqueueing before
the SDK callback returns: IDs strictly increase, gaps are allowed, and rejected
IDs cannot be retried. Corrupt or replayed frames close custody.

At most 1024 routes cover sixteen bijective Thing/endpoint pairs. Each names
a validated ExposedThing, exact Runtime operation/Interaction Affordance and
explicit input/result functions. Context preserves the full request, route,
generation-bound identity and conservative BEAM deadline. Required policy runs
before mapping and public ExposedThing dispatch. Missing routes deny; policy or
input failures fail closed. Result mapping explicitly selects completed,
denied, failed or unknown and owns approved-observation delivery. Dispatch or
result failure, invalid outcome and expiry become unknown without retry.

The owner serializes its clock checks between every execution stage. Sixteen
slots include running workers and staged results; actual worker retirement
precedes staging, and collection retires credit once. One bounded readiness
notification identifies each result; collection returns the native six-field
frame. Expiry brutally stops its worker and retains unknown outcome. Receiver,
clock, protocol, owner or private-supervisor loss and explicit closure reap
owned work, including handlers that trap exits. The native Port owner must
monitor execution loss and close its native custody. This API supplies no
native process bootstrap, live SDK admission or approved-observation transport.

The pure observation codecs provide a separate ten-field, 1024-byte LF frame
and a correlated six-field receipt within the 512-byte control limit. Opaque
Thing bytes, current endpoint, reachability and nullable On/Off/temperature
values remain explicit. The separate GN fixture pairs eight BEAM observations
with native decoding and four native applied/refused receipts with BEAM checking
in both builds. It checks malformed/duplicate input, bounds and real allocation
cutpoints with preserved output. Encoding and decoding perform no state
application, capability lookup or consumer authorization. The explicit BEAM
connection owns bounded delivery and replay refusal. The SDK driver now owns
actual application through a joined worker with live custody checks, semantic
refusal preserving prior state, strictly increasing IDs and separate receipt
reservations. Input accepts 1024-byte observations while retaining the existing
512-byte bound for result and clock controls. The worker waits for SDK ownership
without blocking input result/probe delivery and retires before SDK cleanup.
Synchronous callbacks can opt into the observation progress port without
unlocking their SDK lifetime. The native wait advances at most one application
outside custody locking, rechecks its original deadline and polls progress at a
one-millisecond maximum sleep. The ordinary worker tries the SDK lock without
removing blocked work. Applied/refused publication uses a separate finite queue
and no SDK lock, so the consumer may receive an observation receipt before
resolving the synchronous request. Both queues share the same sixty-four output
reservations. The borrowed progress owner remains alive through receiver Finish
and joined event-loop shutdown. Ordinary waits without a progress port preserve
their existing notification/deadline behavior.

`Wotex.Matter.Bridge.Connection` coordinates an explicitly selected native
process and its private consumer. Required options name a live local owner,
immutable absolute executable and lowercase SHA-256, explicit arguments, clock,
qualified minimum rate, policy, routes and a 1–5000 ms handshake timeout. Digest
admission refuses missing, nonexecutable and symlink files before launch. The
caller owns executable immutability, credentials, store and endpoint bootstrap
configuration; inherited environment variables are cleared.

A random 16-byte generation binds the process. `Control` supplies four-field
open/close controls and checks exact ready/closed receipts within 512 bytes
including LF. Ready adds the selected SDK revision and generated model SHA-256;
it supplies a protocol receipt, not authentication or clock qualification.
Startup requires ready and a correlated clock sample within its absolute
deadline. Refusal returns a structured error after cleanup to the linked caller.

The ordered queue and running work share sixteen slots. Requests buffered during
bootstrap remain inert. One pending probe serves that queue, with at most one
fresh probe per request; regressing or insufficient samples close the generation.
Original native deadlines never change. Expired queued work returns unknown,
accepted work crosses the private consumer boundary, and results retire once.
Output uses non-suspending Port writes; pipe pressure closes the generation.

The configured owner alone may inspect generation/counts, deliver approved
observations with `Connection.observe/3` or close. Each observation supplies all
five state fields and a configured-clock absolute deadline no more than 500 ms
away. Sixty-four separate slots retain credit until an exact applied/refused
receipt or closure. IDs increase without reuse or wrapping; invalid input
consumes no ID. Both configured and real elapsed-time deadlines are checked
after receipt clock sampling. Late, missing, malformed or replayed receipts
close the generation. Receipts complete no request; an explicit consumer result
mapper owns any required observation before returning completed. Owner,
consumer or native loss reaps owned work and the native child, with detail-free
failure reporting and conservative unknown effect after an admitted mutation.
Explicit close cancels observation callers once and stops consumer work, then
requires a correlated closed receipt, zero native exit and joined Port release
within a one-second native grace. It discards at most sixteen in-flight requests,
one correlated pending sample and one exact receipt per canceled observation
without executing them. Failed close forces child cleanup. Temporary supervision
never restarts a generation. Real-pipe scripted-host tests establish BEAM process
ownership and observation delivery. The explicit SDK host is separately
assembled. The live cohort qualifies selected authenticated BEAM/SDK dispatch,
its OS-clock source and SDK reporting. Other clock/deployment cohorts and
independent ecosystems remain open.

The internal write admission copies IdentifyTime (`0x0003/0x0000`), OnTime
(`0x0006/0x4001`) and OffWaitTime (`0x0006/0x4002`) as unsigned 16-bit scalars.
StartUpOnOff (`0x0006/0x4003`) retains null or its defined Off/On/Toggle values
(`0`, `1`, `2`). Unsupported paths, list operations and complete-principal
mismatches are refused before decoding. SDK type/range errors preserve their
meaning and acquire no context; valid values use the shared sixteen-slot
custody and original deadline. Each request owns its metadata and scalar.
The receiver must consume the ticket before returning a synchronous write
response. This admission does not apply a write or publish approved state.

Retained child invokes require an explicit guard for the current SDK fabric
and ACL. The captured scope owns
the root public key, fabric and bridge-node IDs, non-reused epoch and exact NOC
digest, together with the command metadata. Completion rechecks that scope,
live path, unchanged command privilege/qualities and current ACL before native
rendering. Credential rollback and local fabric-index reuse cannot revive a
retired scope. Guard or response-encoding failure releases the consumed handle.
The fabric delegate detaches after context drain and before SDK shutdown.
Consumer authorization remains separately required.

Production attestation and commissioning material are consumer-owned, with no
absent-provider or example-credential fallback. An explicitly separate test
build supplies pinned SDK development material to the explicit credential owner,
using test VID `0xFFF1`/PID `0x8001` and isolated, generated onboarding material.
The native owner accepts DAC/PAI certificates up to 600 bytes, declaration bytes
up to 4096 bytes, exactly 97 serialized P-256 key bytes, an SDK-valid passcode,
discriminator 0–4095, iterations 1000–100000 and explicit 16–32-byte salt.
It checks certificate format/identity and key possession, copies its material,
derives the verifier and clears retained secrets on retirement. It installs no
provider. PAA-chain trust and declaration validity remain separate provisioning
obligations. This model fixture contains
credential source digests only. Native input primitives retain bounded snapshots
of explicit private regular files and a separate 35–51-byte commissioning record.
Snapshots enforce effective-user ownership, mode 0400/0600, one hardlink, no
symlink traversal, explicit byte bounds and observed-change refusal. Their owned
buffers and decoded PIN/salt are cleared on retirement. Structural decoding does
not establish SDK PIN validity or commissioning; original files remain owned by
the consumer. An internal bounded configuration decoder owns the twenty-one
required bootstrap fields, exact selected SDK/model identity, explicit names,
store mode, interface/port, five material paths and at most sixteen finite
device configurations. It preserves opaque identities through lowercase hex,
requires explicit temperature capability values or null and refuses unknown/duplicate
fields, malformed UTF-8, excessive values and allocation failure without
replacing the current owner. The commissioning-window setting is explicit zero
or 180–900 seconds; parsing performs no window action. A separate native test
executable isolates its allocator faults from SDK lifecycle tests. An internal
loader snapshots the selected private configuration/material files and creates
owned SDK credentials after caller SDK memory initialization. Fixed refusal
preserves the previous owner; temporary private bytes and scalar PIN copies are
cleared on every path. It installs no provider and starts no platform, store,
network or server. A separate bridge hook discards SDK log inputs without
formatting them. Its guarded normal/sanitizer loading fixture checks private
file/refusal/allocation cleanup, copied signing, both unchanged provider pointers
and exact output. An internal configured SDK resource owner installs those
explicit credentials, public identity and externally configured interface,
owns the locked store/process directory, dynamic endpoints and one closed or
finite startup window. New mode commits the explicit initial device identities;
reopen restores compatible mappings without creating absent devices. It starts
and joins the loop explicitly; final cleanup
requires closed/drained custody, stops discovery and releases advertising records
before SDK memory shutdown, retires SDK references, restores providers and
the original directory, and releases the store lock. Reuse and unsafe lifecycle
calls refuse service or terminate before a successful receipt. A separate guarded
GN fixture checks fifteen cases in both modes, including two allocated synthetic
operational advertisements, exact/missing reopen mappings, actual 180-second
window expiry and fixed diagnostics. Advertising cleanup establishes no
commissioning or authenticated peer result. Fatal cases
establish no successful cleanup or
leak finalization. The separate production executable owns Port startup;
the live cohort separately qualifies selected authenticated execution, its
OS-clock source and SDK peers. Wider qualification remains open.
The model fixture includes no attestation private-key bytes
or production credential claim. The selected peer is the pinned SDK's
`examples/chip-tool:chip-tool`, independently built from the server.
Model generation does not build either executable. The native build runs
the internal server lifecycle tests in both modes. The separate software
lane uses the SDK peer against the first-party bridge.

## Executed model evidence and reproduction

Host source baseline: `626beb834f125d38eacf73b4007e3290e7c91c4a`, package
`packages/wotex-matter`. The pinned SDK archive was verified and extracted into
a disposable workspace. Two independent ZAP runs produced identical model
outputs; two further reproductions in the pinned container image matched all
seven recorded artifact digests. Generation used networking-disabled containers
with SDK/tool inputs mounted read-only. It did not compile or start a server.

From the repository root, with explicit verified SDK/tool directories:

```console
mix pkg wotex-matter wotex.matter.bridge.model --sdk /absolute/sdk --tools /absolute/tools --workspace /absolute/new-output
mix pkg wotex-matter test test/wotex/matter/software_bridge_model_test.exs test/wotex/matter/bridge_endpoint_registry_test.exs
```

The model tests reject missing mandatory commands/attributes, wrong lighting
features/revisions and changed named source inputs before generation. These
checks and artifact digests establish the selected model only. Separate native
tests cover atomic fabric/endpoint persistence, SDK server startup/shutdown,
sixteen dynamic children, approved observations, bounded owned command arguments,
actual SDK handle retention and cleanup with failure exits in both sanitizer
modes. Reply tests execute the pinned SDK's Groups and Scenes handlers with
copied fabric context and explicit synthetic group keys, inspect resulting
fabric-scoped custody and reject foreign paths, response IDs, duplicate replies,
encoding failures and escaped adapter handles. Request-owner tests use synthetic
CASE, group and commissioning principal values and explicit test clocks.
Provider tests verify the actual installed wrapper, root delegation, child
receiver refusal, copied metadata, notification forwarding, retained invoke
completion without changing approved Property state, metadata allocation
failure and fatal lifecycle paths. Threaded-owner tests exercise concurrent
capacity, clock/identity refusal, closure, spurious wakes, absolute expiry and
unconsumed destruction. An installed-provider read test runs under the actual
SDK event-loop stack lock while the input thread resolves or closes custody;
explicit completion, denial and absent-reply timeout retain their meanings.
These read fixtures use synthetic principals and already approved state.
Additional installed-provider cases deliver fragmented results over real pipes
while the SDK stack lock is held, ignore a consumed timeout identity, and wake
on EOF, malformed input, partial EOF or cancellation. Host input tests cover
strict frame decoding, unchanged failure output, full shared credit, original
expiry, staged-result loss, descriptor restoration and notification refusal.
Output tests cover malformed/boundary bytes, allocation and contention refusal,
owned copies, concurrent capacity, in-progress credit, reserved controls, FIFO,
non-interleaving, idle and blocked consumer loss, cancellation, descriptor flags,
queue/custody lock ordering and omitted closure. Three installed-provider cases
admit output inside shared custody, then hold the actual SDK stack lock during
read waiting while an independent blocked writer closes on explicit closure,
cancellation or consumer loss. Both builds use opaque byte stress fixtures;
these cases establish ownership rather than a production request wire format.
Separate codec tests pass thirteen native-encoded request fixtures through the
actual BEAM decoder and eight BEAM-encoded results through the native decoder
in both normal and ASan/UBSan builds. They cover finite writes, CASE/group
metadata, exact invoke byte/depth/node bounds and native allocation failures
with unchanged output. Eighty-five tag/container cases compare BEAM acceptance
and refusal with the pinned SDK, including special qualified tags and missing
implicit profiles. Retained-owner tests also verify that scope export keeps
the admission-time epoch without resampling and preserves failure outputs.
BEAM tests exercise malformed and unsupported cells, duplicate/extra/missing
fields, identity widths and arbitrary-byte totality. These cases establish the
paired representation, without authenticated transport or consumer execution.
Guard tests use direct SDK fabric/ACL APIs, generated test certificates and
synthetic CASE/group callback principals. They execute retained-owner refusal
after ACL revocation, credential update/rollback, fabric-index reuse and
endpoint retirement, including metadata failures and fatal missing detach.
The same SDK fixture exercises an internal synchronous attribute guard against
actual readable/global/writable metadata, absent privileges, timed-write and
data-version requirements, changed qualities, metadata errors, complete principal
agreement, current ACL revocation and retired fabric scope. Capture and delayed
validation change no request credit or approved state. The installed guarded
receiver now exercises these checks through actual provider callbacks and
consumer pipes in twenty-six cases in both build modes. These include stale
write-version refusal after an observation, retained command completion and
real SDK Groups membership with explicit test keys. A fresh-process pair proves
StartUpOnOff configuration persistence. Native rendering releases custody locking
while retaining SDK serialization; completion work joins before final cleanup.
Synthetic callback principals supply no authenticated transport result.
The production entry separately assembles the completed finite renderer and
guarded receiver. The live cohort separately qualifies selected authenticated
transport and SDK peer workflows; independent ecosystems remain open.
The [guarded receiver record](../provenance/bridge-sdk-receiver-2026-10.md)
binds those cases, affected regressions, source/artifact identities and limits.
BEAM projection and consumer tests exercise conservative modeled expiry with
independent clock epochs/rates, real ExposedThing policy/mapping/dispatch order,
scope preservation, sixteen-slot backpressure, original-deadline expiry,
clock/protocol refusal, one-time collection and receiver/owner/supervisor loss.
Repeated complete/retire cycles verify bounded credit. These tests use explicit
clocks and synthetic request principals; they qualify neither actual host clocks
nor authenticated transport.
Native input tests cover both scalar roles, generation/counter/clock refusal,
unchanged failure outputs, actual allocation refusal and original deadlines.
Paired codec tests pass two BEAM probes through native decoding and two native
clock samples through the actual BEAM decoder, preserving zero/maximal time
and identity widths. The separate SDK case exchanges two samples via reserved
control output while an actual SDK read holds the stack lock, preserves request
credit and completes only after result input. These cases establish exchange
ownership rather than clock-rate qualification or authenticated bootstrap.

The [live software run](../provenance/authenticated-bridge-2026-12.md)
separately exercised authenticated dispatch and subscription delivery.
A delayed read failed and its handler retired without approval. The next
read succeeded. The installed controller checks used the same server
and checked time namespaces on each startup. Certification and installed
ecosystem acceptance remain separate.
