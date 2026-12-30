# WZG.04 — Qualification plans and repeatable software evidence

Version: 0.3.0. Updated: 2026-12-30. Status: implemented.
The [UART and offline store checks](../plans/wotex-zigbee-completion.md)
provide the independent peers for a planner, simulation runner and offline verifier.

## Scope and ownership

Give an operator one way to prepare a test plan, run the simulated cases
and see which real-device checks remain. Keep the tool in `bin/` and its
fixtures in `test/support/qualification/`. It is excluded from the Hex
archive. The operator owns private inventories, external pins and any
later device authorization. The runner owns only its disposable peers,
stores and children. No code in this milestone may enumerate, open or
modify a physical coordinator.

## Inputs, outputs and bounds

**WZG04-01.** Provide `bin/qualify.exs` with three explicit commands
under `mix pkg wotex-zigbee run --no-start`. All paths are absolute.
Require a private operator workspace, regular inputs and fresh outputs.
Reject symlinks, path aliases, unknown flags, repeated arguments and
overwrites. Supply a separate SHA-256 pin for the plan to run or verify.

| Command and positional arguments | Behavior |
| --- | --- |
| `plan inventory output` | Validate an inventory and emit the closed plan and its digest. Perform no device discovery or process launch. |
| `simulate plan pin directory` | Check inputs and run the complete software matrix once in a new private directory. No real-device selector exists. |
| `verify plan pin directory` | Read immutable inputs and results, recompute the verdict and print a bounded redacted report. No process or device start. |

Use closed UTF-8 JSON with unique keys, depth at most eight, 1,024 nodes
and 64 KiB per inventory or plan. Use lowercase 64-digit hex SHA-256 over
the exact retained bytes. Reject malformed or missing fields, sequences
out of order and unsupported versions. No map of user-supplied commands,
executable names, credentials, device paths or network keys is accepted.

* Inventory fields are `version` (integer 1), `installation_sha256`,
  `firmware_sha256`, `inventory_sha256` and `samples`. The last digest
  identifies a separately retained private inventory. All simulation
  identities are synthetic. Require exactly one `mains` and one `sleepy`
  sample in that order. Each uses the existing
  [reporting plan](../plans/wotex-zigbee-completion.md#reporting-sample)
  fields except `inventory_sha256`, supplied by the inventory. Use JSON
  integers, role strings and null for absent manufacturer. Apply the
  reporting limits and cap simulated samples at 5,000 ms.
* Plan fields are `version` (1), `inventory`, `source_commit` (40 lowercase
  hex digits), `package` (`packages/wotex-zigbee`), `runner_sha256`,
  `peer_sha256`, `cases` and `physical_cases`. Derive the identities from
  clean committed inputs. Include the fixed ordered software cases below
  and a distinct physical checklist. Freeze the exact installation manifest
  covering archive, driver, runtime, peer, sample reader and adapter.
* Physical rows cover coordinator and USB identity, installed firmware,
  mains and sleepy interviews, reporting soak, USB and power recovery,
  isolated backup and restore, channel migration and key rotation.
  Preserve separate required and conditional operations from
  [WZG.03](WZG.03-hardware-evidence.md). These rows have only the
  status `not_run` in simulation. The plan grants no physical authority.

## Preparing the private installation

Use one canonical absolute directory with mode 0700. Run the existing
archive checker with `--qualification-install DIRECTORY` on clean package
inputs. It builds the Hex archive and its isolated UART consumer and
retains a private copy of the package, adapter, driver and fixtures. Keep
the printed installation pin separately. The installation contract is in
`test/support/qualification/schema.json`. Check the package commit and
all component digests before planning, between cases and on verification.

Use the synthetic fields from `test/support/qualification/inventory.json`.
Replace the example installation and inventory digests with the actual
ones. The fixed firmware value represents the test verifier. The peer
reports server cluster 0 on endpoint 3, profile 260, attribute 0, type 32
and no manufacturer. The owner admits batches up to 32 and timeouts up to
3,000 ms. All inputs and outputs are direct children of the workspace.
Only archive preparation and simulation execute other programs.

Retain a separate observation per record. Positive reporting observations
contain the event category and millisecond offset for each receipt. The
other observations count completed assertions at the ExUnit case level.
A final `receipt.json` binds ordered record hashes to the plan. It cannot
establish who generated those records. The verifier derives the physical
checklist from the pinned contract and ignores no extra file.

## Requirements and transitions

**WZG04-02.** Check actual archive and runtime identities independently
of the plan. Refuse drift before running a case. Use the existing
isolated archive consumer, actual Circuits.UART driver and independent
`test/support/znp_pty.py` peer. Admit only the newly created slave path
through synthetic discovery. Bind a new owner epoch and verified firmware
to each case. Use the existing synthetic disk store for offline tests with
no serial owner. Never derive a real device path from simulated input.

**WZG04-03.** Run the following cases serially under one 15-minute
deadline, at most 60 seconds per case after archive preparation and
5 seconds separately for cleanup. Stop on interruption, identity drift
or resource loss. For a negative case, passing means observing the
specified refusal and absence of forbidden effects.

| Case id in plan order | Required independent observations |
| --- | --- |
| `negotiate` | Exact SYS_VERSION and firmware acceptance, a changed version refused and no unexpected serial bytes. |
| `interview` | Complete interview, adopted route, correct source match and rejection of an unrelated frame. |
| `reset` | Pending request fails across reset. Reopen, negotiate and interview afresh. Reject the old report. |
| `mains` and `sleepy` | Separate synthetic reporting windows. Compare literal peer counts against admitted sample counts and gap limits. |
| `loss` | Silence, repeated sequence, bad framing and queue loss cannot produce a passing sample. Exercise abrupt peer exit during a request separately from owner death and orderly hangup. |
| `offline` | Simulate store death on both sides of publication, stale restore and competing owners. Require one-time import and no serial writes. |

**WZG04-04.** Retain one closed record per started case with version,
plan and installation digests, case id, ordinal, elapsed milliseconds,
expected and observed outcome codes, case-specific counters, observation
digest and cleanup outcome. Cap each at 16 KiB and all retained redacted
observations at 1 MiB. For samples retain `cohort_sha256`, role, events,
reports, repeated, unrelated, outside, rejected, dropped, framing faults,
longest gap in milliseconds and `within_limits`. Include both edges of
the window. Recompute the limits from independent event offsets and
outcomes. Never trust a saved success flag. Exclude IEEE addresses, raw
payloads, credentials and private paths from exported results.

## Failure and continuation

Verify exact case membership, order, digests, trusted runner inputs,
counter agreement and resource release. Report each case as passed,
failed or not run. Distinguish invalid input (exit 2), incomplete or
failed evidence (exit 1) and successful requested operation (exit 0).
A successful simulation must say `software only` and retain every
physical row. Missing or extra cases, stale receipts, cleanup uncertainty
and contradictory results cannot pass. No automatic retry or resume.
A digest identifies bytes and cannot attest the truth of an observation.

## Entry and acceptance

Freeze schemas and independently authored positive and mutated examples
under `test/support/qualification/` before implementing the commands.
Keep machine-local outputs outside the archive and tracked tree.

`bin/qualification_installed_test.exs` checks the independently supplied
installation pin, tampers with separate copies of the archive, driver,
peer and worker, and requires rejection before any case starts. It runs
all seven cases twice in new directories, verifies both reports and
compares their counters. Check each observed gap against its own time
window. Scheduling can change its duration between runs. The installed
test never mutates the selected binaries or the original manifest.

| Case | Requirements | Stimulus and falsifier | Evidence |
| --- | --- | --- | --- |
| WZG04-T1 | 01–02 | Change a plan, role, binary, driver or firmware pin. Require refusal with no UART or store acquisition. | Pure and installed |
| WZG04-T2 | 02–03 | Run the entire matrix twice with fresh directories. Compare case identities and semantic outcomes. Check process, slave and store release. | PTY and disk |
| WZG04-T3 | 03–04 | Interrupt a window and inject silence, duplicates and queue drops. Recompute the gap and require the expected failed sample. | Independent peer |
| WZG04-T4 | 01, 04 | Delete, duplicate, alter or transplant a record, forge a passing limit or mark a physical row passed. Require verifier failure. | Offline |
| WZG04-T5 | 02–04 | Kill the peer and separately lose the owner. Check no new network administration, implicit reopen or orphan process. | PTY |

Use [WZG.01](WZG.01-library-contract.md) and
[WZG.02](WZG.02-network-zcl.md) for the TI CC26x2 SDK 2.30.00.34,
Monitor/Test revision 1.14, interview and continuity rules. Actual
coordinator measurements, device operations and physical report acceptance
belong only to the final hardware milestone.
