# Portable implementation delivery programme

Plan `PD-P@1.5.8`, 2026-12-21. The original source review used
`c8c727a7c8c18fec82d80cc5ba88d246af3c67fc`. This revision targets
[WRT.04 at 1.2.1](../packages/wotex-runtime/specs/WRT.04-implementation-admission.md),
[WRT.05 at 1.2.0](../packages/wotex-runtime/specs/WRT.05-implementation-lifecycle.md)
and [WRT.06 at 1.5.0](../packages/wotex-runtime/specs/WRT.06-bounded-codec.md).
The [Runtime catalogue](../packages/wotex-runtime/specs/catalogue.yaml)
records admission as implemented. Lifecycle and codec qualification
remain separate. The [installed admission results](../packages/wotex-runtime/provenance/portable-implementation-2026-12.md#admission)
include fresh local pins, refused updates and exact deployment identities.
Production grants and target coverage belong to the consumer.

## Reader and stream boundary

The [generic profile/stream plan](generic-protocol-profile-delivery.md) separately
orders WPF/WST targets and external industrial/second consumers. It extends
reading/delivery mechanics without importing model catalogues or media engines.
This programme retains existing exact codec/lifecycle/native obligations;
profile data cannot widen their operator, payload or authority limits. Native
packetization/clock work stays protocol-owned; decode/render/inference and
consumer policies require separately selected component contracts.

## Target and stop conditions

Deliver one useful optional codec seam and one useful independently provisioned
native-host profile while retaining normal library consumption. Success means
an independent consumer can select an exact implementation under explicit
trust/policy without rebuilding its host, and receives honest refusal,
continuity and effect outcomes. No general installer, registry, marketplace,
application root or dynamic BEAM loader is needed.

The [decision](portable-delivery-decision.md) allocates ownership. The
[research gaps](../research/portable-delivery-gap-analysis.md) state the reviewed
facts and uncertainties. Runtime's [completion contract](../packages/wotex-runtime/plans/wotex-runtime-completion.md)
owns the package's optional work. WoTEx is unreleased; implementation may revise
existing APIs when required by the design, updating their contracts and callers.
The specifications define the intended APIs/receipts before implementation.
Source and execution evidence remain separate from publication or API stability.

| Stage | Dependencies and owner | Concrete deliverable | Acceptance / stop condition |
|---|---|---|---|
| PD-01 | Current source, package owners | Trace Runtime -> one HTTP adapter, Modbus byte mapping, and BLE persistent host; public entry points/callers, qualified cells and exact deployments | `mix def`, `mix refs`, `mix impact` when checkout is prepared; read owning guidance; name real replacement requirement and data-only counterexample; stop external-host expansion if no consumer value |
| PD-02 | PD-01, Runtime | WRT.04 specified public values/receipt formats and negative vectors | Implement A07 signatures/records; parser bounds, execution-version checks and current-policy checks pass; no I/O/start side effects; revise current APIs/callers where needed without making descriptors mandatory |
| PD-03 | PD-02, Runtime + protocol owner | WRT.06 codec algebra and trusted BEAM adapter for an explicitly chosen Modbus value mapping | Compare a data-only mapping update first; if data meets the requirement, retain data and do not add executable delivery for that case |
| PD-04 | PD-03, independent codec implementers + consumer | Exact `process-codec@1.0.0` host and two independently written language implementations of the same registered codec | Full success/refusal/canonical-byte vectors and process fault tests prove the already specified API/wire contract; exact closure, custody and resource limits pass; no same-VM fallback; any necessary design correction revises the specification |
| PD-05 | PD-02, WRT.05, BLE + independent consumer | Provision an exact existing BlueZ executable/guardian closure and optional lifecycle metadata; retain its package-specific IPC | Update WBL specification/catalogue before profile implementation; immutable deployment, denied privileges, two owners, uncertainty and stop/reopen gap tests pass; no active-device health probe before old custody is released |
| PD-06 | PD-04/05, consumer update verifier | Explicit local-pin and verified-update integration | Offline pinned start; expired/revoked/rollback metadata and missing trusted clock fail new update admission; signing/root policy is consumer-owned; no native hash relabelled a signature |
| PD-07 | Relevant prior stage, Lab/reference consumers | Clean offline consumer against exact package/executable artifacts, with no live workspace resolution | Zero/one/two instances, owner death, candidate failure, cleanup and changed implementation without host rebuild; record target/dependencies and unresolved physical cells |
| PD-08 | PD-07, maintainer | First-release API documentation, archive evidence, supported/unsupported profile matrix | Every advertised cell has current exact-input evidence; catalogue reflects source implementation, evidence/adoption separate; release/publication remains human-only |

PD-04 and PD-05 solve different problems. Completing either does not prove the
other. No protocol is added to the shared native inventory before its own
source/build/profile and target contract is accepted. Root tooling remains a
provisioning caller, not a runtime library dependency. Common custody code is
not extracted until two real protocol owners demonstrate equivalent needs.

## From research questions to acceptance tests

The numbers below refer to the twelve
[original acceptance criteria](../research/runtime-extension-architecture.md#required-tests-and-acceptance-criteria).
The [gap analysis](../research/portable-delivery-gap-analysis.md#gap-and-disposition-matrix)
explains why the work is split between admission, replacement and decoding.
The [Runtime completion contract](../packages/wotex-runtime/plans/wotex-runtime-completion.md#optional-implementation-delivery)
assigns these tests to WRT-C07–09. The stages above own the integration work.

| Criteria | Stage and specification | Evidence required to proceed |
| --- | --- | --- |
| 1, 4 | PD-01–02, WRT.04 A01–A02 | Run an ordinary BEAM binding without a descriptor. Parsing supplied data must neither load a selected implementation nor start a process or network request. No discovery service is required. |
| 2, 3 | PD-02, WRT.04 A02–A07 | Reject duplicate or unknown required fields, incompatible versions, wrong payload or target, revoked trust and denied permissions before acquisition. Check credential refusal at the consuming binding. |
| 5, 6 | PD-03–04, WRT.05 L01–L04 and L07–L08, WRT.06 C01–C06 | The consumer supervises an explicit owner. Check framing, correlation, budgets, cancellation, crash and cleanup. An inert decoder has no device health or session authority. Test those separately in PD-05. |
| 7 | PD-04–05, WRT.05 L04–L08 | Fail a candidate before cutover, drain and fence the old generation on success, surface stream loss and withhold a write reply. No automatic replay. An exclusive resource requires release before a fresh open. |
| 8, 9 | PD-05–07, WBL.07 B01–B04 and WBL.08 | Compare a real BEAM binding and an explicitly provisioned BlueZ target. Reuse [native artifact identities](native-artifact-contract.md) and verify the installed executable, guardian, loader and permissions before any device access. |
| 10 | PD-03–07, ACT-VALUE | Compare data, BEAM and process alternatives against the same preregistered workload. Record target build effort, dependency changes and the cost of replacing one decoder. |
| 11 | Deferred under WRT.06 C06 | A later WASM proposal must identify the binding, run the same vectors and justify a measurable benefit before adoption. |
| 12 | PD-07–08, owning catalogues | Bind archive and execution receipts to the tested inputs. List software, host privileges, physical hardware and independent adoption separately for each advertised target. |

## Order of the remaining work

1. **Keep the data-only control.** The
   [two installed readers](../packages/wotex-routines/provenance/installed-measurement-2026-12.md)
   handle a new pressure mapping with existing operators. Adding a reader
   definition alone does not justify installing code.
2. **Qualify the decoder independently.** Use
   [WMB.09](../packages/wotex-modbus/specs/WMB.09-register-codec.md)
   for the packed-decimal value,
   [WMB.10 P05–P06](../packages/wotex-modbus/specs/WMB.10-process-codec-owner.md)
   for the installed Host and
   [WMB.11](../packages/wotex-modbus/specs/WMB.11-independent-register-codecs.md)
   for the C++ and Rust references. The
   [recorded replay](../packages/wotex-modbus/provenance/executable-evidence.md#installed-host-replay-on-2026-12-19)
   compares completed exchanges. The
   [live installed comparison](../packages/wotex-modbus/provenance/installed-register-2026-12.md)
   exercised both decoders on Linux AArch64 under the P07 limits.
   Both matched the BEAM results. Both had higher median startup
   and decode times. Keep the existing default. Production selection
   still needs advisory review and an independent consumer requirement.
3. **Qualify the stateful host separately.** First revise
   [WBL.07](../packages/wotex-ble/specs/WBL.07-native-backend.md) and its
   catalogue to identify a specific pre-provisioned target, the immutable
   execution path and the consumer's enforcement evidence. Then run the
   PD-05 two-owner, interruption and denied-privilege cases. The
   [scripted ownership checks](../packages/wotex-ble/provenance/installed-ownership-2026-12.md)
   and the [no-replay check](../packages/wotex-modbus/specs/WMB.06-wotex-integration.md)
   supply failure cases to repeat. Neither grants permission on that target.
4. **Revalidate each replacement.** Run the PD-06 refusal cases against
   the consumer's pinned and verified-update modes. The
   [concurrent update checks](../packages/wotex-runtime/provenance/concurrent-updates-2026-12.md)
   cover a particular store. Repeat with the actual trust source, clock,
   restart behavior and rollback store before PD-07. Recovery requires a
   fresh decision for the retained bytes and a new generation.

## Preregistered experiments

Before implementation, the consumer records workload, target and go/stop
criteria in its own evidence inputs. The codec experiment compares data-only
mapping, trusted BEAM decode and process decode for the same bounded bytes,
success/refusal distribution and concurrency. Measure end-to-end latency,
throughput, peak memory, startup/cold cost, update effort and installed closure.
Numeric performance thresholds come from that consumer's requirement, never
from arbitrary scores in research. This plan does not execute benchmarks.

The native experiment compares source-bundled and pre-provisioned exact BlueZ
host closures on the same supported target. Prove clean offline installation,
explicit start, no device access before admission, immutable path deployment,
owner-specific notification custody, restart loss and unknown write effects.
Virtual/software evidence is labelled separately from physical Bluetooth
qualification. No Linux result establishes macOS or firmware support.

| Gate | Required proof | Failure disposition |
|---|---|---|
| `ENG-PASSIVE` | Loading library/data/descriptor starts no transport or child and reads no ambient configuration | Fix boundary before any promotion |
| `ENG-CODEC` | Independent identical outputs/refusals under concrete grammar/budgets; no I/O during decode | Refuse codec profile; retain existing decoder |
| `ENG-CLOSURE` | Verified exact executable, guardian, loader/dependencies and target from clean offline deployment | Refuse artifact; explicit source path remains independently qualified |
| `ACT-CREDENTIAL` | Per-interaction resolution, denied grant refusal, secret canaries across public surfaces | Refuse profile; redaction declarations alone fail |
| `ACT-SESSION` | Old generation fenced, owned cleanup, explicit stream gap, exclusive store handling | No replacement claim |
| `ACT-EFFECT` | Cancel/lost response never causes mutation replay or canonical-success inference | No admission regardless of convenience |
| `ACT-MULTI` | Two configured instances do not share handles, policy or lifecycle; shared daemon effects disclosed | Separate instances or refuse shared profile |
| `ACT-VALUE` | Named replacement avoids host rebuild/conflict and meets preregistered workload costs | Keep library/data/bundled host; stop loader expansion |

## Evidence and validation

Each future evidence receipt MUST name repository commit and dirty-input
digests if any, owning package path, specification/binding/protocol versions,
descriptor/configuration identity, package archive and executable build/payload
identities, target/system/loader closure, trust/policy revisions, commands,
vectors, result and limitations. Never record reusable credentials or private
consumer data. Evidence belongs to owning `priv/`/test fixtures and package
provenance, not a central mutable worker tracker. Changed inputs make old
evidence stale; rerun the owning check.

For implementation, use the monorepo workflow: focused package tests, fast
package gate, and Dialyzer when types/callbacks change. Before committing code,
`mix check` selects changed packages and their dependents. Native lint/full
native gates apply only when native source changes. Explicit software/native
builds, independent interoperability, containment, hardware and benchmarks
need their documented invocation and prerequisites; they are not implied by a
documentation update. Documentation changes require current catalogues,
resolving links and accurate ExDoc references, not all application suites.

Do not implement OCI or WASM during PD-01–08. An OCI carrier requires a later
versioned media-type/local-layout/import contract and must preserve native
identities/trust. A WASM experiment requires WRT.06's pinned binding obligations
and independent measured value. Neither is a dependency for the accepted local
artifact and trusted BEAM paths.
