# Software first, devices last

Plan version: 1.1.0. Updated: 2026-12-30. Status: in progress.

Start with a room that a developer can operate on one machine. Use real
protocol exchanges with disposable software peers throughout M1–M7. M8
is the only milestone that touches physical devices. A developer can build,
test and deploy the software without scheduling M8.

The [family catalogue](../catalogue.yaml) records implementation separately.
Each row links to the package contract that defines the inputs, failures,
limits and acceptance cases. A green check on existing functionality does
not establish any of these additions.

## Build order and exit criteria

| Milestone | Build in this order | What must be demonstrated to finish |
| --- | --- | --- |
| M1 · [Multi-protocol Lab](../packages/wotex-lab/specs/WLB.13-multi-protocol-room.md) | Validate one host profile and acquire its three endpoints together. Connect the three Things through Runtime. Add the Workbench controls and failure cases. | An HTTP temperature and MQTT power sample lead to a reviewable proposal. Only approval causes a Modbus write. An independent read checks the target. Losing a peer or replacing a room cannot replay the write. |
| M2 · [Independent Matter controller](../packages/wotex-matter/specs/WMA.10-independent-bridge.md) | Qualify the controller API and installation. Add a second fabric, conditional writes, group and scene operations, then interrupted and recovered sessions. | Two Matter.js controllers observe only allowed changes. The independent client and server traces agree on conflicts, isolation, restart and fabric replacement. |
| M3 · [Live RTSP and RTP](../packages/wotex-streams/specs/WST.03-live-camera.md) | Freeze one camera profile. Test parsing from arbitrary chunks. Add the live session, then exercise it against a separate camera process. | A loopback camera delivers ordered, bounded packets and clock reports. Loss is visible. Teardown or cancellation releases the connection and buffers. |
| M4 · [OPC UA Actions and Events](../packages/wotex-opcua/specs/WOP.08-actions-and-events.md) | Prove Method routing and typed Call results first. Add native Event filtering, then Runtime subscription delivery and teardown. | A ConsumedThing invokes a Method once and receives an independent server Event. Bad arguments, wrong targets, lost replies and cancelled handles have separate assertions. |
| M5 · [Thread Joiner](../packages/wotex-thread/specs/WTH.08-simulated-commissioning.md) | Reproduce the existing two-node exchange. Add expired admission, stop, owner loss and explicit recovery on simulation radios. | Only a final SDK success followed by explicit enablement and peer agreement counts as attachment. A retired attempt cannot complete its successor. |
| M6 · [Zigbee qualification tools](../packages/wotex-zigbee/specs/WZG.04-qualification-runner.md) | Validate a private plan. Drive the existing synthetic coordinator and offline store. Verify and summarize the results separately. | A complete simulation is reproducible. Changed inputs, missing cases and failed limits prevent a pass. Physical rows stay unrun. |
| M7 · [Lab observability](../packages/wotex-lab/specs/WLB.14-external-collector.md) | Check the protected scrape and remote write path with a local receiver. Keep dashboard compatibility separately selectable. | The operator can distinguish values, gaps and failures without dashboard software. Verify one writer and no host data in a room. The optional Chromium check compares the imported dashboard with the same workload. |
| M8 · [Physical qualification](#m8-physical-qualification) | Select individual devices and test environments only after the software work. | Record results for each exact combination of device, firmware, host and operation. Leave every unexecuted combination unqualified. |

This order sets priorities. M2–M6 use their own package fixtures and have
no dependency on Lab or one another. M7 can start from the existing thermal
experiment. Repeat it with M1 as a final demonstration, keeping the three
protocol peers separate from the metrics services. Stop collection and
confirm that an already running room can still read and close. A monitoring
failure must never grant or repeat an Action.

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
