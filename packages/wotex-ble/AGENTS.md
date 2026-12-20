# Wotex BLE package guidance

Wotex BLE (`packages/wotex-ble`, Hex `wotex_ble`) owns Bluetooth Low Energy
GATT values, bounded protocol operations through two explicit Linux BlueZ
backends (one-shot `busctl` and the persistent first-party C++ host with its
runtime guardian), pairing through a consumer Agent, Form mapping, the Runtime
Transport and subscription relay, and a neutral compatibility adapter. Wotex
core owns W3C Web of Things values and Wotex Runtime owns interaction
mechanics; consumers own policy, credentials, supervision, connection
configuration and canonical Property truth. Repository-wide rules are in the
root `AGENTS.md`.

## Invariants

- Production protocol execution uses the first-party C/C++ Port specified in
  WBL.07. The macOS CoreBluetooth SDK boundary uses Objective-C++17 with ARC.
  Generic build/fixture orchestration and assertions use Mix/ExUnit.
  Repository-owned runtime and fixture code uses Elixir, C or C++; Python is
  limited to required upstream build generators and is never a fixture runtime.
- Specifications state contracts declaratively; implementation status and
  evidence are separate. Do not write changelog or migration narratives.
- No database, Repo, migration, Ash, Phoenix, Ecto, Oban, global registry,
  application callback, framework integration or automatic network activity.
- Loading the dependency starts no process and performs no runtime filesystem
  access. Stateful transports start only through explicit calls or child
  specifications.
- Pure values never consult application environment, clocks or random sources.
  Transport time, identifiers, deadlines and ports have explicit ownership.
- Never fetch remote JSON-LD contexts. Preserve unknown Form extensions.
- TD 1.1 is the baseline. Label binding drafts as drafts; a mapped Form proves
  neither authorization nor a physical effect.
- Errors are structured, input and allocation limits explicit, security modes
  fail closed, and write requests are never silently retried.

## Where things are

- `lib/wotex/ble.ex`: the `Wotex.BLE` facade: compatibility callbacks,
  discovery, typed read/write, pairing, subscriptions and `profile/0,1`.
- `lib/wotex/ble/{uuid,address,peer,object_path,characteristic,value,procedure}.ex`:
  UUIDs, GATT targets, peer identity, D-Bus paths and scalar value codecs.
- `lib/wotex/ble/{client,session,port_call,subscription}.ex`: the client port,
  sessions and subscription handles.
- `lib/wotex/ble/bluez.ex` and `lib/wotex/ble/bluez/`: the BlueZ client, its
  persistent connection to the native host (`connection.ex`), artifact digest
  admission (`artifacts.ex`, `executable.ex`), bridge frames and replies
  (`frame.ex`, `response.ex`, `stream.ex`), the native report window
  (`report_flow.ex`), pairing (`pairing.ex`) and subscription owners.
- `lib/wotex/ble/{agent,challenge}.ex`: the consumer pairing decision boundary.
- `lib/wotex/ble/{mapping,transport,runtime_relay,runtime_frame}.ex`: Form
  mapping, the Runtime Transport and the relay that owns a persistent session
  for a Runtime subscription; `error.ex`: structured errors and Runtime classes.
- `lib/wotex/ble/native/`: the explicit native build (pinned libdbus source,
  command guardian, workspace and manifest); `lib/wotex/ble/software/`: the
  virtual-controller fixture build and run; `lib/mix/tasks/`: their Mix tasks.
- `priv/bluez/native/`: the C++17 host, C11 runtime guardian and command
  guardian sources, the vendored JSON header and the libdbus pin
  (`dependencies.json`).
- `priv/corebluetooth/native/`: explicit-clock operation ownership and the
  macOS Objective-C++ SDK owner and native process. The explicit builder is
  `lib/wotex/ble/core_bluetooth/build.ex`. `core_bluetooth.ex` and
  `core_bluetooth/{peer,characteristic,options,response,connection}.ex` own the
  explicit public Client, native routes and bounded session lifecycle;
  `core_bluetooth/{stream,report_flow}.ex` own stream admission and per-stream
  receiver credits. Both backends share `bluez/subscription_owner.ex` delivery.
- Specifications: `docs/packages/wotex-ble/specs/` (WBL.01–WBL.03,
  WBL.04–WBL.07; `catalogue.yaml` owns status). Plans, the qualification
  runbook and evidence: `docs/packages/wotex-ble/plans/` and `provenance/`.
- Fixtures: `priv/fixtures/` (contract, custody, native-port and integration
  corpora).
- Test support: `test/support/` (scripted clients, Runtime ports, native
  fixture compilation and lane selection, software peer configuration);
  `test/native/` (C/C++ component drivers and the native build image);
  `test/interop/native/` (command-guardian probes); `test/interop/virtual/`
  (virtual-controller images, guest scripts and the GDBus C++ GATT peer).

## Working on this package

| Tier | Command |
| --- | --- |
| 0 | `mix pkg wotex-ble test test/wotex/ble/<file>_test.exs`, or `mix impact Wotex.BLE.Module fun --run` |
| 1 | `mix check.fast --package wotex-ble` |
| 2 | `mix check` (full gate here) |

Native code (`priv/bluez/native/`, `test/native/`, `test/interop/native/`):
`mix native.lint --package wotex-ble` checks clang-format on the changed
lines (`--fix` formats them). The full gate adds `native_lint` (clang-tidy;
the D-Bus host and the bus test need the Linux libdbus build) and
`native_test` (on Linux, `test/interop/native_bus_test.exs` and
`native_host_test.exs` against that build; the other native tests run in
the ExUnit suite). On another host with Docker the Linux suite runs in the
Linux container of the native checks (`tooling/native/docker/linux.Dockerfile`);
without Docker it fails with a message.
`priv/bluez/native/vendor/` is never formatted or linted, and
`native_custody_test.exs` pins the digest of `custody.c`.

The full gate alone is `mix pkg wotex-ble check --no-retry` (equivalently
`WOTEX_PATH_DEPS=1 mix check --no-retry` inside `packages/wotex-ble`); it adds
dependency audits, Doctor, docs, the 95% coverage floor, Dialyzer, the archive
check and the application-free check. Run `mix dialyzer.pkg wotex-ble` in tier
1 when a typespec, a client callback or an inferred return type changed. The
ordinary test run needs `cc` and `c++`.

Tests by area, under `test/wotex/ble/` unless noted:

- Values, identities and codecs: `identity_value_test.exs`,
  `characteristic_test.exs`, `procedure_test.exs`, `pairing_value_test.exs`,
  `stream_value_test.exs`, `bluez_test.exs`.
- Form mapping and the facade contract: `mapping_test.exs`, `contract_test.exs`,
  `contract_fixture_test.exs`, `port_test.exs`, `health_test.exs`.
- Explicit write modes and Runtime queue evidence: `write_mode_test.exs`;
  `test/native/procedures_test.hpp` exercises actual private D-Bus command flags,
  exact MTU bounds, timeout/cancellation and late replies through the native lane.
- BlueZ bridge and persistent connection: `bluez_schema_test.exs`,
  `dbus_bridge_test.exs`, `stream_bridge_test.exs`,
  `stream_response_test.exs`, `report_flow_test.exs`,
  `native_process_flow_test.exs`, `native_startup_test.exs`,
  `native_artifacts_test.exs`.
- Native host components (compiled by the tests): `native_frame_test.exs`,
  `native_credit_test.exs`, `native_bytes_test.exs`, `native_output_test.exs`,
  `native_pages_test.exs`, `native_reports_test.exs`, `native_custody_test.exs`,
  `native_guardian_startup_test.exs`, `native_command_test.exs`,
  `native_contract_test.exs`.
- CoreBluetooth: `corebluetooth_operation_test.exs` is portable;
  `corebluetooth_sdk_test.exs` compiles the real SDK boundary against injected
  NSObject selector implementations on macOS. It constructs no real manager and
  makes no Bluetooth or permission request. Its notification cases consume the
  literal mode/control corpus and exercise
  start/stop callbacks, early values, shared credits, retired-route fencing,
  point/stream isolation and confirmed/unconfirmed cleanup. System-power cases
  inject exact IOKit C API signatures through `power.hpp`, exercise
  query/sleep/wake acknowledgement and observer cleanup, and traverse Host pipes
  during a submitted write. They trigger no real system sleep/wake. The
  `corebluetooth` native suite in
  `tooling/packages.yaml` selects `hosts: [darwin]`; Linux records it as not
  applicable and supplies no Mac qualification. Its sources require the Apple
  SDK, `-x objective-c++`, ARC and a macOS 14 minimum target.
  `corebluetooth_host_test.exs` runs portable independent Driver processes through
  the real framing/output loop and guardian, including unread stdout and active
  close. Notification cases consume the literal wire/mode corpora, retain shared
  credit through retirement, reject acknowledgements of unsent records and join
  concurrent callbacks with point operations. `driver.hpp` owns the production
  SDK/Host adapter; `notification_host_join` traverses it with actual injected
  framework selectors and real pipes. `corebluetooth_build_test.exs` runs an actual offline macOS build, its
  passive ready probe, read-only reuse and artifact-tamper refusal. This build
  test starts no manager or peripheral operation.
  `corebluetooth_client_test.exs` exercises public facade/Runtime point operations,
  a separate independent process peer, the production Host loop, route ambiguity,
  marker faults, queue bounds, caller/owner loss and actual native retirement.
  Its stream cases cover exact public claim, one-frame receiver admission,
  missing retirement, queued expiry, receiver/owner loss, shared credit and real
  Runtime Property/Event delivery. `corebluetooth_stream_test.exs` independently
  checks literal mode cells, consumed prefixes, forged receipts, retained routes
  and backend-specific Runtime metadata. `corebluetooth_archive_runner_test.exs`
  checks complete result accounting and assertion-only mutation classification.
- Native build and software fixture tasks: `native_build_test.exs`,
  `native_source_test.exs`, `software_fixture_test.exs`.
- Runtime integration, streams and error classes:
  `runtime_integration_test.exs`, `runtime_stream_test.exs`,
  `runtime_frame_test.exs`, `runtime_error_test.exs`.
- Locked Decimal parser boundary: `dependency_security_test.exs`.
- Package contents or `mix.exs` `package`: the full gate (archive check).

`bin/check_archive.exs --write-mode-consumers` additionally builds exact
core/Runtime/BLE archives and runs independent wire and Runtime consumers from
separate extracted dependency/build trees. Each has one passive-loading case,
five behavioral cases and two isolated assertion-only semantic mutations.
The wire fixture uses explicitly selected Elixir/Erlang launchers through the
guardian compiled from the archive; it is not a real BlueZ peer. The lane needs
`cc`, records exact identities and removes its complete owned workspace on
success or failure. Without the flag the ordinary archive check is unchanged.

`MIX_ENV=test mix pkg wotex-ble run --no-start bin/check_archive.exs --corebluetooth-consumers`
runs the separate macOS CoreBluetooth archive lane. It requires the installed
Apple SDK/toolchain and a provisioned offline Hex cache for the selected locked
runtime dependencies; it uses cached dependencies and contacts no hardware.
Separate Client and Runtime projects each run one passive-loading case, one
actual archived native build and seven behavioral cases. Each family catches
three isolated assertion-only semantic mutations. The independent C++ peer
imports only the archived JSON syntax parser and runs through the archived
guardian. No package-private validator or source-checkout test helper supplies
consumer behavior. The runner records archives, locks, source/peer/native build
identities and removes its complete owned workspace on success or failure.
The two consumer flags are mutually exclusive.

The explicit Linux AArch64 comparison in `test/interop/provisioned/README.md`
uses B01 outputs, an offline artifact cache, independent operator pins,
private buses and a GDBus peer. Run the installed consumer with read-only
inputs in a fresh, networkless process namespace. Do not attach a device or
the system bus. Check the assembly, staging, rejection controls and each
installed case separately from the virtual-controller lane.

No sibling package depends on `wotex-ble`; it uses only the public APIs of
`wotex` and `wotex-runtime`. Consumers call its public API, so list callers
with `mix refs Wotex.BLE.Module fun` and the tests to run with
`mix impact Wotex.BLE.Module fun` before changing a public function.

Explicit-only lanes, never part of a bounded change. Each takes a disposable
absolute workspace; the README Development section lists their prerequisites.

```console
# Native build: Linux, cmake, ninja, pkg-config, cc, c++, readelf, xz, Expat headers, network
mix wotex.native.build --package wotex-ble --workspace /absolute/disposable/dir
# Sanitizer component lanes (leak_audit is Linux only)
WOTEX_BLE_NATIVE_LANE=sanitizers mix pkg wotex-ble test <native component test files>
# CoreBluetooth process: macOS, installed Apple SDK/toolchain, no network or hardware
mix pkg wotex-ble wotex.ble.corebluetooth.build --workspace /absolute/disposable/dir
# Built host and private bus (tag interop), against a completed native workspace
WOTEX_BLE_NATIVE_WORKSPACE=/absolute/disposable/dir \
  mix pkg wotex-ble test --only interop test/interop/native_host_test.exs
# BlueZ virtual controllers: Docker with linux/arm64, cc, network
mix pkg wotex-ble wotex.software.build --workspace /absolute/disposable/dir
mix pkg wotex-ble wotex.software.run --workspace /absolute/disposable/dir
```

`test/interop/native_bus_test.exs` additionally needs `WOTEX_BLE_DBUS_SOURCE`
and `WOTEX_BLE_DBUS_BUILD` from a native workspace;
`test/interop/bluez_test.exs`, `test/interop/bluez_runtime_test.exs` and
`test/software/` run only inside the software lane;
`test/interop/bluez_device_test.exs` (tag `hardware`) needs
`WOTEX_BLE_BUSCTL` and `WOTEX_BLE_CHARACTERISTIC_PATH`.
`test/interop/corebluetooth_device_test.exs` (tag `hardware`) requires an
explicit Mac test fixture and independently pinned plan as described in
`docs/packages/wotex-ble/plans/qualification.md`. Both command cases can
transmit. Test the runner without hardware through the `probe` cases of
`corebluetooth_client_test.exs` and its independent C++ process peer.
Apply the shared
`.agents/skills/spec-delivery/SKILL.md` for public behavior and standards
claims and `.agents/skills/archive-validation/SKILL.md` for compatibility
claims.
