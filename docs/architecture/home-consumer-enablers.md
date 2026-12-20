# Local protocol infrastructure and exposed endpoints

Version: 1.0.1. Updated: 2026-12-20. Accepted integration plan.

The [family catalogue](../catalogue.yaml) records source implementation
for each target. Physical qualification follows a separate path per owner.
An installed software test only establishes the behavior of its recorded
inputs.

| Owner and contract | Software checks to preserve | Next qualification required |
| --- | --- | --- |
| [UDP, WUD.01](../packages/wotex-udp/specs/WUD.01-datagram-transport.md#evidence) | WUD-T1–T7 cover bounded packets, delivery credit, owner epochs and route selection. The [installed rate checks](../packages/wotex-udp/provenance/group-rate-2026-12.md) include all three pinned archives. Repeat the [destination](../packages/wotex-udp/provenance/destination-selection-2026-12.md) and [interface replacement](../packages/wotex-udp/provenance/interface-replacement-2026-12.md) cases. | Record the target kernel, physical links and permissions. Test churn, drops, membership removal and off-host delivery. An interface change cannot broaden the route. |
| [Zigbee host and network, WZG.01–02](../packages/wotex-zigbee/specs/WZG-index.md) | The [UART peer](../packages/wotex-zigbee/provenance/uart-interview-2026-12.md) exercises the installed driver, framing, version mismatch and interview over a pseudoterminal. | Under [WZG.03](../packages/wotex-zigbee/specs/WZG.03-hardware-evidence.md), pin the coordinator, adapter and firmware. Verify fresh negotiation, real reports, sleepy-device behavior and a separate exclusive restore exercise. |
| [Exposed Matter bridge, WMA.09](../packages/wotex-matter/specs/WMA.09-exposed-bridge-server.md) | Preserve the [installed endpoint history, fabric and timeout tests](../packages/wotex-matter/provenance/installed-bridge-2026-12.md). A denied fabric must not reach a handler. | Follow the [server evidence order](../packages/wotex-matter/plans/exposed-bridge-delivery.md#5-evidence-order). Qualify the exact SDK executable and persistent store with independent controllers, restart, removal, re-addition and reports. Keep distribution and certification separate. |

Existing protocols keep their sockets and session ownership. UDP supplies
no application binding. Zigbee device meanings come from consumer profiles.
Matter controller results cannot stand in for bridge or server results.

## External definitions and stream processing

The [profile and stream decision](profile-and-stream-boundary.md)
keeps model and sensor definitions in consumer templates or private
storage. WoTEx validates and interprets those inputs, exports the installed
contract and computes definition identities. The consumer chooses how to
draft and review profiles. It owns instance identity, accepted meanings,
credentials, risk decisions and canonical state.

Use a new definition when the installed operators already cover a quantity.
A new operator or protocol needs its own code contract. Stream profiles
own packet delivery, clocks and lifecycle. Consumers select playback,
capture, rendering or analysis separately.

## Integration decisions

A consumer can supply an HTTP client, WebSocket client or serial adapter
through an existing public port. Extract a package only when the missing
lifecycle or value contract can serve independent consumers. Keep application
framing, scenes, product catalogues and policy outside the transports.

The [dependency graph](package-graph.md) includes UDP, Zigbee, Profiles and
Streams. The package catalogues govern implementation status. Device
qualification requires evidence for the selected deployment.

## Consumer transfer checks

Classify a proposed change before choosing an implementation. Start with
data. Add code only when the installed mechanics cannot represent the
required behavior.

| Input | Owning specification | Consumer proof before activation |
| --- | --- | --- |
| New model using supported operators | [WPF.02, WPF02-T6](../packages/wotex-profiles/specs/WPF.02-profile-interpretation.md) and [WRO.05](../packages/wotex-routines/specs/WRO.05-external-profile-inputs.md) | Compare two independent readers under a reviewed digest. Convert counts once, preserve an invalid sentinel and refuse an unknown operator before loading the adapter. Reject stale input after capture replacement. |
| New framing or transport | [WMB.06, WMB-I06](../packages/wotex-modbus/specs/WMB.06-wotex-integration.md) supplies a concrete TCP example. Each other transport owns its equivalent. | Withhold the write reply after consuming the whole request. Require no replay and an explicit, independently correlated recovery read. Keep the write effect unknown. |
| New executable codec | [WRT.04–06](portable-delivery-plan.md#from-research-questions-to-acceptance-tests) and [WMB.10, P06](../packages/wotex-modbus/specs/WMB.10-process-codec-owner.md) | Check ABI, target, digest and permission on every activation. Revoke during a decode, refuse the result, release the instance and revalidate the retained candidate before starting a new generation. |

These are consumer qualification obligations. A catalogue listing, generated
profile or portable artifact alone cannot open a device session. Require shared
fixtures in two independent consumers before extracting further common policy.
Keep instance credentials, schedules and the effect journal in each consumer.

## Installed examples

Run these checks from the repository root.

| Command | What the consumer checks |
| --- | --- |
| `mix pkg wotex-routines run --no-start bin/check_archive.exs --measurement-consumers` | [Two pressure readers](../packages/wotex-routines/provenance/installed-measurement-2026-12.md) reject an unknown operator before loading their Modbus modules. The TCP reader checks the profile, closure and capture before reading. |
| `mix pkg wotex-modbus run --no-start bin/check_archive.exs` | The [loopback peer](../../packages/wotex-modbus/bin/check_archive.exs) consumes a write and withholds its reply. The consumer stops retries and explicitly reads on a fresh connection. The [scripted decoder](../../packages/wotex-modbus/test/support/archive_owner.exs) checks denial at startup, revocation during a request and recovery under a newly admitted generation. |
| `mix pkg wotex-streams run --no-start bin/check_archive.exs` | [Independent consumers](../packages/wotex-streams/provenance/installed-streams-2026-12.md) check offline packet delivery and a waveform sink that requires a fresh grant after owner loss. The [four profile checks](generic-protocol-profile-delivery.md#stream-acceptance-across-gp6-to-gp9) distinguish installed inputs from independent peer runs. |

A later register read cannot establish what happened to the unanswered
write. The scripted driver supplies synthetic receipts. Native enforcement,
device behavior and permission to activate still require separate evidence.
