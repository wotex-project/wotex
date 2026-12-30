# WLB.13: Multi-protocol simulated room

Specification version: 0.1.0. Updated: 2026-12-30. Status: implemented.
The Workbench includes the optional profile, host tests and Chromium journey.
Qualification evidence is partial. See the [simulator guide](../labs/simulators.md).

## Scope and ownership

A Workbench operator starts one disposable room, inspects live temperature
and power, runs the smart-room experiment and approves or cancels a proposed
target. The simulator supplies three Things on real local transports.
The browser selects a room by id. It cannot choose a host, topic, register,
credential, clock, command payload or approval policy.

Use the HTTP and MQTT clients in [WLB.04](WLB.04-runtime-and-network-adapters.md),
the decision and evidence rules in [WLB.05](WLB.05-directory-continuum-and-smart-room.md)
and the [WLB.11 room lifecycle](WLB.11-workbench-and-design-system.md#configured-modbus-room-profile).
Keep the existing loopback and Modbus rooms unchanged. The new host profile
is optional. It adds no requirement to the base Lab library or release.
The test supervisor starts the [local peers](../labs/simulators.md).
The room owns only its clients, subscriptions and experiment state.

## Inputs and results

**WLB13-01.** Add a Workbench option `mixed_rooms`, default `[]`.
Allow at most four configured rooms in total across both profile lists.
Require unique ids and distinct endpoint pairs across both lists. A mixed
entry is a plain atom-keyed map with exactly `id`, `title`, `http_port`,
`mqtt_port`, `modbus_port` and `unit_id`. Reuse WLB.11 id, title, port
and unit rules. All three hosts are fixed to IPv4 loopback. Reject unknown
or duplicate fields, structs and collisions before starting any child.
Use explicit local `nosec` for the HTTP and Modbus fixtures. The host
supplies the MQTT credential port and a broker ACL restricted to the
selected meter topic. Keep endpoints and broker credentials private.

| Thing and public operation | Fixed simulator contract |
| --- | --- |
| Thermostat · read and observe `temperature` | HTTP GET `/temperature` and SSE `/temperature/events`. Each value is one finite JSON number from −40 through 125 Cel. |
| Meter · read and observe `power` | MQTT 5 retained read and QoS 1 subscription on `lab/<id>/power`. Accept only the exact Topic Name. The JSON object contains `watts` (finite 0–100000 W), `boot_id` (32 lowercase hex digits), `sequence` (integer 0–9007199254740991) and `observed_at` (UTC Unix milliseconds in that integer range). |
| Actuator · read `target` and invoke `setTarget` | The WLB.11 Modbus float32 Holding Register pair at offset 0. Accept 5–35 Cel. Use one multiple-register write. No polling, direct Property write or synthesized subscription. |

Cap each HTTP body, SSE data item and MQTT Application Message at 1,024
bytes. Reject duplicate JSON keys, extra members, invalid UTF-8 and
out-of-range values before recording a sample. Use WLB.04 framing limits
as well. The server projects each accepted reading with Thing, Property,
unit, transport, room generation, sequence, receipt time and freshness.
Use receipt time for HTTP age and preserve MQTT source time separately.
Keep at most 120 samples per Property, oldest removed first. Show gaps and
stale data in the inspector and chart. Never fill gaps from seed values.

## Requirements and transitions

**WLB13-02.** Listing, mounting and reconnecting perform no device I/O.
Start reserves the three endpoints atomically. Use a single 5,000 ms
startup deadline. A busy endpoint refuses the entire selection. Unwind
partial startup in reverse order. A repeated Start from the same live
session returns the current room. End, expiry, actor death and revocation
retire the generation. Stop both subscriptions, close owned connections
and join children within 2,000 ms. Quarantine an endpoint on unconfirmed
cleanup until the host verifies release.

**WLB13-03.** Read and Observe are explicit. Offer Stop for each active
observation and End room for the whole session. Use one temporary Runtime
subscription per source, at most 32 pending items each. A full queue
ends that subscription with a visible gap. Reject stale generations.
Use `Wotex.Lab.Adapters.MQTT.SampleAdmission.admit/2` with 100 ms clock
uncertainty and maximum age 30,000 ms. Identify the device by the configured
meter. Pin the boot id for this room on first valid sample. Ignore exact
duplicates, reject a conflicting or older sequence and require a new room
after boot change. Assign the HTTP sequence in receipt order per room
generation. A missing MQTT sequence marks a gap. A fresh explicit read
may establish a new baseline. Stop on stream loss without automatic replay.

**WLB13-04.** Run issues fresh temperature, power and target reads through
the three ConsumedThings. One 3,000 ms monotonic budget covers all reads,
at most 1,000 ms each. A retained read matching the last sample may reuse
its identity and original time without adding a chart point. Require valid
current samples. Bind the proposal to the exact captured input ids, values,
room generation and decision revision. Keep WLB.11's review and expiry
checks. At approval recheck age, current input identity, policy, session
and active routes. Reject a changed basis or a sample older than 30 seconds.
Require a new Run after refusal. A transport receipt never grants approval.

**WLB13-05.** Consume approval once before dispatch. Only the bound policy
may send the Action. Give dispatch and separate readback 1,000 ms each.
Show the acknowledgement and observed target independently. A missing
reply after submission leaves the effect unknown. Fail the Run without
retry, including on readback failure. A later manual read cannot settle the
earlier write or prove a change of room temperature. Cancel before dispatch
sends nothing. Browser reconnect cannot resubmit a pending command.

## Failure and acceptance

Use the host's structured Lab errors. Distinguish invalid configuration,
busy endpoints, stale inputs, lost transport, expired approval and
unconfirmed cleanup. Preserve the binding's effect classification. Never
expose raw peer failures, secrets or topic payloads in diagnostics.

Keep the three frozen TD 1.1 documents, sample sequence,
decision inputs and independent wire expectations under
`hosts/workbench/test/support/mixed_room/`. Keep server secrets ephemeral.
Use Elixir host tests and a Chromium journey under `hosts/workbench/test/e2e/`.
Pin the broker and PyModbus images by digest and record the actual HTTP
fixture, requests, subscriptions, server register log and cleanup counts.

| Case | Requirements | Stimulus and required observation | Evidence |
| --- | --- | --- | --- |
| WLB13-T1 | 01–02 | List two rooms, inject a duplicate port, race two owners and fail the last startup step. No listing I/O, partial lease or orphan child. | Host |
| WLB13-T2 | 01, 03 | Change HTTP and MQTT independently. Test retained expiry, future time, duplicate, boot change, oversized body and queue overflow. Compare plotted points and gaps with the peer sequence. | Loopback and Chromium |
| WLB13-T3 | 04–05 | Start at 21.5 Cel, 420 W and 21 Cel with the existing smart-room fixture. Compare the proposed 22.5 Cel with the independent register reader before and after approval. Require zero writes before and exactly one after. | Three peers and Chromium |
| WLB13-T4 | 03–05 | Cancel, expire, change a sample or replace the room during review. Repeat with a lost write response and a page reload. Count zero sends for refusals and one uncertain send after loss. | Host and fault peer |
| WLB13-T5 | 02–05 | End one of two rooms during observation. Verify both releases, reject late frames, keep the other room live and start a fresh first room without old history. | Loopback and Chromium |

Record the commit, package path, locks, environment and per-case outcomes
under the [Lab qualification rules](../plans/qualification.md). This is a
Lab mapping. No device-model or physical qualification follows.
