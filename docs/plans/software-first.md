# Software first, devices last

Plan version: 1.3.0. Updated: 2026-12-31. Status: in progress.

Start with a room that a developer can operate on one machine. Use real
protocol exchanges with disposable software peers throughout M1–M7. M8
is the only milestone that touches physical devices. A developer can build,
test and deploy the software without scheduling M8.

The [family catalogue](../catalogue.yaml) records implementation separately.
The software for M1–M7 is implemented. Qualification applies to the
specific versions, peers and environments actually tested. The native
[OPC UA dependency check](../packages/wotex-opcua/plans/qualification.md#openssl-release-constraint)
remains open. Physical testing belongs to M8.

## What you can run before connecting a device

| Milestone | Available software | Scope of the result |
| --- | --- | --- |
| M1 | Use separate HTTP, MQTT and Modbus peers or the loopback defaults. Exercise the [capability rehearsal](../packages/wotex-lab/specs/WLB.15-capability-rehearsal.md) for missing, split and replaced sources. | Review, wire acknowledgement, subsequent observation and physical effect are distinct. A rehearsal sends no command. |
| M2 | Run the [two-fabric bridge](../packages/wotex-matter/provenance/two-fabric-bridge-2026-12.md) with independent controllers. | Compare competing writes, group membership, scenes and recovery within the tested cluster set. |
| M3 | Check recorded packets and loopback sessions independently. Select a separate synthetic camera for [authenticated live sessions](../packages/wotex-streams/specs/WST.04-protected-camera.md). | The test checks session and packet handling. It makes no claim about an installed camera. |
| M4 | Exercise typed Method calls, Action input and output limits, Event selection and cancellation against software servers. | Preserve failed dependency checks separately from successful protocol cases. Refresh the pinned cohort when a compatible fixed release is available. |
| M5 | Run the [installed Joiner scenarios](../packages/wotex-thread/plans/qualification.md#installed-joiner-scenarios) with simulated OpenThread nodes. | Successful attachment applies to the isolated network. Verify cancellation, late results and explicit recovery there. |
| M6 | Use the simulated coordinator, serial peers and [private evidence tools](../packages/wotex-zigbee/specs/WZG.05-device-evidence.md). | A successful rehearsal leaves the corresponding physical cases unrun. |
| M7 | Use the [independent collector](../packages/wotex-lab/provenance/independent-collector-2026-12.md) and check a room in Chromium during a collector outage. | The application, CI and deployment need no monitoring stack. A consumer can choose compatible collection, storage and presentation tools independently. |

For board-specific preparation, start with the
[Pi 5 user space under emulation](../packages/wotex-lab/provenance/standards-and-dependencies.md#board-runtimes-on-the-isolated-virtual-kernel).
An existing Pi 3 has its own build and can be selected independently.
Either check uses the chosen firmware's runtime on a virtual kernel.
No other board is required.

## Build order and exit criteria

| Milestone | Build in this order | What must be demonstrated to finish |
| --- | --- | --- |
| M1 · [Multi-protocol Lab](../packages/wotex-lab/specs/WLB.13-multi-protocol-room.md) | Validate one host profile and acquire its three endpoints together. Connect the three Things through Runtime. Add the Workbench controls and failure cases. | An HTTP temperature and MQTT power sample lead to a reviewable proposal. Only approval causes a Modbus write. An independent read checks the target. Losing a peer or replacing a room cannot replay the write. |
| M2 · [Independent Matter controller](../packages/wotex-matter/specs/WMA.10-independent-bridge.md) | Qualify the controller API and installation. Add a second fabric, conditional writes, group and scene operations, then interrupted and recovered sessions. | Two Matter.js controllers observe only allowed changes. The independent client and server traces agree on conflicts, isolation, restart and fabric replacement. |
| M3 · [Live RTSP and RTP](../packages/wotex-streams/specs/WST.03-live-camera.md) | Freeze one camera profile. Test parsing from arbitrary chunks. Add the live session, then exercise it against a separate camera process. | A loopback camera delivers ordered, bounded packets and clock reports. Loss is visible. Teardown or cancellation releases the connection and buffers. |
| M4 · [OPC UA Actions and Events](../packages/wotex-opcua/specs/WOP.08-actions-and-events.md) | Prove Method routing and typed Call results first. Add native Event filtering, then Runtime subscription delivery and teardown. | A ConsumedThing invokes a Method once and receives an independent server Event. Bad arguments, wrong targets, lost replies and cancelled handles have separate assertions. |
| M5 · [Thread Joiner](../packages/wotex-thread/specs/WTH.08-simulated-commissioning.md) | Reproduce the existing two-node exchange. Add expired admission, stop, owner loss and explicit recovery on simulation radios. | Only a final SDK success followed by explicit enablement and peer agreement counts as attachment. A retired attempt cannot complete its successor. |
| M6 · [Zigbee qualification tools](../packages/wotex-zigbee/specs/WZG.04-qualification-runner.md) | Validate a private plan. Drive the existing synthetic coordinator and offline store. Verify and summarize the results separately. | A complete simulation is reproducible. Changed inputs, missing cases and failed limits prevent a pass. Physical rows stay unrun. |
| M7 · [Lab observability](../packages/wotex-lab/specs/WLB.14-external-collector.md) | Check the protected scrape and remote write path with a local receiver. Keep presentation software independently selectable. | Distinguish values, gaps and failures. Verify one writer and no host data in a room. Use Chromium to check that losing collection cannot interrupt a room or authorize a write. |
| M8 · [Physical qualification](#m8-physical-qualification) | Select individual devices and test environments only after the software work. | Record results for each exact combination of device, firmware, host and operation. Leave every unexecuted combination unqualified. |

This order sets priorities. M2–M6 use their own package fixtures and have
no dependency on Lab or one another. M7 can start from the existing thermal
experiment. Repeat it with M1 as a final demonstration, keeping the three
protocol peers separate from the metrics services. Stop collection and
confirm that an already running room can still read and close. A monitoring
failure must never grant or repeat an Action.

## Software qualification before M8

Repeat the affected checks when their inputs change. The owning
specification and catalogue distinguish source, executed cases and
adoption. Keep the existing profiles available throughout.

| Step | Scope | Independent check |
| --- | --- | --- |
| 1 | [Lab firmware](../packages/wotex-lab/specs/WLB.08-distribution-and-compatibility.md) | Use Pi 5 for the reference run. Select any other supported build independently. Check the selected bundle, live executable and reconnect reports. Keep the standalone AArch64 guest available. No software result marks a board as booted. |
| 2 | [Lab scenarios](../packages/wotex-lab/specs/WLB.15-capability-rehearsal.md) | Supply interchangeable bindings and input traces. Combine motion, ambient light, manual input and separate lamp state. Repeat with a different device arrangement. Include meter, environmental, position and media feedback where available. A disabled or missing capability grants no substitute authority. |
| 3 | [Mixed room](../packages/wotex-lab/specs/WLB.13-multi-protocol-room.md) | Select routes independently under host policy. Exercise real HTTP, MQTT and Modbus peers in isolation, including peer replacement, missing feedback and stale approvals. Retain the loopback defaults. |
| 4 | [Matter](../packages/wotex-matter/specs/WMA.10-independent-bridge.md) and [Thread](../packages/wotex-thread/specs/WTH.08-simulated-commissioning.md) | Compare separate controller and bridge traces for both fabrics and recoveries. Keep installation, simulated attachment, and independent physical commissioning as separate results. |
| 5 | [Zigbee](../packages/wotex-zigbee/specs/WZG.04-qualification-runner.md) and [BLE](../packages/wotex-ble/plans/qualification.md) | Rehearse plan execution, observation collection, missing evidence, disruption and cleanup with isolated software endpoints. Reject any attempt to promote a simulation to a physical pass. |
| 6 | [Streaming](../packages/wotex-streams/plans/wotex-streams-completion.md) | Use a separate synthetic publisher and server. Check authenticated session setup, source and timing changes, bounded delivery, loss and teardown. Keep the recorded and loopback readers usable independently. |
| 7 | [OPC UA](../packages/wotex-opcua/plans/qualification.md) and [Lab](../packages/wotex-lab/plans/qualification.md) | Recheck dependency and installation constraints, isolated collection, Chromium accessibility and recovery. Do not waive failed checks or require a dashboard, remote design service or additional browser engine. |

Use capability and operation identifiers supplied by the consumer. An
example layout does not define the set of Things, supported profiles or
transport bindings. Keep real device mappings and model-specific policies
in the consumer's custody. A test installation can omit, replace or split
devices without changing a protocol package. A replacement must establish
its own baseline and invalidate any decision bound to the former source.

Measure the package benchmarks against a recorded revision. Check the
cost of both successful and refused work, memory and reductions where
available. Repeat candidate changes under comparable conditions, preserving
ordering, limits and failure behavior. Review oversized modules by
responsibility and cover the extracted behavior before refactoring. Keep
optional software peers and firmware builds outside normal CI and deployment.

## Before implementing each milestone

1. Read the linked specification and its package completion plan. Check
   the named public calls, peer capabilities and current dependency locks.
   Compare the new success and failure cases with the existing tests.
   If a selected peer lacks a required operation, record the missing case
   and revise the pin or contract before claiming support.
2. Freeze the exact input and output examples, schema where applicable,
   negative vectors and independent expected observations in the package
   paths named by the contract. Pin tools, source, licences and builds
   before executing a peer. Keep secrets and deployment state out of Git.
3. Build the smallest successful exchange, then the refusal, loss,
   cancellation and cleanup cases. Keep defaults unchanged. Add manual
   startup and teardown instructions in the owning package as part of
   implementation. Leave a feature disabled when its prerequisites are
   absent. An explicitly requested check must report an unmet prerequisite.
4. Run focused tests and the affected package checks. Run opt-in software,
   native or installed-consumer checks separately on request, in disposable
   workspaces. Record the repository commit, package path, environment,
   fixture and binary identities, commands, results, exclusions and cleanup.
   Only matching executed results count toward the corresponding cases.
   Update package status and regenerate the catalogue through Mix.

Keep the existing Chromium CI path. The new browser checks use Chromium
only. No new browser matrix, device, simulator, collector, SDK installation
or dashboard service becomes a prerequisite for ordinary CI or deployment.
Each opt-in environment has its own startup, finite deadline and teardown.
An incomplete qualification remains visible without blocking an unrelated
package. Publishing, signing and release decisions remain with the maintainer.

## M8 Physical qualification

Begin only after M1–M7. Use explicit operator authorization, a private
inventory, a dedicated test network and a recovery procedure for each
selected target. Check host, firmware and device identity before operations.
Keep write authority separate from read-only inspection. Stop on lost
identity, unconfirmed cleanup or ambiguous mutation. Never replay a command
to establish its effect.

| Owner | Device work reserved for M8 |
| --- | --- |
| [BLE](../packages/wotex-ble/plans/qualification.md) | Installed BlueZ and CoreBluetooth controllers and peripherals, permissions, command readiness, notifications, sleep, adapter loss and replacement. |
| [Zigbee](../packages/wotex-zigbee/plans/wotex-zigbee-completion.md) | Run the private device plan, collect evidence and verify the separate physical report. Cover exact firmware, macOS and Nerves serial ownership, powered and sleepy endpoints, reporting soak, USB and power loss. Separately authorize network administration, key changes and isolated backup and restore. |
| [Thread](../packages/wotex-thread/plans/qualification.md) and [Matter](../packages/wotex-matter/plans/exposed-bridge-delivery.md) | Physical radios, deployment stores, commissioning with real devices, independent household controllers, removal and restart. |
| [Streams](../packages/wotex-streams/plans/wotex-streams-completion.md) and [OPC UA](../packages/wotex-opcua/plans/qualification.md) | Actual cameras, target networks, installed industrial servers and any independent observations of equipment effects. |
| [Lab](../packages/wotex-lab/plans/qualification.md) and other bindings | Board boot, attached devices, physical links and field checks for any selected transport, including the M1 endpoints. |

For every selected case record independent observations, resource release,
failures and uncertainties. Invalidate affected results on hardware,
firmware, software or policy changes. Simulation cannot upgrade a physical
result. Device observations do not confer certification or release approval.
