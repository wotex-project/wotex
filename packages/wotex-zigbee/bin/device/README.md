---
id: zigbee-device-review
---

# Prepare a device review

Use this offline command for the final device milestone. For a software
exercise use [the qualification runner](../qualify.exs). Neither program
grants physical access.

## Prepare the workspace

Use an absolute, canonical directory `$ROOT` with permissions 0700 and a
private `records` directory below it. Keep retained inputs on the same
host. Use fresh paths for each run. See the [inventory and record
contract](../../../../docs/packages/wotex-zigbee/specs/WZG.05-device-evidence.md).
The [synthetic inventory helper](../../test/support/device_inventory.exs)
illustrates the shape. Its identities, grants, durations and thresholds
are for tests. Never copy them into a device run.

Choose the reporting targets and limits from the individual devices.
Identify one exact coordinator, image and host installation. Record a
digest for each selected grant. Keep USB loss and power loss as separate
checks, with a different witness record for each. Leave disruptive
checks unselected until the operator explicitly authorizes them.

Load the development reader in the installation that owns the existing
UART. Run from the package directory inside that consumer.

```elixir
Code.require_file("test/support/reporting.exs")
Code.require_file("bin/qualification/contract.exs")
Code.require_file("bin/device/plan.exs")
Code.require_file("bin/device/reader.exs")
alias Wotex.Zigbee.Check.Device.Reader

{:ok, installation} = Wotex.Zigbee.Reporting.installation_digest()
{:ok, mains} = Reader.binding_digest(profile, mains_request)
{:ok, sleepy} = Reader.binding_digest(profile, sleepy_request)
```

Put `installation` under `cohort.installation`, and the two role digests
under `bindings` in the private inventory. Measure the firmware and the
other identities independently. Save as `$ROOT/input.json`, then run
these commands from the repository root.

```console
mix pkg wotex-zigbee run --no-start bin/device_evidence.exs plan "$ROOT/input.json" "$ROOT/plan.json"
mix pkg wotex-zigbee run --no-start bin/device_evidence.exs next "$ROOT/plan.json" "$PIN" "$ROOT/records"
```

Supply the independently retained `plan_sha256` as `$PIN`. Use `next`
again after each observation. It returns a step and the names of required
observations. A `review_required` step stops progress. Retain the failed
or interrupted record before starting a new plan.

## Record observations

For each selected case, retain independent evidence privately. Save one
JSON file named after its case ID under `records`. Use the exact field
names in the contract. The source pin must identify evidence for this
check only. Record `released` only after independently checking cleanup.

For `reporting_soak` use an exclusive, firmware-verified handle on the
authorized isolated network. Keep the two returned maps in role order.
The reader inspects the network, interviews the selected peer, drains the
event queue and returns counters. It leaves the handle open. The caller
must close it even on failure. Use a separate owner when the procedures
for the two roles require it.

```elixir
Reader.observe(plan_path, plan_pin, :mains, handle, profile, mains_request)
Reader.observe(plan_path, plan_pin, :sleepy, handle, profile, sleepy_request)
```

A `witness_required` step needs a separate observer and a manual
stimulus. An `import` step requires independent evidence from the separate
authorized procedure. This program never runs those procedures.

## Seal and reread the evidence

```console
mix pkg wotex-zigbee run --no-start bin/device_evidence.exs seal "$ROOT/plan.json" "$PIN" "$ROOT/records" "$ROOT/index.json"
mix pkg wotex-zigbee run --no-start bin/device_evidence.exs review "$ROOT/plan.json" "$PIN" "$ROOT/records" "$ROOT/index.json" "$INDEX_PIN"
```

Keep the printed `index_sha256` separately as `$INDEX_PIN`. Indexing
preserves missing and unsuccessful observations. Review returns 1 for
incomplete evidence and 2 for invalid inputs or pins. A complete review
still reports `physical_acceptance` as `not_assessed`. Independently
check the retained source material and witness before accepting a device
claim.
