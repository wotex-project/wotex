# Wotex Lab qualification runbook

This runbook qualifies a completed Lab source revision through artifact,
simulated-peer and hosting environments. Physical-device checks apply only
when a physical deployment is explicitly selected. This runbook does
not define public behavior and does not decide `implementation_status` in the
specification catalogue.

## Boundary

Implementation includes the Elixir and Rust library, the LiveView host, Svelte
islands, TypeScript client, Vite and Storybook builds, Nerves source, artifact
builders, validation scripts and their executable tests. Frontend code may use
the browser languages and Node-based build tools selected by WLB.11 and WLB.12.
The base `wotex_lab` library remains independent of those tools, and the
reference release starts no Node runtime process.

Qualification establishes that a particular package archive, OCI image, npm
archive, static site, hosted service, firmware image or physical device works
in its named environment. An unavailable credential, service, runner or device
leaves that claim unqualified. It does not turn implemented source back into
planned source.

## Inputs and records

Qualify one clean commit. Record the commit, package path, lockfiles, source and
artifact digests, dependency cohort, toolchains, operating system,
architecture, command lines, case counts, resource envelope and result-artifact
digests. Candidate archives and published artifacts are different cohorts.

Transient logs and receipts belong under `docs/tasks/local/wotex-lab/`. A
reviewed reproducible result may be added to `provenance/`; historical records
are never relabelled for changed source or artifacts.

## Simulator baseline

The default Lab qualification uses software devices and real local transports.
It requires no physical device, firmware flash or vendor account. The
[simulator catalogue](../labs/simulators.md) identifies the independent peers,
their pinned inputs and the Elixir tests that exercise WoTEx against them.
Testcontainers owns the new container peers' startup, readiness and cleanup;
ordinary package tests do not start Docker.

A protocol simulator supplies observable register, Property, Action or Event
behavior. A broker alone does not simulate a device, and generated readings
alone do not establish protocol interoperability. Record each demonstrated
boundary separately. Sensor dynamics and fault schedules use explicit inputs;
frontend code contains no fabricated device state.

## External collection without a dashboard

The default Workbench tests use the authenticated loopback listener.
They require no collector executable, dashboard, database or container
engine. To check a separate reader and writer, use the
[Prometheus 3.13.7 release](https://github.com/prometheus/prometheus/releases/tag/v3.13.7)
for Darwin arm64 or Linux amd64. Verify the archive against the upstream
checksum. Set `WOTEX_LAB_PROMETHEUS` to the absolute path of the extracted
executable. The runner checks it against
[the fixture pins](../../../../packages/wotex-lab/hosts/workbench/test/support/external_collector/expected.json).

Run this from the repository root with the browser, Grafana, GreptimeDB
and simulator switches unset.

```sh
WOTEX_LAB_PROMETHEUS="${WOTEX_LAB_PROMETHEUS:?set the pinned binary path}" MIX_ENV=test \
  mix pkg wotex-lab cmd --cd hosts/workbench mix test \
  test/wotex_lab_workbench/external_collector_test.exs \
  test/wotex_lab_workbench/metrics_scrape_test.exs \
  test/wotex_lab_workbench/metric_panels_test.exs
```

The test receiver checks the remote write headers and writer identity,
decodes Snappy and protobuf, and retains samples only in memory.
Compare the gauge, counter and histogram buckets for three scrapes across
two thermal runs. Require two denied scrapes and a fresh sample after
recovery. This verifies delivery independently of database persistence
and dashboard compatibility.

For the additional room case, prepare the [simulators](../labs/simulators.md)
and repeat with `WOTEX_LAB_SIMULATORS=1`. The test terminates the agent's
owner during startup and stops a replacement agent during a room read.
It uses Docker for the MQTT peer. It needs no UI, browser or database.

## External collection in Chromium

Only select this additional check to verify Grafana compatibility.
Prepare the same agent, Workbench assets and Playwright 1.66.1 with
Chromium. Preload the exact GreptimeDB and Grafana digests in
[the cohort helper](../../../../packages/wotex-lab/hosts/workbench/test/support/grafana_cohort.ex).
Docker must support a read-only mount of the disposable credentials
file and published loopback ports. A cached image alone does not opt in.

```sh
WOTEX_LAB_PROMETHEUS="${WOTEX_LAB_PROMETHEUS:?set the pinned binary path}" \
  WOTEX_LAB_E2E=1 WOTEX_LAB_GRAFANA=1 MIX_ENV=test \
  mix pkg wotex-lab cmd --cd hosts/workbench mix test \
  test/e2e/external_collector_test.exs
```

Verify the viewer case ran. It compares the same workload with database
rows and rendered panels. The harness selects a table legend with a
last-value column during import to expose readings to the browser.
Queries, titles, units, panel ids and label sets must agree with the
source. Check empty data, denied access, a scrape gap, recovery and
receiver failure separately.

For each selected check, inspect teardown for surviving processes, ports,
containers, networks or temporary state. Record the commit, package,
platform, pins, redacted observations, results and cleanup. Keep all
credentials and database contents private.

## Frontend source qualification

CI uses Chromium. The three-engine comparison below is a separate manual
exercise when cross-browser evidence is wanted. It is not a deployment
prerequisite. Use Chromium alone for the
[multi-protocol room](../specs/WLB.13-multi-protocol-room.md) and
[external collector](../specs/WLB.14-external-collector.md) checks.

Run `pnpm --dir packages/wotex-lab/hosts/workbench run check` for Biome,
the complete pnpm advisory audit, Svelte/TypeScript, pure frontend units, Vite
and asset budgets. The Workbench
gate also builds static Storybook. Install the matching Playwright browser
binaries in the test workspace. Run each engine separately from the
repository root with the same frozen frontend dependencies.

```sh
pnpm --dir packages/wotex-lab/hosts/workbench run storybook:build
for engine in chromium firefox webkit
do
  WOTEX_LAB_E2E=1 WOTEX_LAB_SIMULATORS=1 WOTEX_LAB_DOCUMENTATION=1 \
    WOTEX_LAB_E2E_BROWSER="$engine" \
    mix pkg wotex-lab cmd --cd hosts/workbench mix test test/e2e || exit 1
done
```

With browser tests enabled, omitting `WOTEX_LAB_E2E_BROWSER` selects
Chromium. An unrecognized value fails configuration. On macOS, use
Option-Tab for WebKit keyboard journeys that include buttons and links.
For 400% reflow Chromium switches metrics in the current page. Firefox
and WebKit start with a device scale factor of four. All three must
report that ratio, a 320 by 225 CSS pixel viewport and no horizontal
overflow. Exercise touch with a real driver tap in a touch context.
This emulates input and resolution on the test host.

The browser suite owns ephemeral loopback listeners and contexts. It covers
backend journeys, state/focus/reconnect behavior, responsive profiles and
server fallbacks. In static Storybook, select Light, Dark, High contrast
and System with the preview toolbar. Test System with both browser color
preferences. Verify keyboard selection, Escape and focus return. Each
emitted story must resolve the expected colors and pass the accessibility
addon in all five cases. Record the
engines actually exercised. The scans and browser journeys establish
source behavior only. WCAG conformance, packaged browser behavior and
native FigCraft prototype acceptance require separate evidence. The explicitly selected
Modbus browser cohort starts its own independent Testcontainers peer and checks
configured room selection, actual Property reads, separate Action approval and
register readback, peer loss, isolation and endpoint release. The separate
protocol suite covers lower-level register, exception, reset and bounds cases.
CI selects both on the current Lab lane after its source gate; ordinary tests
start neither Docker nor a browser.

## Candidate artifacts

Build and inspect the base package, Workbench source archive and release, OCI
image, generated npm archive, static documentation and static Storybook from the
same admitted cohort. Run each fresh consumer without repository paths or Git.
Record package contents, Software Bill of Materials (SBOM), licenses, advisory
review, runtime identity, health checks, resource limits and cleanup.

The optional HTTP check uses the Workbench's locked TypeScript
compiler and Node declarations. Point `CLIENT_ARCHIVE` at the
absolute path of the candidate npm tarball. From the repository root run

```sh
MIX_ENV=test WOTEX_LAB_E2E=1 mix pkg wotex-lab cmd --cd hosts/workbench \
  mix run --no-start ../../bin/check_control_client.exs "$CLIENT_ARCHIVE"
```

The check compares the tarball with the generated source and installs
it offline. Compile the consumer in strict mode with the installed client
declarations. An independent Node process imports the installed package
and uses all nine operations against an ephemeral loopback listener.
Check that a repeated request returns the same Run, a changed request
with the same key fails and a second room cannot read the Run. Compare
evidence for the returned digest and query the metric by its catalogue
identifier. Check refusal of the exported name, simulated cancellation, refusal of
late approval and explicit approval of a fresh simulation. Require
three Runs in the first room, none in the second and zero sessions
after revocation. Keep external Workbench profiles disabled.

Candidate-archive evidence does not establish Hex, container-registry or npm
adoption. Building a deployment artifact does not establish that a hosted
service serves it.

## Hosted adoption and publication

Publication, domain configuration, credentials, default-branch deployment and
remote service changes are maintainer actions. The implementation may supply
fail-closed workflows, manifests, preflight checks and rollback logic.

After a maintainer publishes or deploys an artifact, record its immutable
identity, public or private access decision, URL where applicable, response
headers, health result, browser cohort and rollback result. Repository
visibility changes are manual user-only actions and are never performed by
this runbook.

## Offline Nerves inspection

Select one of `rpi5`, `rpi3`, `rpi4` or `qemu_aarch64`. Compare its
supported cell in `mix native.plan --package wotex-lab` with the selected
lock, ABI and Mix target. Use [the firmware inspector](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/hosts/nerves/README.md#check-the-runtime-inside-a-firmware-archive)
on that locally assembled image. Keep the two digests, the tool
versions and the corresponding system's legal information. Reject
missing, duplicate or wrong-target fields and any nonzero exit. Never
substitute a host archive, another system or a development build for
a production image.

## Run a board runtime on a virtual platform

Use the [board runtime check](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/hosts/nerves/README.md#exercise-a-pi-build-without-a-board)
for one explicitly selected trusted build. Keep the `rpi5` reference
and any `rpi3` or legacy observations separate. Verify the SHA-256
of `nerves_system_qemu_aarch64-portable-0.4.2-31CF801.tar.gz` against
the [upstream asset list](https://github.com/nerves-project/nerves_system_qemu_aarch64/releases/expanded_assets/v0.4.2).
Its `images/Image` file supplies the virtual kernel. The [runtime
contract](../specs/WLB.08-distribution-and-compatibility.md#running-a-board-runtime-in-a-virtual-machine)
pins that file separately.

Record the emulator version, CPU, kernel, firmware, root and executable
digests and both observations. Confirm teardown before accepting them.
Keep the boot assertion unrun. The virtual machine lacks the physical
data partition and redirects its serial console. Its results cannot
establish that a board's storage, kernel, USB or radio works.

## Optional Nerves hardware qualification

Use `rpi5` for the reference run. Select `rpi3` or `rpi4` separately
when qualifying a compatibility target. Build from released or verified candidate
dependencies. Record the Nerves system and toolchain, firmware digest, licenses
and `fwup` result. On named hardware, test offline boot, the inert startup
contract, operator-invoked smoke, reconnect behavior and cleanup.
Record the observed boot result separately with the board identity
and the firmware digest. Retain the smoke's unmodified record alongside
it. A compiled target, two successful loopback reads and a thermal
proposal cannot establish that the board booted.

Host-target tests and firmware assembly are source or artifact evidence. They
do not claim a physical boot. This additional deployment qualification is
outside the default simulated Lab. The separate `qemu_aarch64` firmware
uses an isolated disposable disk. Check both readings on two runs and
keep the boot assertion unrun. Neither virtual check needs a board.

## Release and API decisions

The repository may generate compatibility reports and release dossiers.
Selecting a public release candidate, accepting an incompatible change,
declaring a stable API, tagging, publishing and changing visibility require a
human maintainer decision. No passing source or artifact gate makes those
decisions implicitly.
