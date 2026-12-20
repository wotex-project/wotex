# WZG.03 — Coordinator and device evidence

Version: 0.3.1-target. The catalogue records executed and missing evidence.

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

## Safety and privacy

Tests involving a safety endpoint require consumer-owned safe procedures. This protocol package cannot certify the physical detector or its standalone function. Unattended firmware updates and alarm controls do not run in ordinary CI. Redacted fixtures preserve valid framing while replacing private identifiers and exclude network/link keys.

## Release claims

WZG3-T1: every claimed callback maps to pure/fixture/native/physical evidence. WZG3-T2: at least one independent peer and exact real coordinator pass. WZG3-T3: sleepy device and reporting-soak cases are recorded without projecting battery lifetime. WZG3-T4: firmware/host drift invalidates the affected receipts. WZG3-T5: missing physical or certification evidence remains visibly unpassed. No package availability or regulator/CSA certification is claimed by a populated catalogue.
