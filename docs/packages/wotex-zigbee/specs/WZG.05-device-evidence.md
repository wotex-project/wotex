# WZG.05 — Preparing and reviewing private device observations

Version: 0.1.1. Updated: 2026-12-30. Status: implemented.

The [development guide](https://github.com/wotex-project/wotex/blob/main/packages/wotex-zigbee/bin/device/README.md)
shows the offline commands and the consumer-owned reader. No device
measurements or acceptance are claimed.

## Purpose

Prepare a run for equipment chosen by the operator. List missing checks
before taking hardware out of service. Keep independent observations,
including failures, after each step. An offline review can show that the
records agree. The operator decides whether the measurements establish
any part of [WZG.03](WZG.03-hardware-evidence.md).

Keep these development tools in `bin/` and test support. They do not ship
in the archive. No command in this document enumerates devices, takes
ownership of a UART, changes network settings, reads keys, operates a
power supply or issues device commands. The separate in-process reader
can use a consumer-supplied UART owner only as specified below. All work
against equipment belongs to M8.

## Inputs and outputs

**WZG05-01.** Use the [WZG.04](WZG.04-qualification-runner.md) private
file, UTF-8 JSON, size, depth, node, key and digest rules. All objects
below are closed. Require canonical absolute paths and one private
workspace. All inputs are direct children, except for records inside
one private subdirectory. Refuse aliases, symlinks, extra files and
output replacement. Accept no executable, network address, device path,
credential, private payload or free text in a record. A pin is a lowercase
64-digit SHA-256 in hexadecimal. The operator retains the material
identified by each pin separately. Pins identify bytes. They do not
establish who produced them.

Use `mix pkg wotex-zigbee run --no-start bin/device_evidence.exs` with
exactly one command. No command starts a process to perform a check.

| Command and arguments | Result |
| --- | --- |
| `plan input output` | Validate a private inventory, bind the current reader and verifier, freeze all eleven checks and emit the plan pin. |
| `next plan pin directory` | Read the available records. Name the next selected check, its required observations and whether it needs a separate witness. Never issue or retry the operation. |
| `seal plan pin directory output` | Index the exact available record hashes in checklist order. Print the index pin. Missing and failed cases remain visible. |
| `review plan pin directory index index_pin` | Reread both pinned files, compare each record to its indexed bytes and derive a redacted report. |

The inventory has `version` (integer 1), `run_sha256` (unique private run
identifier), `inventory_sha256` (private equipment list), `cohort`,
`bindings`, `grants` and `samples`. The cohort has one pin for
each of `host`, `installation`, `adapter`, `coordinator`, `firmware`,
`protocol`, `network`, `policy`, `isolation`, `mains` and `sleepy`. These
identify the exact OS, runtime, installed package, USB identity, chip and
revision, NCP image, wire revision, key-free network inventory, policies,
isolation procedure and device builds with expected endpoint descriptors.
A change starts a new run.

`bindings` has a `mains` and a `sleepy` pin. Compute each from the
validated continuity profile and interview request for that role.
Use SHA-256 over `:erlang.term_to_binary({profile, request}, [:deterministic])`
on the selected runtime. Use the same validated inputs to take a sample.
The firmware pin must agree with the digest in that profile. Use
`Wotex.Zigbee.Reporting.installation_digest/0` for the installation
pin. Measure loaded modules, BEAM files, driver, runtime, platform and
reader at preflight and again on completion. Reject drift even when
the role and firmware match.

`grants` maps a nonempty subset of WZG.04 physical case IDs to distinct
case-specific operator grant pins. A missing grant leaves a check unrun.
Require the primary recovery grant before selecting cross-chip restore.
`samples` contains the two WZG.04 version 2 sample definitions, in role
order, with the [physical reporting limits](../plans/wotex-zigbee-completion.md#reporting-sample).
The plan contains `version` (1), `scope` (`device_review`), `inventory`,
`reader_sha256` and `cases`. Freeze the same case order and requirement
levels as the WZG.04 checklist. Include the required observation names
and a grant selection flag. The index contains `version` (1), `plan_sha256`
and `records`, an ordered array of `id` and `sha256` for each present file.

## Records and transitions

**WZG05-02.** Retain at most one `<id>.json` file per selected case.
A record contains `version` (1), `scope` (`device_observation`), `id`,
`plan_sha256`, `run_sha256`, `cohort_sha256`, `grant_sha256`,
`source_sha256` (independent source record), `outcome`, `observations`,
`witness` and `samples`. Compute the cohort digest over the canonical
encoding of the cohort, including its trailing newline. The operator
retains source pins independently of the records. Reusing the same source
for multiple cases is invalid.

Outcomes are `completed`, `failed` or `interrupted`. Observations map
case-specific names to `observed`, `failed` or `missing`. Missing entries
are missing evidence. The following independent observations are required
in addition to `released` (the consumer confirmed cleanup).

| Case | Required observations |
| --- | --- |
| `coordinator_usb` | `identity`, `exclusive`, `permission_refused`, `reopened` |
| `installed_firmware` | `version`, `image`, `drift_refused`, `reset_fenced` |
| `mains_interview` and `sleepy_interview` | `isolated`, `identity`, `descriptor`, `standard_attribute`, `opaque_attribute`, `source_match`, `configuration_error` |
| `reporting_soak` | `isolated`, `mains_window`, `sleepy_window` and both measured samples |
| `usb_recovery` and `power_recovery` | `pending_lost`, `stale_refused`, `reopened`, `fresh_interview`, `no_administration` |
| `isolated_backup_restore` and `cross_chip_restore` | `isolated`, `original_offline`, `identity`, `counters`, `one_time_import`, `peer_traffic` |
| `channel_migration` | `isolated`, `authorized_manager`, `pacing`, `channel`, `peer_traffic` |
| `key_rotation` | `isolated`, `pacing`, `sequence`, `counters`, `router_activation`, `sleepy_activation` |

Only USB and power recovery use a witness. Keep other `witness` fields
null. For these two cases `next` must pause at an explicit witness step.
A complete witness supplies `id`, `run_sha256`, a separate `source_sha256`
and `before_ms`, `stimulus_ms`, `recovered_ms` in strictly increasing
order on a single elapsed clock, from zero to 86,400,000 inclusive.
A missing witness leaves the result incomplete. Administration and
recovery records come from separately authorized external exercises.
The reader cannot perform those exercises.

**WZG05-03.** For a reporting run the operator supplies both the plan and
its independent pin, a role, an already opened exclusive owner, a verified
continuity profile, an interview request and an optional readiness signal.
Reject an unselected check, different profile or wrong role before a query.
Bind each role to the digest of the supplied profile and request under
the inventory's role binding. Use the existing WZG.03 reader to check the
firmware image, device identity, network snapshot, server endpoint and
source, and to measure a fixed window under its existing limits. No
discovery, implicit reopening, configuration, retry, closure or release
claim by the reader. The consumer owns cancellation, cleanup, permission,
the digest of the installed equipment and independent observation.

Return a sample with `role`, `cohort_sha256` (reader fingerprint),
`plan_sha256`, `events`, `reports`, `unrelated`, `repeated`, `outside`,
`rejected`, `dropped`, `framing_faults` and `longest_gap_ms`. Never retain
individual values. In a soak record, `samples` contains the two samples
in role order or the available prefix after interruption. In every other
record it is empty. Enforce the one million event bound, exact sum of
event categories, both window edges, a feasible longest gap given the
count and duration, and distinct role fingerprints. Derive the verdict
from the declared limits and counters. Reject a saved verdict field.

**WZG05-04.** Display ordered results as `not_run`, `incomplete`,
`interrupted`, `failed`, `changed` or `recorded`. A missing grant or absent
record cannot count as completed. A missing observation, contradictory
count, unknown field, drift, extra file, wrong index or uncertain cleanup
prevents a complete review. Keep explicit failures visible. Do not retry
an interrupted check. Require a new plan for replacements. Print no
identities, digest values, measurements or paths in the review. Always
return `physical_acceptance` as `not_assessed`. Even a complete set
requires independent review under WZG.03.

If `next` encounters a missing required grant, return `grant_required`.
For USB or power loss return `witness_required`. Return `collect` for a
missing selected read-only record and `import` for an external exercise.
Any started but unresolved row returns `review_required` before
proposing another check. Select granted checks before requesting a
missing grant. Skip unselected conditional rows. Return `ready_for_review`
only when all required and selected records agree.

Return exit 2 for invalid commands, plans or pins. Return exit 1 for
invalid evidence or an incomplete review, including a missing required
case. Return exit 0 for successful planning, a next-step listing, sealing
or a complete review. Keep the software runner, its report and its scope
unchanged. No version of this tool can promote software evidence.

## Acceptance

| Case | Requires | Check and falsifier |
| --- | --- | --- |
| WZG05-T1 | 01 | Freeze two different private inventories. Reject missing identities, unrecognized grants, preexisting outputs, duplicate keys, aliases and over-budget receipt inputs. |
| WZG05-T2 | 01–02 | Walk all eleven checks. Omit the witness, use the wrong run, swap the stimulus order, reuse a source and present a grant for another case. Preserve failures and interruptions. |
| WZG05-T3 | 02–03 | Use the UART driver and a private pseudo-terminal to exercise the in-process reader with distinct selected servers. Reject the wrong role, profile, grant or image before sampling. Check no extra writes and consumer-owned release. |
| WZG05-T4 | 03–04 | Change limits, counters, elapsed gap and role. Check both edges and exact classifications. Transplant a software record or change the cohort. No simulation earns physical credit. |
| WZG05-T5 | 01–04 | Compare two independent offline reviews. Alter, delete or add files after sealing. Verify the redacted checklist, conditional status and retained negative observations. |

## Source boundary

[WZG.01](WZG.01-library-contract.md) owns the UART protocol.
[WZG.02](WZG.02-network-zcl.md) owns the value and continuity contracts.
This procedure makes no additional wire, safety, certification, hardware
or release claim.
