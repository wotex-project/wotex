# Wotex Zigbee completion contract

Version: 1.21.1. The catalogue is authoritative for implementation status.

## Scalar values for reporting

WZG2-T10 covers all eight widths of signed integers, unsigned
integers and bitmaps, plus both enumeration widths. The global vectors
exercise encodings and reserved codes. Tests check exact integer
representation, tail consumption, malformed inputs, reporting changes
and freshness accounting. Compare the 31-record and single-report
benchmarks as well as a mixed report. Preserve the 128-byte frame
bound and 32-record limit. Firmware, enrollment, sensor semantics and
physical behavior require their own qualification.

## M6 · Qualification tooling

WZG04-T6–T7 extend the software peer after the scalar codecs.
Use the inventory v2 fixture to select one server per sample. Keep the
version 1 fixture for the original Basic profile. Exercise wrong
sources and sequence rollover against a real driver on a disposable
pseudo-terminal. Check both versions twice against the installed package,
including offline recounts, evidence transplants and release. This
exercise never opens a physical coordinator.

[WZG.04](../specs/WZG.04-qualification-runner.md) uses the installed archive consumer.
Freeze the inventory, plan and redacted result schemas and reject invalid
inputs in WZG04-T1. Reuse the installed UART and isolated disk fixtures
for T2–T3. Test independent verification, interrupted runs and cleanup in
T4–T5. Require a report that lists each physical case as unrun even when
all simulations pass. The WZG.01–03 physical completion checks below
belong to M8. They do not block the runner.

Use a new private workspace for each installation. Prepare the example
inventory as described in WZG.04, then keep the digest printed by
`plan` as `$PIN`. A second simulation needs a fresh result directory.

```console
mix pkg wotex-zigbee run --no-start bin/check_archive.exs --qualification-install "$ROOT"
mix pkg wotex-zigbee run --no-start bin/qualify.exs plan "$ROOT/inventory.json" "$ROOT/plan.json"
mix pkg wotex-zigbee run --no-start bin/qualify.exs simulate "$ROOT/plan.json" "$PIN" "$ROOT/results"
mix pkg wotex-zigbee run --no-start bin/qualify.exs verify "$ROOT/plan.json" "$PIN" "$ROOT/results"
```

For the repeatability check, retain `installation_sha256` from the
installation step as `$INSTALL_PIN`. This digest identifies the installation.
The separate `$PIN` above identifies one plan. The test makes a private
copy, injects identity failures, performs two complete simulations per inventory and
removes its copy on exit. The owner removes the original workspace after
retaining the approved evidence.

```console
WOTEX_ZIGBEE_QUALIFICATION_INSTALL="$ROOT" WOTEX_ZIGBEE_QUALIFICATION_PIN="$INSTALL_PIN" mix pkg wotex-zigbee test bin/qualification_installed_test.exs
```

## Delivered software slice

- An optional firmware digest pin requires a fresh measurement from a
  consumer verifier after version negotiation. The owner checks device,
  version, epoch and image before issuing a handle. The verifier has a
  one-use reply address and no copy of the expected digest in its challenge.
  The original deadline and loss handling remain active. The installed
  UART suite exercises matched and mismatched synthetic measurements.
- TI CC26x2 SDK 2.30.00.34 ZNP Monitor/Test framing (SWRA198 revision 1.14),
  exact `SYS_VERSION` admission, one explicit owner and finite queues.
  Startup preserves one deadline through serial open/write/version delivery,
  monitors negotiating callers and redacts callback failures. Caller-owned
  opening retains the original budget through handle handoff, establishes its
  link before delivery and closes on normal or abnormal caller exit. Linked
  adapter loss fails pending operations with redacted cleanup. Explicit close
  reports failure and attempts acquired-port cleanup once.
  `owner_test.exs` and `network_owner_test.exs` check a fragmented reset,
  a full event queue, coalesced replies in both orders and partial inspection
  without further dispatch. A reset requires a new owner and negotiation.
  A local serial pid has its own monitor. Test a killed unlinked adapter both
  idle and in a command, queued version delivery and queued dispatch after
  adapter loss, queued command admission after caller death, unrelated
  monitor notifications and explicit loss with an opaque port token.
- Non-administrative IEEE identity, node, active-endpoint, simple-descriptor and AF data requests.
  Synchronous reply and later indications remain distinct. Finite ZDO
  identity and descriptor responses decode into typed values. The owner
  revalidates complete commands against this finite profile before serial I/O.
- One owner-backed interview obtains matched IEEE/node/endpoint descriptors
  and selected Basic attributes under one deadline and caller monitor. It
  preserves partial outcomes, duplicates, unknown profiles and unrelated
  queued events. Route and AF/ZCL token retirement remain finite per epoch.
- The discovery profile pins ZigBee document 05-3474-21 (R21) for active
  endpoints and simple descriptors. The owner keeps every advertised byte,
  queries only ordinary endpoints and reports invalid values, restricted
  assignments and descending order separately. Literal serial callbacks
  distinguish Basic servers from clients and unrelated application profiles.
- Selected Basic client reads are pinned to ZCL document 07-5123 revision 8,
  with source provenance and independently framed scripted-peer tests.
- Bounded ZCL global Read Attributes request and response/report decoding for
  the adopted Boolean, bitmap, integer, enumeration and short-string types.
  Pinned revision 8 non-values remain null with their original bytes.
  Full-range integer attributes use explicit caller policy. Unknown widths
  retain the opaque remainder. Malformed known types fail.
- Simulated serial peer with its own frame builder, malformed/fragmented byte
  tests, serial loss and timeout tests and coverage. Benchmarks cover
  framing with coalesced and overlapping invalid input, the ZCL codecs and
  configuration profile, consumer custody tables at 8, 128 and 1,024 entries
  and the owner over an in-memory adapter. They include no UART or radio
  time. Queued payloads own their bytes and never retain a receive buffer.
- Inert revision 8 ordinary writes, send/receive reporting configuration and
  reporting readback with finite records and exact frame budgets. Explicit
  interval modes, scalar non-values and partial record outcomes retain raw
  evidence. Source/header matching uses adopted custody and the original AF
  context. Scripted peer tests distinguish dispatch, NCP admission, APS and
  ZCL observations. The consumer owns authorization, a finite correlation
  window and distinct transaction/sequence context; no binding or automatic
  retry occurs.
- `Circuits.UART` adapter for macOS/Linux with exact USB VID/PID/serial-number
  selection, exclusive open, post-open identity check, byte/error forwarding
  and owner-linked cleanup. Inject errors, malformed replies, exceptions,
  throws and exits during discovery, startup, recheck, write, close and stop.
  Check one close and one stop for each acquired worker, its retirement and
  the public close error through a negotiated owner. Exercise the real driver
  with the isolated serial peer. A physical coordinator is still required.
- A bounded AF data request carries durable EUI-64 peer identity, current
  route and caller correlation while sending only ZNP-defined fields on the
  wire.
- An inert consumer-owned route ledger explicitly adopts complete interviews,
  replaces a rejoined identity's route, quarantines conflicting claims and
  fences source resolution by owner epoch, expiry, time and bounded sequence.
  Reject copied tables with conflicting current claims or mixed current
  epochs and reject a time reversal even when the sequence advances.
  Guarded AF sends check the current supplied table before I/O and clamp their
  deadline to custody expiry. Consumers retain the latest table, including
  conflict updates; host custody does not establish radio authentication.

- Consumer-owned downlink queues bound global/per-peer counts, payload bytes
  and finite lifetimes. Explicit FIFO selection, expiry, cancellation and
  epoch invalidation retain removal receipts. Selected commands check current
  custody and use absolute receiver deadlines through mailbox and serial
  delivery. No automatic wakeup, polling, retry or reachability claim occurs.

- Finite revision 8 Poll Control Check-in and four explicit client command
  codecs preserve quarterseconds, optional default-response flags and exact
  bytes. Source/custody checks preserve Check-in metadata and a bounded host
  response window. Scripted serial evidence distinguishes NCP admission from
  Default Responses; no automatic response, binding or wakefulness claim occurs.

- Consumer-owned expected reporting/Check-in cadence with explicit per-stream
  intervals and grace, long-period, on-change and disabled modes. Source-checked
  observations preserve raw Events, nulls and partial records; delayed consumption
  does not renew a deadline. Bounded tables, host ordering and explicit owner
  rebind preserve history without an offline claim, polling or delivery side effect.

- Explicit source-guarded Bind/Unbind with explicit consumer-selected targets,
  fixed 23-byte MT layouts resolved against the exact SDK parser, one deadline
  and caller monitor, separate NCP/peer observations and partial unconfirmed
  outcomes. The finite per-epoch retirement table prevents route/operation
  reuse because callbacks omit the ZDO transaction. Scripted serial tests cover
  reply ordering, refusal, timeout/loss, redacted faults and cleanup. No binding
  follows automatically from an interview or reporting configuration.

- Explicit device/network metadata inspection under one deadline and caller
  monitor, with exact SDK layouts, bounded association lists, unchanged raw
  and uninitialized values, sequential consistency comparison and partial
  results on failure. Scripted serial tests preserve available readings across
  expiry/loss while retaining unrelated events. This reads no keys/counters
  and establishes no atomic network image or qualified security continuity.

- Explicit local permit-join and closure requests after fresh expected-network
  readings and consumer credential authorization. The opaque custody port
  starts nothing, returns no private material and supplies a finite horizon
  that shortens dispatch time. Scripted tests distinguish NCP admission from
  uncorrelated responses and local duration changes, and exercise denial,
  redaction, late callbacks and cleanup. This does not qualify resident
  security, install-code/fallback policy or physical closure.

- Explicit channel migration checks fresh network metadata and current peer
  custody before consumer credential authorization, sends one source-pinned
  broadcast/local-copy request, waits once and obtains target-channel metadata
  and per-peer Basic observations. One deadline and fresh retired tokens retain
  partial outcomes, distinct admission/APS/ZCL evidence and unprobed peers.
  The horizon reserves settling time. Any administrative dispatch closes this
  owner after observations without rollback or reset. Scripted tests supply
  software evidence; installed update-ID/pacing/delay, physical router/sleepy
  migration and resident security remain unqualified.

- Explicit finite network-key update/switch uses two authorization phases,
  three fresh network readings, a one-use private consumer key writer and
  qualified distribution/settling reservations under one original deadline.
  Exact SDK source resolves the PDF key-width error and preserves local
  effects despite send failure. Separate admissions and every peer's Basic
  observations remain partial evidence; activation stays unconfirmed.
  Scripted tests cover key exclusion, callback misuse/expiry/faults, caller
  loss, delayed writes and per-peer failures. Any key-write attempt closes
  the owner without retry, rollback or counter reset.

The [pinned SDK persistence review](../decisions/pinned-sdk-persistence.md)
identifies why raw NV commands and a source-default restart increment do not
satisfy backup/restore. `backup_boundary_test.exs` executes refusal at the
ordinary host boundary; it supplies no successful snapshot/restore evidence.
The exact firmware/build and its isolation/counter procedure remain necessary.

The separate offline continuity port binds a consumer's one-use permission
and current reservation to the expected source and target. The software
gate exercises a simulated store with independent publish, consume and
readback steps, counter comparisons, refusal of stale and concurrent work,
caller loss, ambiguous commit and explicit rekey with enrollment pending.
No built-in callback performs physical isolation or NV access.

### Independent serial fixture

Run `mix pkg wotex-zigbee test test/wotex/zigbee/serial_pty_test.exs` on
macOS or Linux with Python 3 and a working pseudoterminal facility. The
Python standard library peer allocates its own pair. The test substitutes
the discovery table, then uses the real `Circuits.UART` driver. The peer
checks exact MT request bytes, holds the reply across a refused second
request and checks slave closure without extra writes. The owner and both
serial processes must terminate. Run the four discovery cases with
literal requests through the same driver. Require two independently
correlated Basic reads in the complete case, a selected read with a
per-record error, an identity mismatch and a restricted endpoint.
Only the complete interview can supply an adopted route. Repeat it across
a reset on a connected UART and require a new interview before resolving
reports, even on the same route. No host USB
inventory, radio transmission, credential or physical device is involved.

### Reporting sample

Load `test/support/reporting.exs` in the test consumer and call
`Wotex.Zigbee.Reporting.observe(handle, profile, request, plan)`. Supply
the live handle, matching continuity profile, interview request and a map
with the fields below. The caller opens and closes the UART, verifies its
private inventory and owns the whole event drain. Use an isolated test
network. There is no automatic bind, configuration change or retry.

- Set `role` to `:mains` or `:sleepy` and `inventory_sha256` to the 32-byte
  digest of the independently retained inventory. Keep private identifiers
  and the full inventory out of public evidence.
- Set `remote_endpoint`, `profile_id`, `cluster`, `manufacturer` (or
  `nil`), `attribute_id` and `type` for one ordinary server report. The
  interview supplies the IEEE address, route and local endpoint.
- Set `duration_ms` from 100 to 86,200,000 and `max_gap_ms` from one to
  the duration. Set `minimum_reports` from one to 1,000,000. The collector
  refuses more than 1,000,000 drained events. It uses a one-day route
  lifetime and includes the initial and trailing gaps.
- Set `poll_ms` from one to 1,000 within the duration, `batch` from one
  to the owner's queue capacity and `timeout_ms` from one to the owner's
  timeout. A run must finish draining within one timeout after the window.

Retain the returned counts, `longest_gap_ms`, `within_limits` and
`cohort_sha256` with the original plan. A second run with a changed
cohort digest needs separate evidence. The digest covers the host runtime,
module and UART driver identities, runner, expected firmware and network,
endpoint fingerprint and plan. It does not attest the private inventory.
Reject errors and failed limits. The private PTY cases exercise both role
labels with a synthetic verifier and a short controlled sample. Physical
qualification requires an independently observed device and a separately
selected soak duration.

### Archive consumer

Run the serial cases again with the two locked Hex tarballs cached and
the dependency checkout receipts from a prepared package. Use a host
with Python 3, pseudoterminals and a working C toolchain for Circuits.UART.
The consumer reads the Hex cache in `HEX_CACHE_HOME`, then `HEX_HOME`,
defaulting to `~/.hex`. It compiles its own driver with no registry fetch.

```sh
MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer
MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_archive.exs --uart-consumer \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```

Supply an absolute path in `ARCHIVE` and the retained digest in `DIGEST`.
Require all nineteen cases with zero failures, skips or exclusions.
The installed consumer must include abrupt exit during an admitted request
and selected reporting routes. Older seventeen-case receipts cover only
their original inputs.
Include a manufacturer-specific read in each ZCL header direction.
Check the independent serial bytes, separate APS confirmation and exact
response matching before using the host correlation.
Compare module sources, loaded code and driver bytes across each suite.
Exercise both macOS and Linux packages on both hosts. Check the
[installed evidence contract](../specs/WZG.03-hardware-evidence.md#required-lanes)
before attributing any result to a coordinator. The
[UART evidence](../provenance/uart-interview-2026-12.md) records the
three toolchains, exact inputs and observed results for the earlier ten cases.
The [reporting evidence](../provenance/uart-reporting-2026-12.md) covers
the preceding sixteen cases across nine installations.

For [offline recovery](../specs/WZG.02-network-zcl.md#installed-offline-store-exercise)
run a separate installed consumer with the same archive and independent
pin. Check every case and the loaded modules before and after each run.

```sh
MIX_ENV=test mix pkg wotex-zigbee run --no-start bin/check_archive.exs --continuity-consumer \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```

The consumer uses synthetic identities and private store files. It
provides no mechanism for copying coordinator credentials. The
[installed recovery results](../provenance/installed-recovery-2026-12.md)
cover both suites on all nine combinations of archive and host.

### Installed target software

Exercise [WZG3-04](../specs/WZG.03-hardware-evidence.md#installed-target-builds)
before M8 using the [target runbook](https://github.com/wotex-project/wotex/blob/main/packages/wotex-zigbee/bin/nerves/README.md).
Keep the cross-build and the guest outside the shipped package
and the default test gate. Check the selected target, locked inputs and
archive identity before running either suite. Require the unmodified
nineteen UART cases and thirteen recovery cases, driver and runtime
identity, and tests for mismatched evidence. Record the Pi 5 and Pi 3
results independently. The operator can select just one build. Keep
physical evidence outstanding after either result.

## Preparing the private evidence tools before M8

[WZG.05](../specs/WZG.05-device-evidence.md) defines a separate
development command and an in-process reporting reader. Build its closed
inventory and case list first. Then implement the read-only UART handoff,
the independent observation and witness checks, an index of retained
bytes and the offline review. Exercise them with temporary synthetic
records, mismatched pins and a private pseudo-terminal. The resulting
software checks cannot supply WZG.03 device evidence.

The [reader guide](https://github.com/wotex-project/wotex/blob/main/packages/wotex-zigbee/bin/device/README.md)
describes the private run. Check the versioned contracts, independent
case inventory, UART window and consumer-owned release locally.

```console
mix pkg wotex-zigbee test test/wotex/zigbee/{device_evidence,qualification}_test.exs --no-start --warnings-as-errors
mix pkg wotex-zigbee test bin/device_reader_test.exs --no-start --warnings-as-errors
```

## M8 · Physical execution and evidence

Only in M8, use the WZG.04 checklist to construct a separate private
device plan. Require exact hardware and firmware identities, case-specific
operator grants and the independent observations required by WZG.03.
Keep physical execution separate from `simulate`. A mode flag or edited
software report cannot stand in for a device run.

Automate read-only collection of the selected UART, interview, report and
cleanup observations. Pause for a witnessed external stimulus for power
and USB loss. Record the witness and run identity privately. Import the
result of any separately authorized administration or isolated recovery
exercise without issuing those commands from the report generator.
Compare the observations with the preregistered plan. Export a separate
redacted physical report that preserves failures, missing observations,
unrun cases and changed cohort identities. Require WZG3-T1–T5 before
claiming the selected physical coverage.

## Required for WZG.01 completion

1. Qualify the `Circuits.UART` adapter on macOS and a Nerves target against
   real coordinator hardware, including stable USB identity, exclusive
   ownership, reconnect and permission failure behavior.
2. Qualify the verifier and pin the exact installed NCP artifact, then
   run real coordinator tests for startup, version drift, reset, USB removal,
   old-epoch rejection and recovery without implicit network formation.
3. Qualify interview-derived IEEE-to-route custody and event-source matching.
   Qualify the consumer credential custody port for local permit-join and
   resident Trust Center/install-code/fallback policy. Specify backend-supported
   key/counter export/import before backup/restore; public request values must
   continue to exclude key bytes.
4. Qualify the migration custody adapter against the exact firmware's
   network-manager support, current update-ID headroom and administrative
   pacing, installed broadcast delivery delay, resident security and actual
   peer observations. Source defaults and scripted replies do not prove those
   preconditions or physical channel switching.

5. Qualify the rotation custody adapter against exact firmware/build flags,
   active sequence, unique fresh key, resident security/distribution policy,
   pacing and both delays. Independently verify SSP switch/counter behavior
   and router/sleepy-device activation; Basic responses and send statuses
   prove neither the protecting key nor counter continuity.

## Required for WZG.02 completion

1. Qualify the R21 discovery and ZCL revision 8 Basic read profiles against
   real devices beyond the Python peer. Qualify local joining, closure and
   consumer sleepy-device power policy. Bounded descriptor/Basic
   interviews, adopted route custody, duplicate identity handling and finite
   record-by-record writes/reporting configuration, expected reporting/Check-in
   cadence, bounded downlinks and explicit finite Bind/Unbind workflows are
   implemented in software. Explicit local permit-join now uses fresh expected
   network readings and consumer credential authorization with finite horizons;
   remote/broadcast scopes and actual enrollment/closure remain unqualified.
   Physical qualification, binding destinations and power-policy evidence
   remain outstanding.
2. Qualify an atomic offline store for the exact installed build, including
   authenticated private snapshots, durable high-water records, isolation
   of both devices, one-time import, crash recovery and independent radio
   counter observations. Repeat stale and competing coordinator refusals
   against that backend. Qualify install-code enforcement, closed joining
   and separately authorized activation without a security downgrade.
3. Qualify the implemented finite channel-migration workflow and its per-peer
   partial outcomes on real routers and sleepy devices. Qualify the implemented
   finite key-update/switch workflow and its separate per-device observations,
   then qualify explicit offline rekey and separate peer re-enrollment. Scripted migration/rotation
   checks exercise manufacturer/header and malformed-value refusal, private
   key custody and failure cleanup; they establish no physical migration,
   key activation or counter continuity.

## Required for WZG.03 completion

Record exact cohort identity and run an independent real NCP, a mains-powered
endpoint and a sleepy sensor. Exercise interview, reporting, USB/power loss,
restart, backup/restore, slow consumers and reporting soak. Mark physical and
certification evidence separately. The simulated peer and pure benchmarks do
not establish real radio behavior, battery life or safety-device function.
