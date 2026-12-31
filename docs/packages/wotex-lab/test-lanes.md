# Test lanes and release candidates

The Lab checks that need Docker, Rust, Node, Maude or a full set of packages, and how to
build the files for a release.

## Lanes

The package gate runs none of these. Start each one yourself, inside
`packages/wotex-lab`.

| Lane | Command | Prerequisites |
| --- | --- | --- |
| Integration evidence, cookbook execution, source-cohort snapshots | `WOTEX_PATH_DEPS=1 WOTEX_LAB_INTEGRATION=1 mix test` | as for the conformance suite below |
| Conformance source suite | `WOTEX_PATH_DEPS=1 WOTEX_LAB_INTEGRATION=1 mix test test/wotex/lab/conformance_test.exs` | Rust/Cargo 1.85+ with rustfmt and Clippy; Darwin `sandbox-exec` or Linux Bubblewrap |
| MQTT broker (`:broker`) | `WOTEX_PATH_DEPS=1 WOTEX_LAB_BROKER=1 mix test` | Docker, `eclipse-mosquitto:2` pullable |
| GreptimeDB ingestion (`:greptime`) | `WOTEX_PATH_DEPS=1 WOTEX_LAB_GREPTIME=1 mix test test/wotex/lab/greptime_bridge_test.exs` | Docker, `greptime/greptimedb:v1.1.4` |
| Formal profile (`:maude`) | `elixir bin/provision_maude.exs`, then `WOTEX_PATH_DEPS=1 WOTEX_LAB_MAUDE=tmp/maude/maude mix check --no-retry` | network for the pinned Maude 3.5.1 download |
| Kernel containment (`:container`) | `WOTEX_PATH_DEPS=1 WOTEX_LAB_CONTAINER=1 mix test test/wotex/lab/kernel_containment_lane_test.exs` | Docker with the pinned `hexpm/elixir` image already present locally |
| Independent Modbus device (`:simulator`) | `WOTEX_PATH_DEPS=1 WOTEX_LAB_SIMULATORS=1 mix test test/wotex/lab/modbus_simulator_test.exs` | Docker; Elixir Testcontainers starts and removes the pinned PyModbus peer |
| Native containment helper tests | `elixir bin/check_native_containment.exs` | Rust/Cargo 1.85+ |
| Linux Bubblewrap containment | `elixir bin/check_linux_containment.exs` | Docker; sibling package directories without uncommitted changes |
| Source-cohort drift guard | `elixir bin/check_source_cohort.exs` | every source owner in `packages/` |
| Reference consumer | `WOTEX_PATH_DEPS=1 mix run --no-start bin/check_reference_consumer.exs` | Rust, prepared Workbench dependencies, cached Hex and native archives, Node and the locked pnpm on the Git-free path with an offline store. Docker must see the same temporary directory for broker fixtures. Unavailable service lanes are recorded as `not_run` |
| Base Mix and Mix.install archive consumers | `WOTEX_PATH_DEPS=1 mix run --no-start bin/check_archive_consumer.exs` | public dependencies in the local Hex cache |
| Workbench archive | `WOTEX_PATH_DEPS=1 mix run --no-start bin/check_workbench_archive.exs` | public dependencies and platform precompiled archives in the local Hex cache |
| TypeScript client drift, Node tests, npm archive shape | `WOTEX_PATH_DEPS=1 mix run --no-start bin/generate_typescript_client.exs --check` | Node and npm |
| Workbench OCI source shape | `elixir bin/check_oci_source.exs` (`WOTEX_LAB_OCI_CHECK=1` adds Docker's build-graph check) | Docker only for the build-graph check |
| Workbench OCI runtime | `elixir bin/check_oci_runtime.exs --image "$WOTEX_LAB_OCI_IMAGE" --output "$WOTEX_LAB_OCI_OUTPUT"` | An explicitly built local image ID and a new absolute output directory; Docker; no image pull |

## Conformance and containment

The full conformance source suite requires Rust/Cargo 1.85+ with rustfmt and
Clippy, plus Darwin `sandbox-exec` or an admitted Linux Bubblewrap environment.
It explicitly builds and checks the external Rust helper and feature-gated
test probes. No Python interpreter is used. This is separate from compilation
or first-tensor use of the base package. On a Docker host, the Linux lane runs
the same suite through Bubblewrap in a pinned image.

For a reviewed local conformance target, provision the helper explicitly:

```sh
cargo build --locked --release --manifest-path priv/conformance/native/Cargo.toml --target-dir tmp/contained-exec --bin wotex-contained-exec
```

Record the resulting executable's reviewed SHA-256 and pass
`launcher: %{executable: absolute_path, digest: expected_digest}` to
`Wotex.Lab.Conformance.Containment.external_map/5`. The API verifies that
descriptor; it never compiles, downloads or discovers a helper. The package
includes source, not platform binaries. See the
[native containment decision](decisions/0006-native-containment-executable.md)
for the sampled-limit, hostile-target and deprecated macOS sandbox limitations.

An untrusted target needs `Wotex.Lab.Conformance.KernelContainment` instead: a
digest-pinned OCI image run through an operator-provisioned container runtime
with no network, a read-only root, hard cgroup memory and process limits and a
PID-namespace deadline. It never pulls an image. The container lane runs both
core corpora and the hostile probes against the pinned `hexpm/elixir` image.
See the [kernel-isolated profile decision](decisions/0009-kernel-isolated-conformance-profile.md)
for its trusted runtime, kernel and image boundary.

The kernel test lane normally uses the default Docker socket. For a local
engine with a per-user Unix socket, pass its endpoint explicitly. Check that
the active context names the local engine you intend to use.

```sh
DOCKER_HOST="$(docker context inspect --format '{{.Endpoints.docker.Host}}')" \
  WOTEX_PATH_DEPS=1 WOTEX_LAB_CONTAINER=1 \
  mix test test/wotex/lab/kernel_containment_lane_test.exs
```

The test puts a [Docker context](https://docs.docker.com/reference/cli/docker/context/create/)
in a [private client directory](https://docs.docker.com/reference/cli/docker/#change-the-docker-directory)
and deletes it with the test home. It accepts only `unix:///absolute/path`
overrides. Unset `DOCKER_CONTEXT` so the same engine handles every probe and
cleanup command. The socket stays on the client side. The container receives
neither the context nor the endpoint.

## HTTPS keys and SSE receivers

Run the following command at the repository root.

```sh
BUILD_WITHOUT_QUIC=1 mix pkg wotex-lab test \
  test/wotex/lab/http_header_key_test.exs \
  test/wotex/lab/http_destination_test.exs \
  test/wotex/lab/http_test.exs \
  test/wotex/lab/sse_session_test.exs \
  test/wotex/lab/sse_parser_test.exs --warnings-as-errors
```

[WLB.04](specs/WLB.04-runtime-and-network-adapters.md#https-header-api-keys)
uses disposable loopback listeners and the package's test CA. The tests
include a deliberate TLS trust failure, an echoed header, a refused
subscription and an explicit reopen with fresh credentials. A separate
peer withholds its first response so owner loss can be tested without
waiting for a production timeout. No external service or local secret is
needed. The broker and simulator lanes have separate prerequisites.

## Brokers, databases and Maude

Each broker test starts a disposable broker on an ephemeral loopback port,
uses its own topic prefix and removes the container when the suite ends. The
GreptimeDB lane starts a disposable `greptime/greptimedb:v1.1.4` standalone
container on an ephemeral loopback port, pushes real collector snapshots
through the remote-write bridge, reads them back through the HTTP SQL API and
removes the container when the test ends. The formal profile needs a Maude
executable (GPL-2.0, not part of this package). `bin/provision_maude.exs` is
the explicit way to get the pinned 3.5.1 release: it downloads the archive for
your platform, refuses any digest other than the recorded one, unpacks it
under `tmp/maude` and prints the path. The library itself never downloads or
starts an engine.

The reference-consumer script runs every suite with the lanes this machine can
support and writes an evidence record that names which lanes ran. Archive
consumer and Workbench archive runs are explicit release-readiness work; see
[WLB.08](specs/WLB.08-distribution-and-compatibility.md)
for those gates. The Workbench check extracts the candidate release into a
fresh directory and verifies its reader and search asset over loopback. Its
optional output directory receives the tested tar and the host source tar.
Source-cohort snapshots, external services, native tools and
cookbook execution refresh evidence; separate release gates do not claim
OCI runtime, hosted or hardware evidence.

## Cleanup after a test process exits

From `packages/wotex-lab` run the parent checks without any containers.

```sh
WOTEX_PATH_DEPS=1 mix test test/wotex/lab/reference_services_test.exs
```

With Docker available, run the interruption test. It starts a control
broker and waits for a second broker to answer MQTT. The child then
halts before its test exit hook can run. The parent must report the
leak even when recovery succeeds. The test checks the container,
its volumes and its private directory, then publishes to the control
broker. It needs no device or standing service.

```sh
WOTEX_PATH_DEPS=1 WOTEX_LAB_BROKER=1 mix test test/wotex/lab/reference_services_broker_test.exs
```

For the full [reference check](specs/WLB.08-distribution-and-compatibility.md#service-cleanup-in-the-extracted-tests),
cache the exact images from `bin/support/reference_services.exs` for
the lanes you want to run. The parent checks them locally and records
the selected digests. A missing image leaves its lane at `not_run`.
After a selected suite exits, each inventory or removal command has
a ten-second deadline and 16 KiB output limit. The parent accepts
at most 32 full IDs. A failure to confirm ownership stops removal.
If the parent or engine itself is lost, inspect the affected private
run directory and its matching `wotex-lab-reference` label manually.

## Extracted test sources and MQTT dependency selection

The [archive checks](specs/WLB.08-distribution-and-compatibility.md)
apply to the packaged library and the extracted test consumer separately.
Build the test harness with the guest console, guest supervisor, firmware
inventory and runtime readers required by `nerves_guest_test.exs`,
`nerves_firmware_test.exs` and `nerves_board_test.exs`.
Check that each helper contributes to the reference digest. A missing
helper must fail before the hardware-free tests can count as executed.
Do not add those test files or helpers to the published Lab library.

The Workbench selects the TCP-only MQTT client in development and tests.
Use the same version requirement as the Lab. The Workbench must supply
its own build environment when it installs Lab through Hex. Check that the
client resolves in the extracted consumer, the QUIC dependency stays
disabled, and the host's production graph stays free of this test selection.
The package consumer must build with Git absent. Validate with a local
broker. Use an isolated network. Verify that physical devices, accounts and
dashboards are unnecessary.

The Workbench's checks of dependency audit reporting use
`tooling/advisory-warning.sh`. Place a verified copy outside both
extracted projects, under the disposable directory. Include its digest
in the source identity and recheck both copies before accepting the
results. A failed audit without a finding must still fail. The reporting
script is a test input. It belongs to neither archive.

At `2c470b774bf724990080d183ec2c95a2a2f4ac98`, the check ran
in `packages/wotex-lab` with `WOTEX_PATH_DEPS=1 mix run --no-start bin/check_reference_consumer.exs`.
It used a disposable broker and database, Maude 3.5.1 and the test
harness from the same commit. The consumer had no Git on its path.
The staged advisory script matched the input digest. MQTT resolved
for tests and remained outside the production dependency selection.
The parent confirmed service cleanup using the same two image digests
as startup. The broker and database were cached by digest. The optional
dashboard was left off.

| Suite | Passed | Excluded |
| --- | ---: | ---: |
| Checkout | 36 | 23 |
| Extracted Lab | 490 | 39 |
| Extracted Workbench | 419 | 211 |
| Large files | 2 | 12 |
| Formal checks | 3 | 24 |

At the same revision, `WOTEX_PATH_DEPS=1 mix run --no-start bin/check_archive_consumer.exs`
resolved the base application from nine archives. Both the Mix project
and `Mix.install` ran without Git. All 22 base assertions passed.

These counts belong to that revision. Run the check again after
changing a source input. Physical adoption and publication require
their own evidence.

## Build release candidates

The builder writes only to a new absolute directory. Its default mode creates
the closed Hex, npm and reference-host source cohort. Release mode also builds
the clone-free Workbench release and the combined static documentation and
Storybook archive. Supply the organisation documentation checkout for
offline collection. The optional renderer source pair works as in the
Workbench archive check.

```sh
mix run --no-start bin/build_artifacts.exs \
  --output /absolute/new/candidates \
  --workbench-release \
  --organisation-source /absolute/wotex-profile

mix run --no-start bin/check_distribution.exs \
  --artifacts /absolute/new/candidates \
  --require-release
```

The manifest binds every artifact's size and SHA-256. Validation recomputes
those values, enforces the closed candidate layout and inspects archive paths.
Neither command publishes, uploads, deploys, tags or changes visibility.

## Reference hosts and the TypeScript client

The reference hosts are separate Mix projects inside this package, run from
their own directories with their own `README.md`: `hosts/workbench/` (the
Phoenix LiveView Workbench, gate `WOTEX_PATH_DEPS=1 mix check --no-retry`) and
`hosts/nerves/` (Raspberry Pi 5 reference firmware and compatible targets, host-cohort gate
`WOTEX_PATH_DEPS=1 MIX_TARGET=host mix check --no-retry`). The full gate runs
both as its `workbench` and `nerves_host` tools;
`mix pkg wotex-lab check --no-retry --only workbench` runs one alone. The fast
gate, `mix check.fast --package wotex-lab`, compiles, format-checks, lints and
tests both hosts after the package. The full gate's `optional_deps` tool
compiles the package without any optional dependency, with warnings as errors
and in its own build path (`_build/no_optional_deps`), and
`bin/check_optional_deps.exs` then proves that the features needing an absent
dependency answer with typed errors. The generated TypeScript
client in `clients/typescript/` is written by
`WOTEX_PATH_DEPS=1 mix run --no-start bin/generate_typescript_client.exs --write`
and checked with `--check`. The client tests import `@wotex/lab-client`.
The local artifact builder additionally installs the actual tarball in
a fresh offline npm project. It checks all five files against the
generated projection and repeats the tests there.

To exercise the client over HTTP, use the checkout with the Workbench's
locked frontend dependencies installed. Set `CLIENT_ARCHIVE` to the absolute path of the tarball in the candidate's
`npm/` directory. From the repository root, run

```sh
MIX_ENV=test WOTEX_LAB_E2E=1 mix pkg wotex-lab cmd --cd hosts/workbench \
  mix run --no-start ../../bin/check_control_client.exs "$CLIENT_ARCHIVE"
```

This check starts a Workbench on a fresh loopback port and uses two
disposable rooms. Its Action approval applies only to a simulation.

## Workbench archive

The explicit Workbench archive lane (`bin/check_workbench_archive.exs`)
uses the locked DocShell and Phoenix Assets archives by default. To qualify
local renderer sources, supply both `--doc-shell-source` and
`--phoenix-assets-source` with paths to their Mix projects. A single override
fails before staging. The gate checks the deterministic CycloneDX 1.7 production SBOM at
`priv/provenance/workbench-bom.cdx.json`. The full gate's API-surface check
records Lab exports, behaviours, struct keys, typespecs and documentation
identities in `priv/provenance/wotex-lab-api.json`; drift requires explicit
regeneration. The compatibility review digest-links that inventory, the exact
minimum/current toolchains and every source/qualification decision boundary in
`priv/provenance/wotex-lab-compatibility.json`. These are release-review inputs,
not a stable-API or public-candidate claim.
