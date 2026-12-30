# WZG.03 — Coordinator and device evidence

Version: 0.5.1-target. The catalogue records executed and missing evidence.

## Cohort identity

Record host architecture/OS/runtime, serial adapter, coordinator chip/revision, firmware bytes/digest and host protocol revision, network parameters without keys, endpoint fingerprint, profile and scenario. Device qualification is per capability: successful pairing alone does not prove correct attribute reporting or alarm behavior.

## Required lanes

**WZG3-01.** A byte-fixture lane covers framing, checksums, finite queues, malformed replies and reordering. An independently implemented scripted NCP peer checks that the host and fixture are not simply repeating the same encoder assumptions. A live coordinator lane checks startup, negotiation, commands, reports, USB loss and restart. A physical-device lane checks a mains-powered endpoint and a sleepy sensor under WAN isolation.

For the independent software lane, run the actual serial adapter and UART
driver on a private pseudoterminal. Supply only the peer's newly allocated
slave to synthetic discovery. Compare literal requests and reject extra
bytes before release. Cover fragmented peer writes, malformed checksum,
indications before the response, bounded overflow, version drift, missing or
unrelated responses, disconnection, owner loss and fresh negotiation. Record
host and adapter versions. Keep this result separate from real USB identity,
firmware, radio, device or continuity evidence.

Exercise a coordinator reset while the UART remains connected. After
adopting an interview and resolving a report, inject a reset followed by
a matching command reply. Require loss of the pending operation and release
of the slave without any further write. Reopen explicitly, negotiate,
repeat the interview and rebind the ledger. Only the new interview can
establish custody. Reject the old report even after adopting the new route.

For an installed claim, use a fresh archive or a supplied regular archive
with an absolute path and an independently retained SHA-256. A changed
pin ends the run. Check the Hex checksum, application and dependency
metadata, regular file inventory, modes and source bytes before extraction.
An extra file, duplicate, missing member or changed byte disqualifies the
archive. Compare logical inventories across hosts because entry order can
differ. Record each archive digest separately.

Run the private pseudoterminal cases in an isolated Mix consumer using
the extracted library and locked `circuits_uart` and `elixir_make` sources.
Check loaded code origins, application passivity and driver bytes before
and after the cases. Record installed module counts, driver identity and
test totals. An incomplete run, skipped case, changed input or new driver
requires fresh evidence. Starting the synthetic peer supplies no evidence
of firmware compatibility or physical USB ownership.

**WZG3-02.** Exercise node interview, standard attributes, manufacturer-specific opaque attributes, reporting, bind/configure errors and source identity. Test NCP reset separately from new-network formation. Power interruption, duplicate replies, slow consumers and stale operation handles must not trigger unwanted network administration.

**WZG3-03.** A dedicated backup/restore cohort checks continuity of keys, counters and identity and excludes concurrent use of the original coordinator. No test rewinds a production network to manufacture success. Channel migration and cross-chip restore are separate optional cases, not inferred from same-chip reboot.

## Installed target builds

**WZG3-04.** Exercise the installed library on a selected Nerves target
without requiring a board. The reference build is `rpi5` (AArch64).
The `rpi3` (ARMv7 hard-float) build is independent. A compatible build
for `rpi4` may be selected explicitly. No single board or combination
is a library dependency. Other consumers retain their own target choices.

1. Select one target, a fresh private workspace and a WZG3-01 archive
   by absolute path and independently recorded SHA-256. Refuse ambiguous
   options, an unknown target or a reused directory. Bind the extracted
   package to a separate locked production consumer. Do not select
   sibling checkouts, host builds or an alternative target on failure.
2. Check the target system, toolchain, application sources, test inputs
   and UART dependency versions. Record the system and driver identities.
   Use the target's Erlang runtime, loader and libraries. Check that the
   runtime and driver match the selected architecture. Keep source
   attribution from the original build through execution.
3. In fresh, network-isolated Linux guests with no attached devices,
   run the complete independent UART and offline store cases separately.
   Compare the installed module and driver identities before and after
   each suite and across both suites. Require the exact case totals and
   no skips, exclusions or failures. Reject changed inputs or incomplete
   results. Keep evidence for each target separate.
4. Report only guest software behavior. Neither emulated nor native guest
   execution establishes board boot, power behavior, USB identity, serial
   timing on a device, over-the-air exchange or physical continuity.

## Reporting observations

For WZG3-T3, preregister the power role, private inventory digest, peer,
endpoint, application profile, server cluster, manufacturer, attribute, type,
duration, maximum gap and minimum count. Record the poll interval, batch
size and command timeout. The private inventory identifies the adapter,
firmware and endpoint builds, deployment, test isolation and stimulus.
A label such as sleepy describes the intended subject. It cannot establish
the power behavior of that subject.

Use one exclusively drained, firmware-pinned UART owner. Compare its
network metadata and adopt only a complete interview for the selected
peer. Require an input cluster on the selected profile. Measure a fixed
interval after the interview using owner observation times. Count only
matching server reports with the NCP security flag and one unambiguous,
non-null value of the selected type. A consecutive repeated ZCL sequence
does not advance the count or renew the gap. This check is local to the
sample and provides no replay protection.

Include both edges in the longest gap. Retain separate counts of repeats,
unmatched traffic, events outside the interval, rejections, queue drops and
framing faults. A rejection, loss, fault, insufficient count or excess gap
fails the limits. Abort an interrupted or over-budget run. Bind the sample
to the exact plan, installation and observed interview fingerprint. Repeat
qualification after any change. Never derive physical status, origin
authentication or certification from a sample or its digest.

## Safety and privacy

Tests involving a safety endpoint require consumer-owned safe procedures. This protocol package cannot certify the physical detector or its standalone function. Unattended firmware updates and alarm controls do not run in ordinary CI. Redacted fixtures preserve valid framing while replacing private identifiers and exclude network/link keys.

## Release claims

WZG3-T1: every claimed callback maps to pure/fixture/native/physical evidence. WZG3-T2: at least one independent peer and exact real coordinator pass. WZG3-T3: sleepy device and reporting-soak cases are recorded without projecting battery lifetime. WZG3-T4: firmware/host drift invalidates the affected receipts. WZG3-T5: missing physical or certification evidence remains visibly unpassed. No package availability or regulator/CSA certification is claimed by a populated catalogue.


**WZG3-T6.** Check the target consumer with a pinned archive and run
both suites for each claimed build. Refuse mismatched targets, archive
drift, a changed driver, incomplete results and reuse of the workspace.
Ordinary package checks need neither Nerves nor a container engine.
