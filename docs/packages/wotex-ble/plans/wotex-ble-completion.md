# Wotex BLE completion contract

Plan version: 1.15.0. Package baseline: 0.1.0.

The [paired write check](../specs/WBL.04-software-contract.md#paired-write-observations)
extends the existing software guest. Freeze two distinct synthetic
markers and independent monitor vectors. Check truncation, duplicate or
changed opcodes, direction and connection changes. Then run the real
native host against the GDBus peer. Compare its write counts with the
local results and the guest trace in each runtime lane. A missing trace
or either missing readback fails that lane. No physical peripheral or
application-specific command is required.

The Linux build and software lanes use libdbus 1.16.6 as pinned in
[WBL.07](../specs/WBL.07-native-backend.md). Rebuild each native workspace
and rerun its checks before citing results for this pin. Reports from older
builds retain their original scope.

The [Linux AArch64 comparison](../provenance/provisioned-bluez-2026-12.md)
records B06 and B07 on two archive sets. The verified source and offline
deployments matched. Each consumer required a fresh decision after
replacement. The private service provides software evidence only.
WBL.07 source is complete. Keep distribution on hold pending advisory
review and qualify other architectures under the [runbook](qualification.md).

The [WBL.08 successor](../specs/WBL.08-write-modes-and-native-hosts.md) is partial.
Its explicit BlueZ modes, command flag/current-MTU admission and native queue
evidence are implemented through the public API, Runtime and native bridge.
The focused suite and real private D-Bus/native lane exercise these boundaries;
their [exact evidence](../provenance/write-modes-2026-10.md) does not establish
controller/RF behavior. The independent [archive consumers](../provenance/write-mode-archives-2026-10.md)
now pass passive loading, all ten behavioral cases and four assertion-only
mutation runs against exact extracted packages. Continue with installed BlueZ
qualification and the explicitly selected CoreBluetooth host and installed
Mac lifecycle/readiness corpus. WBL08-T1–T5 remain the complete obligations.

Use the [installed CoreBluetooth procedure](qualification.md#installed-corebluetooth)
to exercise the [nine Mac cases](../specs/WBL.08-corebluetooth-host-v1.md#installed-mac-cases).
Check the runner independently with the C++ process peer. Require no launch
on an altered plan, no write after a mismatched baseline, a single attempted
command on lost submission, and refusal of false denial, the wrong terminal
cause and missing cleanup. Only a separate witnessed run on the intended
controller can close the installed cases.

For both persistent backends, hold the first call or a successful write
reply ahead of a participant exit. Inspect the independent peer's input.
A canceled queued command must be absent. Preserve the active write's
uncertainty when the owner or the connection is lost. After a queued caller
exits, verify that a live caller can still check the same session's health.

For CoreBluetooth, queue a subscription behind a submitted write and
pause delivery. Put the write reply ahead of caller or receiver loss.
Check the write result, unchanged wire sequence, released reservation
and absence of a native subscribe request. The session must remain usable.

The [CoreBluetooth operation contract](../specs/WBL.08-corebluetooth-host-v1.md)
and portable native component now supply mode/length/readiness admission,
ticket-bound callbacks, an original deadline and confirmed-retirement gating.
Check expiry before the first call and hold the initial request,
verification, ready, open and discovery receipts in the
CoreBluetooth connection with the independent native process peer.
Interrupt the owner and initiating caller separately at each step.
Check that no later startup request or session follows and that each
launched peer retires. A held verification must start no native process.

Fourteen independent scripted-port cases pass in ordinary and sanitizer builds.
The framework-linked SDK owner now implements explicit permission/pairing entry,
bounded complete discovery, per-mode SDK submission and actual callback/object
retirement. Thirty-two injected-selector/API cases join the fourteen operation cases.
The native process now implements revision-1 bounded IPC, reserved nonblocking
output, original deadlines, exact generation/route validation and joined close.
Its explicit offline macOS builder embeds usage metadata, audits the binaries,
probes closed-input startup and refuses altered artifact reuse. Ten independent
process cases and three build cases cover these source paths. The explicit
public Client now joins pure private Peer/discovery values, bounded session
ownership, typed reads, both write modes and point Runtime operations. Thirteen
Client cases use an independent process peer and the production Host loop;
the [Client record](../provenance/corebluetooth-client-2026-10.md) binds actual
commands, committed source and limits. Native notification ownership now uses
the actual SDK toggle/state/value selectors, explicit mode selection, one
control deadline, sixteen live streams and 64 shared report credits. Early
reports wait for establishment; cumulative acknowledgement and retained stopped
credit prevent unbounded delivery. The literal mode/control corpus and eight
notification case families exercise that SDK seam; the
[SDK notification record](../provenance/corebluetooth-notifications-2026-10.md)
binds the executed inputs and limits. The Host now joins notification RPCs,
exact binding/sequence checks, a bounded callback inbox and per-stream transmitted
credit/retirement. Twenty-five process cases include full stdout pipes,
untransmitted acknowledgements, concurrent reports and conservative write results
during close. A production SDK Driver case traverses start/report/ack/stop through
real pipes against injected framework selectors. Public Client and Runtime
receiving now retain exact native binding, a bounded per-stream credit ledger,
explicit public handle claim and receiver-owned delivery. Cancellation validates
the native retirement barrier; active point control or lost delivery ownership
ends the generation with conservative write evidence. Real Runtime Property/Event
cases preserve backend-specific metadata and close their private sessions.
The [public receiving record](../provenance/corebluetooth-receiving-2026-10.md)
binds 27 Client and five pure stream cases, the owning fast gate and exact archive
compilation. Its source-qualified software result leaves installed behavior open.
An owned IOKit observer now acknowledges sleep queries without veto, retires the
generation on sleep/wake and detaches its notifier/port/connection on the SDK
queue. Seven power case families include partial registration, post-registration
deadline/permission changes, point/stream retirement, cleanup faults, independent
owners and production Host pipes. Independent CoreBluetooth archive consumers
now pass eighteen baseline cases across separate Client and Runtime projects:
two passive-loading cases, two actual native builds and fourteen behavioral
cases. Six isolated semantic mutations fail through assertions with zero harness
errors. The C++ peer imports only the archive's JSON syntax parser; public APIs
and literal trace expectations supply the behavior checks. Both extracted trees,
native builds and peer processes are removed before lane completion. Continue
with installed Mac lifecycle/readiness and BlueZ controller qualification. These
software cases establish no actual permission/peripheral or RF result.
The [CoreBluetooth archive record](../provenance/corebluetooth-archives-2026-10.md)
binds those consumers, exact artifacts, mutation outcomes and complete cleanup.
The [December software record](../provenance/corebluetooth-software-2026-12.md)
binds both macOS runtime lanes to fresh binaries, the single-case probe checks
and thirty installed consumer cases per lane. Physical qualification remains
open.
The [system-power record](../provenance/corebluetooth-power-2026-10.md) binds the
observer source, exact C API/selector tests, actual build and unexecuted installed
qualification.
The [native notification IPC record](../provenance/corebluetooth-notification-ipc-2026-10.md)
binds the Host delivery separately from the public receiving entry.
The [native process/build record](../provenance/corebluetooth-host-2026-10.md)
binds their exact source, archive and executed checks.

Graduate this library independently. Acceptance requires typed values and
conversion, exact-revision protocol rules, Form mapping with extension
preservation, structured errors, explicit OTP ownership and cleanup, neutral
telemetry, unit/property/malformed-frame/lifecycle tests and an independent
protocol peer software interoperability lane. Physical-device validation is
separate and does not block the defined software milestone.

A compatibility adapter exposes `capabilities/0`, `connect/1`, `send/2`,
`receive/2`, `disconnect/1`, `health_check/1`, `subscribe/2`, `unsubscribe/2`.
Wire acknowledgements never establish application truth. Unsupported operations
return an explicit error or the documented optional `:not_supported` sentinel.

Consumer policy, deployment and publication are outside this package.
The source, specifications and evidence contain no consumer-specific metadata.

## Evidence rules

Every advertised behavior must name executable tests and exact standard
revisions. Negative responses and timeouts fail interoperability assertions.
Hardware tests require explicit target configuration; default tests never
contact a physical target. An injected response simulator proves adapter contracts only. Real upstream
software stacks using virtual controllers/radios can prove the explicitly
labelled software interoperability cells; they do not prove physical RF behavior.
Mutable audit notes remain in the ignored root `docs/tasks/local/wotex-ble/`; this document is a
durable acceptance contract, not a progress tracker.

The concrete software scope, API and state-machine decisions are in
[WBL.01](../specs/WBL.01-library-contract.md) and
[WBL.04](../specs/WBL.04-software-contract.md). Follow the
[ordered implementation sequence](software-implementation.md) for required
software fixtures, vector traceability, validation and local commits.

Apply [the WBL-C03 deadline](../specs/WBL.01-library-contract.md)
at both ends of a persistent BlueZ call. Suspend the BEAM connection before
admission and after the peer records a write. Verify finite results for
lookup, discovery, health, read, both write modes, pairing, subscription and
close. Inspect the peer's input after resuming for late requests or replay.
The [installed ownership checks](../provenance/installed-ownership-2026-12.md)
cover both supported toolchains with scripted peers. Their results apply to
the recorded archives and do not qualify a controller.

The mandatory target also includes [WBL.05 standalone API and preservation](../specs/WBL.05-standalone-client-and-preservation.md).
The ordered software plan assigns its N requirements and concrete F cases to
implementation packages; parsed fixtures and scenario identifiers alone do not
accept those packages.

The [WBL.06 integration contract](../specs/WBL.06-wotex-integration.md) and
[versioned catalogue](../specs/catalogue.yaml) are also mandatory. Acceptance
requires both native protocol workflows and supported cells through public core/Runtime
APIs. Dependency artifacts and local source evidence remain separately identified.

The [WBL.07 native backend contract](../specs/WBL.07-native-backend.md)
requires a first-party compiled Port and Mix/ExUnit software tooling.
For [B06](../specs/WBL.07-native-backend.md#wbl-b06-installed-bluez-comparison),
compare the production host built from source with the same host
installed from an exact, offline Linux AArch64 bundle. Require a
closed loader inventory, independent operation counts, real bus
denial, two owners, an uncertain write, a fenced stream gap and
observed retirement. Exercise an actual bus policy refusal and the
same error name sent by a service. Only the daemon denial may
produce `not_authorized` from that name. Verify zero service calls
for the denied discovery. Record this software result separately from
controller and device evidence.

Use the B06 assembly check to compare two bundles and their verified
system closures. Require the exact three comparison records alongside
all four production files. Keep the approved assembly digest separate
from the cache. Record the original B01 manifest digest and the test
source revision. Stage the same approved payload
from the verified source build and the offline cache into separate empty
volumes. On each read-only deployment check the entire payload and system
closure before launch. Observe the actual host and guardian file mappings,
parentage and retirement. Exercise the negative controls in B06 in separate
throwaway copies. A successful assembly alone cannot qualify deployment.

Follow the installed procedure in `test/interop/provisioned/README.md`.
Use an independent decision for each archive set, verify actual refusals
before opening a valid route and run every case from both deployments.
Record the peer's method counts, Port starts, process mappings and lock and
module digests for each run. Include the release disposition and any open
advisory review alongside the observations.

Use a separate [B07](../specs/WBL.07-native-backend.md#wbl-b07-installed-update-decisions)
run for verified updates. Test two actual signatures, unavailable trust,
retained rollback state, advance during a live session, rejection at handoff,
explicit replacement and revocation after a consumer restart. Keep release
authority and operator key custody outside the package. Compare the
second receipt in the two fresh processes and confirm exactly three reads
and no writes across the switch and restart.

Verify the mode of every output against the production inventory. Check
the exact loader paths in the native build and refuse missing, extra,
unanchored, empty or duplicated paths before the ready probe.
For persistent BlueZ, check expiry before the first call. Hold the initial
request and successful verification, ready and open receipts
at the connection. In separate cases stop the caller and the explicit owner
before accepting each receipt. Verify that startup cannot advance. Hold a
verified pair past the deadline and check that neither native program
starts. Include a remote-owner refusal before verification.

Repository-owned runtime and fixture code is restricted to Elixir, Rust, C and
C++. Python is permitted only when an immutable upstream build generator
requires it; it is not part of production or fixture execution.
