# Wotex Matter package guidance

Wotex Matter (`packages/wotex-matter`, Hex `wotex_matter`) owns Matter values
(paths, TLV, descriptors, reports), bounded Interaction Model operations,
commissioning and subscriptions through the first-party C++ connectedhomeip
controller Port, Form mapping, the Runtime Transport and stream relay, and a
neutral compatibility adapter. Wotex core owns W3C Web of Things values and
Wotex Runtime owns interaction mechanics; consumers own policy, credentials,
supervision, connection configuration and canonical Property truth.
Repository-wide rules are in the root `AGENTS.md`.

## Invariants

- Production protocol execution uses the first-party C/C++ Port specified in
  WMA.08. Generic build/fixture orchestration and assertions use Mix/ExUnit.
  Python is limited to required upstream build tools or justified independent
  test peers.
- Specifications state contracts declaratively; implementation status and
  evidence are separate. Do not write changelog or migration narratives.
- No database, Repo, migration, Ash, Phoenix, Ecto, Oban, global registry,
  application callback, framework integration or automatic network activity.
- Loading the dependency starts no process and performs no runtime filesystem
  access. Stateful transports start only through explicit calls or child
  specifications. No native binary ships or builds with the dependency.
- Pure values never consult application environment, clocks or random sources.
  Transport time, identifiers, deadlines and ports have explicit ownership.
- Never fetch remote JSON-LD contexts. Preserve unknown Form extensions.
- TD 1.1 is the baseline. Label binding drafts as drafts; a mapped Form proves
  neither authorization nor a physical effect.
- Errors are structured, input and allocation limits explicit, security modes
  fail closed, and write requests are never silently retried.

## Where things are

- `lib/wotex/matter.ex`: the `Wotex.Matter` facade: compatibility callbacks,
  named operations, commissioning, subscriptions and `profile/0,1`;
  `standalone.ex` implements the named operations.
- `lib/wotex/matter/{address,read_path,tlv,descriptor,endpoint_catalogue,path_results}.ex`:
  paths, bounded TLV, the descriptor registry and batch-read results;
  `{attribute_report,event_report,onboarding_material}.ex`: typed results.
- `lib/wotex/matter/{client,session,port_call,subscription}.ex`: the client
  port, sessions and subscription handles.
- `lib/wotex/matter/native.ex` and `native/`: the `Native` client over the
  first-party host: admission, Port connection, request bounds, wire decoding,
  report ledger, stream owner and process command.
- `lib/wotex/matter/{mapping,transport,runtime_oneshot}.ex`, `runtime_relay*`:
  Form mapping, the Runtime Transport and the relay owning a Runtime stream;
  `error.ex`: structured errors and Runtime classes.
- `lib/wotex/matter/bridge/endpoint_registry.ex`: pure WMA.09 endpoint identity,
  tombstone and restart-snapshot validation. This does not implement a native
  Matter server or alter the controller role.
- `native/{include/wotex_matter,src}/bridge_{server,resources,endpoints,endpoint_model}.*`:
  internal WMA.09 SDK lifecycle, resources, dynamic endpoint metadata and
  approved observation ownership; `native/testing/sdk_bridge_{server,endpoints}_test.*`
  form its separate test target. These bindings have no consumer-facing native
  Port or authenticated consumer command/write dispatch.
- `native/{include/wotex_matter,src}/bridge_credentials.*`: explicit native
  attestation/commissioning ownership, bounded input and secret retirement.
  `native/testing/sdk_bridge_credentials_test.*` supplies pinned development
  material only to the separate SDK test build. Production bootstrap and
  authenticated consumer execution remain open.
- `native/include/wotex_matter/bridge_{private_file,commissioning_input}.hpp`
  and `native/src/bridge_private_file.cpp`: bounded private material snapshots,
  observed-change refusal and owned binary commissioning input. Their native
  tests cover file custody, allocation/read/mutation refusal and secret clearing.
  These primitives install no provider and start no SDK server or process host.
- `native/include/wotex_matter/bridge_configuration.hpp` and
  `native/src/bridge_configuration.cpp`: bounded explicit bootstrap JSON values,
  with strict identity, path, commissioning-window and endpoint configuration.
  `native/testing/bridge_configuration_test.cpp` is a separate SDK-build fixture
  for decode/refusal/allocation ownership; it performs no SDK initialization.
  Configuration parsing does not load credentials or start a process host.
- `native/include/wotex_matter/bridge_bootstrap.hpp` and
  `native/src/bridge_bootstrap.cpp`: explicit private configuration/material
  loading with owned credentials, fixed refusal and temporary secret clearing.
  `native/src/bridge_logging.cpp` suppresses SDK log payload processing in the
  separate bridge profile. Its guarded `bridge_bootstrap_test.cpp` GN fixture
  tests loading, allocation/failure cleanup and provider preservation. Loading
  performs no provider installation, platform/server startup or network activity.
- `native/include/wotex_matter/bridge_sdk_bootstrap.hpp`, `bridge_device_info.hpp`
  and `bridge_ethernet.hpp`: configured internal SDK resource ownership after
  explicit private loading, public identity/interface boundaries, finite window
  expiry and joined store/provider cleanup. The server binding stops discovery
  and releases allocated advertisements before SDK memory shutdown. Separate guarded SDK lifecycle
  fixtures verify fixed receipts in normal/sanitizer builds. Production Port
  startup, authenticated dispatch and clock-rate qualification remain open.
- `native/include/wotex_matter/bridge_control.hpp` and `native/src/bridge_input.cpp`:
  bounded first-frame open, pinned ready/closed receipts and generation-scoped
  close. `bridge_output.*` can explicitly complete an active frame before a
  terminal control. Codec/output tests do not establish SDK process cleanup.
- `native/include/wotex_matter/bridge_process.hpp` and
  `native/src/bridge_process.cpp`: internal process coordination through an
  explicit SDK driver port, with bounded open/ready admission, joined input,
  original startup time and one cleanup deadline. The independent watchdog
  never takes SDK/custody/output locks. `native/testing/bridge_process_test.cpp`
  uses real pipes and child processes for twenty-five case families with a
  scripted driver. It exercises no SDK, authentication or observation application.
  Early input-retirement notification and descriptor-loss monitoring arm one
  cleanup deadline before custody can block. These CMake tests need only
  `WOTEX_MATTER_JSON_INCLUDE`, not an SDK tree. The explicit full
  native build also runs them with its pinned JSON input in both build modes.
- `native/src/bridge_host.cpp`: explicitly selected production bridge executable,
  composing the configured SDK driver, guarded receiver and finite renderer.
  It requires exactly `--configuration /absolute/private/configuration`, owns
  checked monotonic clock and signal cancellation, and uses existing stdin/stdout
  controls. `native/testing/bridge_host_test.*` executes the actual binary for
  twenty-six argument/private-input, lifecycle, observation, signal and pipe-loss
  families. The guarded bootstrap fixture supplies explicit development material;
  the production target has no fixture hooks. The explicit live software cohort
  covers selected authenticated BEAM/SDK paths; wider independent controller,
  reporting and installed-host qualification remain open.
- `native/include/wotex_matter/bridge_sdk_process.hpp` and
  `native/src/bridge_sdk_process.cpp`: internal SDK implementation of the process
  driver port, owning explicit private loading, receiver attachment, event-loop
  startup and joined resource/private-owner retirement. Its mandatory receiver
  port drains contexts under the SDK lock and accepts bounded result-ready
  notifications without that lock. The guarded
  `native/testing/sdk_bridge_process_test.*` fixture uses the actual SDK and real
  pipes for sixteen lifecycle, eleven approved-observation and six synchronous
  progress case families. Fixed read callbacks use synthetic metadata;
  production executable assembly and authenticated
  dispatch remain open. The explicit native build runs these cases in both modes and
  requires exact process-specific markers and exit statuses.
- `native/{include/wotex_matter,src}/bridge_sdk_receiver.*`: internal installed
  consumer receiver joining current fabric/ACL/metadata guards, live opaque Thing
  resolution and scoped request/result pipes. Synchronous read/write uses approved
  observation progress; retained invokes use an explicit native renderer and one
  completion worker. `Retire` joins the worker outside SDK locks before `Finish`
  drains contexts under that lock. The guarded `sdk_bridge_receiver_test.*`
  fixture covers twenty-six direct synthetic-principal/pipe cases in both modes,
  including actual Groups execution, stale write versions and fresh-process
  StartUpOnOff persistence. It establishes no authenticated transport or complete
  production executable/command renderer.
- `native/{include/wotex_matter,src}/bridge_observation.*` and
  `lib/wotex/matter/bridge/observation.ex`: pure bounded approved-state transport
  and exact correlated receipts. The separate native allocation fixture and
  `test/wotex/matter/bridge_observation_test.exs` cover nullable values, strict
  framing and preserved refusal output. The explicit BEAM connection owns
  sixty-four observation slots, non-reused IDs and receipt deadlines. The native
  reader validates generation/clock/replay and moves observations into the SDK
  driver's finite queue. `bridge_sdk_observations.*` owns one worker, reserves
  output capacity before admission and joins outside SDK locks before cleanup.
  `bridge_output.*` retains sixty-four receipt reservations through full output
  transmission separately from four controls and sixteen requests. The SDK process
  fixture checks actual state, refusal preservation and queue/result/probe progress
  while the SDK lock is held. An explicit `BridgeHandoffProgress` port lets a
  synchronous SDK callback advance one observation while preserving its SDK lock
  and original deadline. Separate publication runs without that lock, using the
  same sixty-four receipt reservations. The ordinary worker leaves SDK-blocked
  work queued; its borrowed progress owner remains alive through receiver Finish
  and joined SDK shutdown. Owner tests and actual provider-read pipe cases cover
  receipt-before-result, 64 observations, refusal, expiry and closure.
  Authenticated delivery and independent reporting
  peers remain open.
- `native/{include/wotex_matter,src}/bridge_handoff.*`: internal bounded request
  custody borrowed by the SDK server binding; `test/native/bridge_handoff_test.cpp`
  tests deadlines, generations and closure independently of the SDK.
- `native/{include/wotex_matter,src}/bridge_handoff_owner.*`: internal threaded
  custody with an explicit clock and synchronous waits that release its mutex;
  `test/native/bridge_handoff_owner_test.cpp` and
  `native/testing/sdk_bridge_wait_test.*` exercise host concurrency and actual
  SDK read waiting. Native Port and authenticated execution integration remain open.
- `native/{include/wotex_matter,src}/bridge_requests.*`: internal owned request
  metadata, bounded command payload copies and retained SDK invoke handles;
  `native/testing/sdk_bridge_requests_test.*` tests ownership with synthetic
  principal inputs. Native Port delivery and authenticated execution integration
  remain open.
- `native/{include/wotex_matter,src}/bridge_input.*`: internal bounded bridge
  result frames and an explicit cancellable descriptor reader;
  `test/native/bridge_input_test.cpp` and installed-provider real-pipe cases in
  `native/testing/sdk_bridge_wait_test.*` test correlation and custody closure.
  Consumer-facing Port startup and authenticated execution integration remain open.
- `native/{include/wotex_matter,src}/bridge_output.*`: bounded frame copies and
  one explicit writer, with reserved control capacity and custody closure on
  output loss. `test/native/bridge_output_test.cpp` and installed-provider cases
  in `native/testing/sdk_bridge_wait_test.*` cover pipe pressure, lock ordering
  and cleanup. Consumer-facing Port bootstrap remains open.
- `native/{include/wotex_matter,src}/bridge_request_frame.*` and
  `lib/wotex/matter/bridge/{wire,arguments}.ex`: native request encoding, strict
  BEAM request decoding and correlated result encoding, preserving original
  fabric scope and opaque owned payloads. `native/testing/bridge_request_frame_test.cpp`
  and `test/wotex/matter/bridge_wire_test.exs` cover both wire directions and
  allocation/boundary refusal. Native Port integration remains open.
- `lib/wotex/matter/bridge/{clock_projection,consumer}.ex`: pure, explicitly
  qualified clock projection and an explicitly started sixteen-slot consumer
  execution owner. Required policy and explicit mapping precede exact public
  ExposedThing dispatch; staged results retain credit until collection. Tests in
  `test/wotex/matter/bridge_{clock_projection,consumer}_test.exs` cover modeled
  expiry, policy, backpressure and cleanup. Native Port bootstrap, authenticated
  admission, actual clock qualification and authenticated native state integration
  remain open; the explicit connection separately owns observation delivery.
- `lib/wotex/matter/bridge/clock_probe.ex` and `native/src/bridge_input.cpp`:
  separate bounded clock controls, exact generation/probe correlation and native
  sampling under the custody mutex. Probe/sample codecs and native input tests
  cover refusal and unchanged request custody; `wait_clock_probes` exercises
  reserved replies while an actual SDK read waits. Clock-rate qualification and
  native process bootstrap remain separate obligations.
- `lib/wotex/matter/bridge/{connection,control}.ex`: explicit selected-process
  bootstrap, pinned generation receipts, ordered bounded execution, correlated
  probes, owner-only approved-observation delivery, non-suspending output and
  joined close. Configuration/Port helpers own validation, environment clearing
  and child cleanup. The real-pipe
  `bridge_{connection,connection_observation,control,port_process}_test.exs` tests
  use scripted hosts; live BEAM/SDK admission, authenticated execution and
  independent reporting integration remain open.
- `native/{include/wotex_matter,src}/bridge_guard.*`: retained-invoke and
  synchronous-attribute guards for exact fabric/credential scope, live metadata,
  timed/data-version requirements and current SDK ACL; `native/testing/sdk_bridge_guard_test.*` uses direct SDK APIs and
  synthetic principals, without transport or consumer-authorization evidence.
  Its explicit argument guard runs after bounded copying and before custody or
  handle admission. `native/testing/sdk_bridge_command_arguments_test.*` covers
  all 22 selected command schemas, their 35 mandatory fields, scalar bounds,
  unknown fields and nested lazy-list validation. Four receiver pipe families
  check actual refusal before consumer delivery and preserved ID/payload custody.
- `native/{include/wotex_matter,src}/bridge_replies.*`: scoped native rendering
  with copied principal/path/response-ID custody;
  `native/testing/sdk_bridge_replies_test.*` executes SDK Groups/Scenes with
  synthetic principal/key fixtures. Consumer policy remains separately owned.
- `native/{include/wotex_matter,src}/bridge_command_renderer.*`: explicitly
  attached finite native renderer after consumer completion/current guard checks,
  with command-specific response IDs and captured principal/timed metadata.
  `bridge_light.*` adapts SDK lighting controls/timers while public OnOff and
  scene snapshots use only approved observations. Command-generated OnOff is
  never persisted. The endpoint owner registers Identify and per-child lighting/
  scene handlers, joins Groups to Identify/Scenes and cancels timers on retirement.
  `native/testing/sdk_bridge_commands_test.*` drives eleven guarded SDK/pipe
  families, including every selected command, fresh-process persistence,
  callback retirement and independent light snapshots. It establishes no network
  authentication, physical effect or complete production executable.
- `native/{include/wotex_matter,src}/bridge_writes.*`: internal owned finite
  attribute values admitted to shared request custody;
  `native/testing/sdk_bridge_writes_test.*` tests SDK decoding and admission
  without consumer execution or approved-state mutation.
- `native/include/wotex_matter/bridge_provider.hpp`: internal SDK provider
  wrapper and explicit child receiver, preserving root metadata/operations and
  relaying notifications; `native/testing/sdk_bridge_provider_test.*` tests
  installed routing and lifecycle refusal. Authenticated execution integration
  remains open.
- `native/`: the C++17 controller host (`src/`, `include/wotex_matter/`),
  process-flow and resource test hosts (`testing/`), CMake and GN builds;
  `test/native/`: its C++ unit tests.
- `lib/mix/tasks/`: the explicit native and software tasks; `bin/`: the
  gate's archive and application-free checks plus the per-packet native and
  advisory lanes.
- Specifications: `docs/packages/wotex-matter/specs/` (WMA.01–WMA.08 and the
  WMA.09 target; `catalogue.yaml` owns status). Plans and evidence:
  `docs/packages/wotex-matter/plans/` and `provenance/`.
- Fixtures: `priv/fixtures/` (contract, native-port and integration corpora).
- `test/interop/exposed_bridge_test.exs` and
  `test/support/software/exposed_bridge.exs`: four explicit live production-host
  families joining public BEAM policy/ExposedThing dispatch to actual PASE/CASE,
  approved observations, subscription reports, current consumer/SDK denial,
  expiry, interrupted mutations, stored recovery, idle process loss,
  controller health, persistent restart and a separately built SDK
  `chip-tool` exercising all four writes. The guarded SDK bootstrap fixture
  exports explicit private development material and replaces/removes a controller
  signing key only for its refusal probes. The cohort checks/samples the Linux OS
  `CLOCK_MONOTONIC` value directly; it supplies no default library clock or policy.
  Root software receipts include the production/material binaries and SDK peer.
- `test/interop/exposed_bridge_commands_test.exs`: three additional shared-SDK
  live families exercise all twenty-two selected native command paths, response
  fields and approved scene snapshots; independent controller stores establish
  two fabrics and check group/scene isolation, consumer denial and root fabric
  removal. The explicit protocol Action performs only native bookkeeping and
  publishes no physical observation. Root key-set/map provisioning stays explicit.
- `test/interop/exposed_bridge_conflict_test.exs` drives competing data-version
  writes and subscription changes across two authenticated controller fabrics.
  The command tests also replace one controller from a fresh store, checking
  that an explicit consumer approval bound to its old principal, generation
  and fabric scope cannot carry over.
- Test support: `test/support/` (scripted clients, Runtime credentials and
  result transport); `test/support/software/` (build, run, scenarios, peers,
  manifests and the required-case inventory `acceptance.json`).

## Working on this package

| Tier | Command |
| --- | --- |
| 0 | `mix pkg wotex-matter test test/wotex/matter/<file>_test.exs`, or `mix impact Wotex.Matter.Module fun --run` |
| 1 | `mix check.fast --package wotex-matter` |
| 2 | `mix check` (full gate here) |

Native code (`native/`, `test/native/`): `mix native.lint --package
wotex-matter` checks clang-format on the changed lines (`--fix` formats
them). The full gate adds `native_lint` and `native_test`: the SDK-free value
library and its CTest build on the host; the SDK-bound sources build in the
pinned linux/amd64 container (`wotex.matter.native.build`, Docker), which
runs their CTest suite, normal and sanitized. clang-tidy analyses the
SDK-bound translation units in that image with LLVM added
(`tooling/native/docker/matter-sdk.Dockerfile`), on the compile commands
ninja exports from the GN and CMake builds; results are cached per
translation unit. The `.inc` peer fragments follow the SDK's style and are
excluded.

The full gate alone is `mix pkg wotex-matter check --no-retry` (equivalently
`WOTEX_PATH_DEPS=1 mix check --no-retry` inside `packages/wotex-matter`); it
adds dependency audits, Doctor, docs, the 95% coverage floor, Dialyzer, the
exact-archive check and the application-free check. Run
`mix dialyzer.pkg wotex-matter` in tier 1 when a typespec, a client callback
or an inferred return type changed. The ordinary test run needs only
`/bin/sh` and `/bin/kill`; it excludes `interop`, `software` and `hardware`.

Tests by area, under `test/wotex/matter/` unless noted:

- Paths, TLV and descriptors: `path_value_test.exs`, `tlv_test.exs`,
  `descriptor_boundary_test.exs`.
- Named operations and commissioning: `interaction_test.exs`,
  `interaction_boundary_test.exs`, `standalone_boundary_test.exs`,
  `commissioning_test.exs`.
- Subscriptions and recovery: `subscription_test.exs`,
  `subscription_recovery_test.exs`, `report_ledger_test.exs`.
- Native client, Port framing and admission: `native_contract_test.exs`,
  `native_frame_test.exs`, `native_request_test.exs`,
  `native_startup_test.exs`, `native_wire_test.exs`,
  `persistent_bridge_test.exs`, `admission_test.exs`,
  `process_command_test.exs`.
- Form mapping and the facade contract: `mapping_test.exs`,
  `contract_test.exs`, `port_test.exs`.
- Runtime integration and streams: `runtime_integration_test.exs`,
  `runtime_stream_test.exs`, `runtime_relay_test.exs`.
- Software-lane tooling (build, run, peers, scenarios, acceptance inventory):
  `software_*_test.exs`; peer workflows in `test/interop/` and stress/resource
  census in `test/software/` run only in the software lane.
- Locked Decimal parser boundary: `dependency_security_test.exs`.
- C++ host: `test/native/*.cpp`, only in the native lanes.
- Package contents or `mix.exs` `package`: the full gate (archive check).

No sibling package depends on `wotex-matter`; it uses only the public APIs of
`wotex` and `wotex-runtime`. Consumers call its public API, so list callers
with `mix refs Wotex.Matter.Module fun` and the tests to run with
`mix impact Wotex.Matter.Module fun` before changing a public function.

Explicit-only lanes, never part of a bounded change. They need Docker able to
run `linux/amd64` containers, `git`, `curl`, `tar`, `kill` and network access
for the pinned SDK sources and OSV. The workspace is a disposable absolute
directory outside the package, empty or holding a matching manifest:

```console
mix wotex.native.build --package wotex-matter --workspace /absolute/disposable/dir
mix pkg wotex-matter wotex.software.build --workspace /absolute/disposable/dir
mix pkg wotex-matter wotex.software.run --workspace /absolute/disposable/dir
(cd packages/wotex-matter && elixir bin/check_p01_native.exs)
(cd packages/wotex-matter && elixir bin/check_p02_native.exs)
mix pkg wotex-matter run bin/check_p03_native.exs   # also check_p04..p07_native.exs
mix pkg wotex-matter run bin/check_p03_advisories.exs  # also check_p02_advisories.exs
```

The installed bridge check in `bin/installed/live/installed-bridge.md` is a separate
explicit software lane. Run `mix pkg wotex-matter test bin/archive_members_test.exs --no-start`
for archive identity changes. Keep the existing six synthetic consumer cases.
The live lane requires pinned archives, a matching software build, private
test state and a dedicated isolated network. Keep raw SDK logs private.
The independent check in `bin/installed/independent/independent-controller.md` also needs
a separately pinned offline Matter.js installation. Keep test trust,
controller state and dependencies outside the package archive.

A native-only workspace cannot be reused for a software build. Native C++
changes require the affected native lanes; see the README Development section.
Apply the shared `.agents/skills/spec-delivery/SKILL.md` for public behavior
and standards claims and `.agents/skills/archive-validation/SKILL.md` for
compatibility claims.
