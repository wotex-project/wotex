# Wotex Runtime completion contract

Plan `WRT-C@1.9.3` governs package `wotex_runtime 0.1.0`. It defines durable
requirements, not mutable approval or progress. Requirement changes need review
and a plan revision; historical Git content remains immutable. The normative
catalogue is `docs/packages/wotex-runtime/specs/catalogue.yaml`.

## Ownership and compatibility

Wotex owns Web of Things values and terminology; Runtime owns only the listed
ConsumedThing/ExposedThing mechanics. The consumer owns policy, canonical
Property/Action/Event truth, persistence, credentials, transports, deadlines,
supervision, overload, recovery and physical effects. No application callback,
database, framework, global registry, scheduler or transport implementation may
be introduced as a completion shortcut.

The Mix package declares `wotex ~> 0.1.0` and Elixir `~> 1.18`.
`WOTEX_PATH_DEPS=1` is local development proof, not proof that the declared
registry graph installs. Record exact core/source digests. Every Elixir/OTP
pair claimed needs explicit evidence; one machine does not prove the whole
dependency range. Package, specification and evidence versions are separate.

## Stable work packages

| ID | Prerequisites | Deliverable | Acceptance |
|---|---|---|---|
| WRT-C01 | WRT.01–03, core value contracts | Operation, value, error and ownership behavior review | Supported and unsupported operation families, admitted values, port errors and passive loading verified through public behavior |
| WRT-C02 | WRT-C01 | [ConsumedThing/subscription hardening](WRT-C02-runtime-hardening.md) | Raised/exited/malformed callbacks, result identity mismatch, invalid receiver/options, receiver death, concurrent stop, restart, forced kill and cleanup failure tested |
| WRT-C03 | WRT-C01 | [ExposedThing boundary proof](WRT-C03-exposed-thing-boundary.md) | Inbound Form/policy/schema checks assigned to consumer; invalid routing invokes no handler; concurrent callbacks and exception propagation proven |
| WRT-C04 | WRT-C02, WRT-C03 | [Independent reference consumer](WRT-C04-reference-consumer.md) | Exact archives; zero/one/multiple subscriptions, shutdown budgets, explicit ports and aggregate negative cells |
| WRT-C05 | WRT-C04 | [Release evidence dossier](WRT-C05-release-evidence.md) | Package contents, dependency closure, docs, license/security and compatibility inputs are complete and internally consistent; gates evaluate the dossier separately |
| WRT-C06 | WRT-C05 | [Stable API decision](WRT-C06-stable-api.md) | Retained public fields/errors/defaults, compatibility vectors and migration notes; all claimed cells proven |

WRT-C02 must specify bounds before implementation: request/metadata cardinality,
Form/profile selection cost, callback budgets, mailbox overload and receiver
behavior. Each bound needs threshold/over-threshold tests and allocation
evidence. Consumer-owned limits must not be relabelled package guarantees.

WRT-C04 includes protocol bindings backed by external native SDK processes.
Their owning specifications define executable admission, bounded IPC, SDK
storage and protocol interoperability. Runtime integration proves the common
owner and result boundary: callback-worker handoff, owner death during opening,
shared-connection isolation, native failure, late delivery and deadline
propagation. Those tests belong to the binding's independent consumer suite;
Runtime retains its protocol-independent transport behaviour and does not
acquire an SDK dependency or native process manager.

## Optional implementation delivery

WRT.04 at 1.2.1, WRT.05 at 1.2.1 and WRT.06 at 1.5.1 are optional contracts
with specified APIs and receipt formats.
The [installed checks](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-runtime/provenance/portable-implementation-2026-12.md)
cover admission, lifecycle and the bounded codec. The [provisioned BlueZ target](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-ble/provenance/provisioned-bluez-2026-12.md)
exercises two owners on a private service. The [Modbus comparison](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-modbus/provenance/installed-register-2026-12.md)
uses independently implemented C++ and Rust decoders. Keep the BEAM
default. Production deployment, new targets, physical behavior and
independent consumer adoption require separate evidence.
WoTEx is unreleased. Existing WRT.01–03 APIs/defaults are not
frozen. Revise their owning contracts and affected callers when the design
requires a change. Optional delivery does not make descriptors mandatory or
establish implemented bindings through documentation alone.
The [platform decision](https://github.com/wotex-project/wotex/blob/main/docs/architecture/portable-delivery-decision.md)
and [delivery programme](https://github.com/wotex-project/wotex/blob/main/docs/architecture/portable-delivery-plan.md)
own the cross-package sequence. Runtime owns the pure values and codec semantic
boundary; protocol bindings retain process custody, IPC, hardware and session
meaning. Root artifact tooling remains provisioning-only. No Runtime SDK or
OS-process manager dependency is added.

| ID | Prerequisites | Deliverable | Acceptance |
|---|---|---|---|
| WRT-C07 | Current WRT.01–03 ownership review; PD-01 | [Specified admission API and receipts](../specs/WRT.04-implementation-admission.md), local schema and negative vectors | A01–A07; specified constructors/records, passive admission/plan, exact identities, current trust/policy, bounds and safe refusal; ordinary consumption needs no descriptor |
| WRT-C08 | WRT-C07; first opting-in native binding contract | [Lifecycle values and binding integration](../specs/WRT.05-implementation-lifecycle.md) | L01–L08; generation fencing, explicit drain, unknown effect, owner-loss custody and cleanup; no stream continuity inferred from restart |
| WRT-C09 | WRT-C07/C08; explicit registered codec contract | [Inert codec profile](../specs/WRT.06-bounded-codec.md) | C01–C06; canonical values, independent process implementations, no effects, actual budgets and fault cases; data-only comparison passes usefulness gate before executable expansion |

Public Elixir API names, types and receipt formats are specified in WRT.04–06.
Implement them with matching public documentation; a design correction changes
the specification/catalogue first. Planned vectors and schemas are not executed
evidence. Promote each specification only after its own complete obligation
set and real integration pass; leave unavailable platform, independent
adoption and physical evidence explicitly unproven.

For a native activation, compare the independently observed entrypoint,
deployment, closure and enforcement with the current decision and the
owner's pinned plan and generation. Check each substitution separately
before acquisition. A successful comparison still requires the binding
to retain custody of the verified bytes through execution.

Reject inconsistent admissions even when a test recomputes every affected
record digest. Check that the schema validator receives no call. In an
isolated archive consumer, verify Runtime declares OTP `:crypto`, bind an
explicit registration to the installed BEAM inventory, compare zero, one
and two registrations and trace worker starts. Changed or expired decisions
must start zero decoder tasks. A current decision must start exactly one.
Keep simulated receipt validation separate from the installed consumer's
update test. Use two ephemeral Ed25519 keys, a fixed root and supplied time.
Verify both signatures before admission. Return an accepted decision only
after the new version and receipt digest have been written synchronously and
renamed into place. A fresh reader must recover that exact decision after
the writer exits. A denied policy or storage failure must leave the previous
version intact. Production trust and rollback storage remain consumer-owned.

Exercise the public replacement decision in both modes. Keep each
admission paired with its own lifecycle, verify the new generation and
recheck policy before committing the route. An exclusive resource needs
confirmed release of the previous generation before startup.

In a fresh archive consumer, hold an old-generation decoder call while a
qualified candidate handles a new request. Reject failed, stale and revoked
candidates without switching. Confirm actual worker and supervisor death.
Exercise a separate BEAM transport with a local store, including a denied
open, format mismatch, exclusive acquisition, forced owner death during a
write and a refused reopen. Verify that cleanup diagnostics never erase
uncertainty about an earlier effect and that the file records one append.

Check the public executor arguments before any process or port handoff.
Use missing Call fields with a substituted key, a changed Plan and exact
and one-over bounds for the input and metadata. Compare direct BEAM and
facade refusals. Invalid data must invoke neither current-input nor clock
callbacks. Exercise the public preflight in a fresh installed consumer.

Start two independent observations on one borrowed BEAM event manager.
Use the public lifecycle values, a single report credit per handle and
fresh credential resolution. Exercise concurrent progress, explicit drain,
forced death before and after handoff, a revoked pending report, a sequence
gap and replacement under a new generation. Check the remaining handlers
and the exact owner and opening worker exits. The manager must survive both
clients. Only record local cleanup after observing handler removal.

Exercise each optional error identity both alone and together. Admit absent
or current fields and reject a foreign descriptor, scope, instance or
generation without echoing it. Use the same frozen JSON vectors in a fresh
consumer against both extracted libraries. Check complete result identity,
literal canonical bytes, permanent refusals and worker exit for two
independent instances. Reject a changed contract and an oversized request
with zero task starts, then admit exactly 65,536 bytes once.

Exercise a paused caller while a worker clock callback spans timer expiry.
The decoder must remain unentered. Regress the supplied clock before entry
and again between entry and output, including a one-microsecond reversal.
Require rejection of both values and deterministic refusals. Check that
equal readings inside the budget succeed and the supervisor empties.

The trusted BEAM executor charges one VM timer from before supervised startup
through output admission. A separate custodian handles owner loss and expiry
while startup is stalled, gates actual decoder entry with current admission and
the original clock/budget, and confirms startup/worker termination within the
admitted cleanup limit. An unresolved queued start returns cleanup_unconfirmed;
remote supervisors are refused. This is local trusted-task custody, without
native process enforcement or VM isolation. The
[task custody record](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-runtime/provenance/codec-task-custody-2026-10.md) binds executed
regressions, selected caller/archive checks and exact source/artifact identities.

For the process-codec binding, compare encoded requests with literal v1
frames at the admitted limit including LF. Use an independent call trace to
check that a one-byte shortfall prevents Base64 expansion. Exercise both
a tighter policy and a tighter descriptor, then split a single reply at
every boundary. Reject even an incomplete second frame. Check retained
binary storage after consuming a large batch and verify the installed API
in an isolated consumer without granting a native process any privileges.

The [generic exact JSON decoder](../specs/WRT.06-json-values-v1.md) is an owned
WRT-C09 addition. It is a pure fixed-format implementation of the existing codec
port with independent literal vectors and registered BEAM execution evidence;
it does not supply transport/session custody or close independent native
implementation and process-memory qualification obligations.

## Five evidence gates

Each gate records exact source/dependency tree or archive digest, command,
configuration, vector identities, result and limitations. No gate requires an
automated push, tag, release or registry publication.

After cloning the repository and running `mix setup` at its root,
`mix pkg wotex-runtime check --no-retry` (equivalently
`WOTEX_PATH_DEPS=1 mix check --no-retry` run from `packages/wotex-runtime`)
is the default developer gate and the repository-level gate. It compiles with
warnings as errors, checks formatting, dependency audits, Credo, Doctor,
documentation, coverage, Dialyzer, the boundary scan and the package archive.
The fast loop is `mix pkg wotex-runtime test` and
`mix check.fast --package wotex-runtime`. Reference-consumer and compatibility
evidence remain explicit lanes recorded separately.

| Gate | Required evidence | Does not establish |
|---|---|---|
| `repository_green` | `WOTEX_PATH_DEPS=1 mix check --no-retry` from `packages/wotex-runtime`: compiler warnings, formatter, dependency audit, Credo, Doctor, documentation, coverage, Dialyzer, boundary and archive checks; the repository-level gate and CI lanes discharge it; report failures | Independent dependency installation or integration |
| `archive_consumer_green` | `bin/check_package.exs`, run by the repository-level gate and CI lanes: a separate minimal Mix consumer installs the exact archive and exercises one supported success plus typed error through public API, with no live source; a build without path overrides is recorded separately | Full lifecycle behavior |
| `reference_consumer_green` | WRT-C04 tests against that archive, explicit ports and real supervision | External protocol certification or production acceptance |
| `public_release_candidate` | Prior gates, metadata/license/security, docs links, dependency installation and standards audit; no tracker/secret in archive | Publication permission or stable API |
| `stable_api_candidate` | WRT-C06 compatibility matrix; supported-cell ambiguity closed; advertised bounds/recovery evidenced | Compatibility forever or universal WoT conformance |

`bin/check_package.exs` installs both unpacked archives as local path
dependencies and compiles them in a fresh consumer build. It resolves the
remaining dependencies and checks the resulting lock in a separate Mix
invocation. Registry-only installation and the WRT-C04 reference consumer
are separate evidence.

For cross-platform replay, run the same consumer against each explicitly
pinned pair. Check both pins and the Hex envelopes, then compare Runtime
members with the exact source bytes. Compile the pair in the consumer.
Require the expected number of tests without skips or exclusions and
verify that both library applications stay stopped. Record each archive
hash and consumer lock separately, even when extracted source is identical.

## Standards-claim matrix

| Claim | Exact authority | Executable evidence | Boundary |
|---|---|---|---|
| Named operations and Form mechanics | TD 1.1 Recommendation 2023-12-05 | `consumed_thing_test.exs`, `form_selector_test.exs` | Explicit profile/Form cells only |
| Nine Thing-level operations | Same TD, top-level Forms; WRT.03 | ConsumedThing/ExposedThing/FormSelector tests | Binding support separate |
| Consumer-owned subscription lifecycle | WRT.01 | `subscription_test.exs` | No durability, automatic recovery or guaranteed remote cleanup |
| ExposedThing dispatch | WRT.02 | `exposed_thing_test.exs` | No selected inbound Form or policy authority |
| WoT Scripting API | Note 2023-10-03 | No full conformance suite | Guidance only; no JavaScript API claim |

Tests above are under `test/wotex/runtime/`. Standards dates identify the
repository engineering baseline, not fresh revalidation of every source.
Broader claims need revision-specific assertions and positive/negative vectors.

| Claim dimension | Current status | Promotion evidence |
|---|---|---|
| Value support | Runtime request/result/context/error and subscription values are covered by named repository tests | WRT-C01/02 close every public value and malformed boundary |
| Operation support | Only the exact WRT.01–03 operation cells are implemented | Positive/negative vectors per operation and admitted binding profile |
| Independent interoperability | Not established | WRT-C04 reference consumer against the exact archive |
| Profile conformance | Not established | A separate revision-pinned profile assertion corpus |
| External certification | None | External certification artifact; no internal gate substitutes for it |

## Remaining-claim ledger

| ID | Unsupported or unproven claim | Required closure / owner |
|---|---|---|
| WRT-R01 | Hard bounds across nested terms, callback latency and all consumer/transport mailboxes | Consumer overload and binding contracts; Runtime only bounds its listed admissions and optional receiver-mailbox check |
| WRT-R02 | Credential isolation outside Runtime-normalized errors and telemetry, including opaque configuration and trusted consumer callback code | Consumer custody and execution boundary; Runtime is not a sandbox or secret-memory erasure mechanism |
| WRT-R03 | Identity correlation inside a binding's native or remote exchange | Binding contract and WRT-C04 integration; Runtime rejects substituted request id or operation on its public transport-result boundary |
| WRT-R04 | Full selected inbound Form/schema validation | WRT-C03 consumer-server contract, not current route lookup |
| WRT-R05 | Exactly-once delivery, remote cleanup or physical effect | Explicit nonclaim; consumer durable semantics |
| WRT-R06 | Clean registry installation/full platform range | WRT-C05 dependency and runtime compatibility proof |
| WRT-R07 | Full Scripting API/WoT conformance | Out of declared scope; new contract required |
| WRT-R08 | Local notes excluded from distribution | Inspect every candidate archive and reject any `docs/` member, including local `docs/tasks/local/wotex-runtime/` state |

## Local completion memory

Optional mutable state belongs only under the ignored root
`docs/tasks/local/wotex-runtime/`, never in Git, catalogue, plans,
specs, tests, package archives or ExDoc. Schema: `schema_version: "1.0.0"`, `package`,
`source_commit`, `dependency_digests`, and `items` keyed by WRT-C/WRT-R IDs with
`state`, `evidence`, `limitations`, `next_action`. Evidence records name gate,
command, result and artifact digest; unknown is not passed. No scheduler,
worker claims or cross-repository authority belongs here.

Package inputs allowlist code, `README.md`, `CHANGELOG.md`, `LICENSE` and
`NOTICE` and structurally exclude `docs/` and local state. Every candidate
archive still proves the exclusion; Git ignore alone never counts. No local tracker is needed to compile, test or
choose a normative task.
