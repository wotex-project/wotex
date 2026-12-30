# Wotex BLE qualification runbook

This runbook qualifies a completed BLE source revision on operating systems,
architectures and devices that are not part of implementation. It does not
define public behavior and does not decide `implementation_status` in the
specification catalogue.

## Boundary

Implementation consists of the Elixir, C and C++ contracts, build and fixture
tasks, bounded ownership behavior, and executable tests owned by WBL.01–WBL.08.
Qualification establishes claims for a particular architecture, compiler,
sanitizer, guest, package archive or physical controller.

An unavailable runner leaves its claim unqualified. It does not turn
implemented source back into planned source. A skipped required case is never a
pass.

## Inputs

Qualify one clean commit. Record the commit, package path, lockfile digest,
BlueZ and libdbus pins, source and binary digests, compiler and linker
identities, operating system, architecture, BEAM versions, command lines, case
counts and result-artifact digests. Use a new absolute disposable workspace for
every native or software build.

Transient logs and receipts belong under `docs/tasks/local/wotex-ble/`. A
reviewed reproducible result may be added to `provenance/`; an older result is
never relabelled for changed source.

## Linux x86_64 matrix

The reference matrix uses Linux x86_64, Debian 12, GCC/G++ 12.2.0, CMake
3.25.1 and Ninja 1.11.1. Record native execution and binary translation as
different lanes.

For Elixir 1.18.4/OTP 27.3.4.15 and Elixir 1.20.2/OTP 29.0.4:

1. Run `mix wotex.native.build --package wotex-ble --workspace ABS`.
2. Run the ordinary native component, private-bus host and custody tests.
3. Run the ASan/UBSan and LeakSanitizer component lanes.
4. Run `mix pkg wotex-ble wotex.software.build --workspace ABS` with x86_64
   images and guest.
5. Run `mix pkg wotex-ble wotex.software.run --workspace ABS` and require the
   public interoperability and lifecycle-stress cases to execute. Verify
   the [paired writes](../specs/WBL.04-software-contract.md#paired-write-observations)
   in the guest trace and both independent reads. Retain the trace digest
   privately. Do not mount a host adapter or its system bus.
6. Confirm that owned processes, containers, ports, D-Bus connections,
   subscriptions, timers and virtual controllers return to baseline.

A missing compiler, sanitizer runtime, Docker/QEMU facility, kernel feature,
peer or response is `not_run` or failed, never passed. ARM64 results may qualify
an additional lane but do not qualify x86_64.

## Archive and consumer qualification

Build the package from the same clean commit, inspect its exact contents and
run the out-of-tree consumer without repository paths. Record whether
dependencies came from verified candidate archives or published packages.
Candidate-archive evidence is not published-artifact adoption.

## Physical controller

The hardware-tagged test requires an explicitly configured BlueZ controller and
characteristic path. Record controller, kernel, BlueZ, peer firmware, RF setup,
pairing policy, reconnect behavior and cleanup. Virtual-controller results do
not claim radio-frequency behavior, and absence of hardware does not block
source implementation.

## Installed CoreBluetooth

Run one of the [nine Mac cases](../specs/WBL.08-corebluetooth-host-v1.md#installed-mac-cases)
at a time on a dedicated peripheral under the consumer's control. Keep
the fixture private. Both command cases attempt a real write, including
the case that expects expiry. Use only a harmless payload on a dedicated
test characteristic. Independently arrange the required readiness state.
Never run a command case against a production endpoint.

Prepare a regular UTF-8 JSON file of at most 8,192 bytes at an absolute
path. Retain its lowercase SHA-256 separately. Reject duplicate keys,
unknown fields and plans that no longer describe the installation. Use
these common fields for all cases.

| Field | Required input |
| --- | --- |
| `case` | One case name from the contract |
| `inventory_sha256` | Lowercase SHA-256 of the private, independently checked Mac, controller, OS, SDK, permission, firmware and fixture record |
| `identifier` | Private canonical peripheral UUID on this Mac |
| `generation` | Fresh nonzero unsigned 64-bit integer |
| `timeout_ms` | Integer from 1 to 60,000 per operation and observation window |
| `pairing` | `system` |
| `executable`, `guardian` | Absolute paths to the deployed immutable host and guardian |
| `executable_sha256`, `guardian_sha256` | Independently retained lowercase SHA-256 values for those exact files |

The permission policy is always `require_authorized`. Only `denied` uses
the common fields alone. For every other case add `service` and
`characteristic` UUID strings that select exactly one readable route,
and `baseline_sha256` for the expected raw bytes. Include only the
additional fields for the chosen case.

- For the two command cases include `payload_base64` with 1 to 512 bytes
  in canonical padded Base64. The selector must support writes without
  response. The current native size limit still applies.
- For `reopen` include a fresh, distinct `replacement_generation`. The
  runner explicitly closes the first session before the second open.
- For the five streaming cases include `update_sha256` for the expected
  first raw notification. Select a route supporting notify. Trigger the
  update after subscription. For `sleep`, `revoked` and `adapter_loss`,
  wait for the runner's readiness line before applying the independent
  stimulus. Record its cause and time separately. The runner never changes
  host settings or initiates sleep.

Set `WOTEX_BLE_COREBLUETOOTH_PLAN` to the plan path and
`WOTEX_BLE_COREBLUETOOTH_SHA256` to the retained digest. Run only the
selected hardware file.

```sh
mix pkg wotex-ble test --only hardware test/interop/corebluetooth_device_test.exs
```

Record the plan digest and bounded observation alongside the private host
and peer trace. Verify native resources return to baseline. A missing
trace, uncertain effect, mismatched terminal result or unconfirmed cleanup
leaves the case open. The change to power or authorization and the native
queue state must be verified independently. The runner cannot distinguish
a spontaneous disconnection from a planned interruption.

For a software check use
`mix pkg wotex-ble test --only probe test/wotex/ble/corebluetooth_client_test.exs`.
It runs the same plan handling against an independent process peer and
never constructs a Bluetooth manager.
