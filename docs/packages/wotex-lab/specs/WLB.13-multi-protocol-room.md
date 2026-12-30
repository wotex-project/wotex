# WLB.13: Multi-protocol simulated room

Specification version: 0.2.0. Updated: 2026-12-30. Status: partial.
The Workbench includes loopback rooms, host tests and a Chromium journey.
Independent peer routes and mismatched feedback are planned.
Qualification evidence is partial. See the [simulator guide](../labs/simulators.md).

## Scope and ownership

A Workbench operator starts one disposable room, inspects live temperature
and power, runs the smart-room experiment and approves or cancels a proposed
target. The simulator supplies three Things on independently selected transports.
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
Allow at most four configured rooms across all profile lists.
Require unique ids and distinct endpoint pairs across all lists. A mixed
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

## Individually configured peers

**WLB13-06.** The Workbench host may also supply `:routed_rooms` in
development or test. Default to an empty list. This option is separate
from `:mixed_rooms`, whose input stays closed and loopback only. No
browser field, registered Thing Description or runtime discovery may
supply or replace any route. Reject a nonempty routed list
outside the development and test builds before starting the host.
The reference policy applies only to this host.

Each entry must be a plain map with exactly `:id`, `:title`, `:unit_id`,
`:thermostat`, `:meter` and `:actuator`. Apply the same id, title, unit
and credential rules as WLB13-01. The operator chooses each route independently.

| Key | Accepted tuple | Transport |
| --- | --- | --- |
| `:thermostat` | `{:https, ipv4, port, ca_file}` or `{:http, {127, 0, 0, 1}, port}` | GET and SSE. No redirect, retry or ambient credentials. |
| `:meter` | `{:mqtts, ipv4, port, ca_file}` or `{:mqtt, {127, 0, 0, 1}, port}` | Authenticated MQTT 5. Keep the configured topic, clean session and receive limits. |
| `:actuator` | `{:isolated_tcp, ipv4, port}` | Modbus TCP. The operator must isolate this path or terminate an authenticated tunnel at loopback. TCP supplies no device identity or confidentiality. |

Require an integer port from 1 through 65,535 and a four-octet integer
tuple. Accept only `{127, 0, 0, 1}` or the private ranges in
[RFC 1918 §3](https://www.rfc-editor.org/rfc/rfc1918#section-3).
Require an absolute, normalized, valid UTF-8 CA file path of 1–1,024
bytes with no control characters. Keep the CA and IP independent for
each binding. Never open a file or socket during listing, admission,
mount or room selection. Use the existing verified TLS clients with
the literal IP as the expected identity. Refuse an unreadable CA, an
untrusted chain or a different identity at the operation. Do not retry
in plaintext. A missing credential never selects another scheme.

**WLB13-07.** Admit all three lists together, rejecting duplicate option
keys and more than four rooms in total. Compare actual IP and port
pairs, including across transports and profile kinds. Equal ports on
different addresses are distinct. Reserve a room and its three routes
as one unit. Retiring or replacing a peer requires ending the room and
starting a fresh generation. A different meter boot retires its sample
ledger. After that change, a new review requires a new room. Identify
routes by room and transport name. Keep addresses, paths and secrets
out of the page, exported report, labels and errors.

Apply WLB13-02–05 to every selection. Compare a successful target
readback with the proposal rounded to the transmitted IEEE 754 binary32
value. An acknowledgement followed by missing or different feedback
ends the attempt without confirmation. Show a differing readback
separately. Never retry or report a verified target in either case.

These choices do not define allowed consumer profiles or topologies.
For example, the inputs below use the same test port on two different
private addresses and a loopback Modbus proxy. They describe a static
admission vector only. Software checks open loopback sockets exclusively.

```elixir
%{
  id: "zone", title: "Zone", unit_id: 1,
  thermostat: {:https, {10, 0, 0, 2}, 2443, "/test/http-ca.pem"},
  meter: {:mqtts, {10, 0, 0, 3}, 2443, "/test/mqtt-ca.pem"},
  actuator: {:isolated_tcp, {127, 0, 0, 1}, 5020}
}
```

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
| WLB13-T6 | 01, 06–07 | Project three independent Forms. Exercise exact tuple and path limits, endpoint aliases, shared budgets, malformed options and wrong transport roles. Assert zero I/O on admission and no route disclosure. | Host |
| WLB13-T7 | 02–07 | Use separate test CAs, a loopback HTTPS/SSE sensor and MQTTS broker. Check the trusted path and cross the CAs. Change the broker boot before approval. End and restart the room. No downgrade, carried review or retained input history. | Isolated peers |
| WLB13-T8 | 04–07 | Acknowledge one wire write, then lose its readback or report a different target. Separate the receipt from the actual response. Reject repeated approval and count a single wire write. | Fault peer |

Record the commit, package path, locks, environment and per-case outcomes
under the [Lab qualification rules](../plans/qualification.md). This is a
Lab mapping. No device-model or physical qualification follows.
