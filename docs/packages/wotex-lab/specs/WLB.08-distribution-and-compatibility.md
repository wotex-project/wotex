# WLB.08: Distribution, compatibility and release evidence

Specification version: 0.16.1. Contract: accepted. Source status: the workspace
switch, the base/profile dependency split, the package content gate, the
source-cohort guard, the base archive-consumer gate, the full-host Workbench
archive/release gate, CycloneDX production-closure SBOM, public API snapshot and
generated npm client installation check are implemented. The base archive gate proves
both a fresh Mix project and a fresh `Mix.install` consumer against the same
private registry with Git unavailable. The contained reference consumer, local
artifact builder, distribution validator, offline static-documentation builder
and compatibility-readiness report are implemented. The
Workbench also has a digest-pinned, non-root OCI Dockerfile, data-free health
route, offline image-source gate and explicitly selected Elixir runtime gate.
A local candidate image exercises the selected archive cohort independently of
public Hex/image adoption; the default build still requires its Hex dependencies.
Published npm/Hex/container adoption, hosted
deployment and on-device evidence are qualification states governed by the
[qualification runbook](../plans/qualification.md), not missing source. The
original firmware project, exact Nerves
system/toolchain lock, inert host smoke and source gate are implemented under
`hosts/nerves/`. Firmware targets start the pinned bootstrap and include the
required VM startup template. Source assembly requires the documented host
tools; archive integrity, trusted signing and physical boot are separate checks.

Version 0.16.1 implements the [board runtime check](../plans/qualification.md#run-a-board-runtime-on-a-virtual-platform)
in `bin/check_nerves_runtime.exs`. It shares the inspection and smoke
checks with the existing commands. Failure to start a target remains
visible even when the emulator itself exits successfully.

Version 0.16.0 specifies an [optional ARM runtime check](#running-a-board-runtime-in-a-virtual-machine).
It exercises the packaged Pi 5 application before a board is available.
Each compatible target can also be checked independently.
Offline inspection, the existing virtual system and all host
defaults remain unchanged.

Version 0.15.1 implements the [parent check](../test-lanes.md#cleanup-after-a-test-process-exits).
Service discovery, startup and cleanup use the same pinned images.
The reference runner bounds each engine query. Failure to read a
valid runner receipt unwinds the checks for surviving services.

Version 0.15.0 adds [service cleanup](#service-cleanup-in-the-extracted-tests)
outside the extracted test VM. It changes the test harness and adds an
assertion to its reference record. The packaged modules, dependency
selection and host defaults are unchanged.

Version 0.14.3 supplies the [extracted reference check](../test-lanes.md#extracted-test-sources-and-mqtt-dependency-selection).
It verifies the test inputs and compares the Workbench's test and
production dependency selections. The library and its optional host
profiles keep their existing requirements.

Version 0.14.2 binds the reference test harness to its firmware readers
and the repository's advisory reporting script. Run the tests on
extracted projects in an isolated directory. Preserve the relative
layout needed to find the script within that directory. Check both the
source and the staged copy against the original digest. Include the
digest in the reference record. A missing script, a symbolic link or a
different digest fails the check. Keep these test inputs out of the shipped
libraries and reference host.

In development and tests the Workbench selects its existing TCP
build of the optional MQTT client even with the Lab installed from
a registry. The selected requirement must agree with the Lab. Its
build options must not add the client or its QUIC dependency to the
production host.

Version 0.14.1 supplies the [firmware inspection procedure](../plans/qualification.md#offline-nerves-inspection)
and separate artifact descriptors for the three boards and guest.

Version 0.14.0 adds offline inspection of a locally built firmware
archive. Match each target to its own root inventory entry. Check the
packaged runtime independently of the archive's architecture label.
Host builds, firmware builds, guest runs and physical boot remain
separate evidence.

Version 0.13.0 selects Raspberry Pi 5 as the reference board. The
ordinary host build still needs no firmware toolchain. A separate
emulated system exercises the startup path with no radio or network.
Existing Pi 4 firmware and historical results keep their original
identities. Host-only smoke records now name the host in the scenario
and boot assertion as well as the inputs and outcomes. Compare the
target field before comparing results across revisions.

Version 0.12.1 records the Mix target at compile time. The smoke tests
the numerical result and the two loopback reads. It cannot observe
physical boot. A runtime configuration change or execution of the target
code in a guest must leave the boot check unrun.

Version 0.12.0 checks the exact generated client during local artifact
assembly. Before packaging, render all six files from the OpenAPI
projection and the Lab license. Match the regular source files byte for
byte. Require the five published members once each, including both
`dist` files, the license, README and package metadata. Exclude source
and tests. Bound compressed and expanded input separately at 128 KiB.
Compare member types, lengths, names and bytes before installation.

Install a private copy of that archive with npm offline and lifecycle
scripts disabled. Use a fresh project and cache outside the package
tree. Check the installed files and absence of additional packages
before and after running the Node tests through the public package
name. Recheck the archive bytes, report their SHA-256 and remove the
temporary project. Include the generator, client files and acceptance
tests in the source digest. The local installation grants no publication
or registry adoption status.

Version 0.11.0 keeps the ordinary Workbench reference run independent of
Maude. When the operator supplies the engine, it also exercises the installed
Workbench with that exact engine in a separate process.

Version 0.10.1 includes the publication batch helper in the inputs of
the Workbench archive check. Keep its explicit release smoke sample
separate from the full-site browser checks in WLB.12.

Version 0.10.0 separates checkout checks, installation and the contained
reference tests. Run checkout-only tests for the documentation tree, source
packaging, renderer staging and Git fixtures before restricting the executable
path. Count these separately from installed consumers. Build the hosted worker
in that preflight. Pass its exact manifest digest to the installed Workbench
test and verify both outputs and the runtime there before starting the broker.
Build Storybook twice in the checkout, require equal manifests and the exact
source revision, then verify the pinned manifest and adopt the resulting
artifact in the Git-free Workbench.

Resolve both graphs from one private registry. Admit the ten local archives
including Modbus, and verify that resolution adds only local entries to each
public lock. Repeat with the lock enforced. Inspect both resolved graphs,
compile dependencies and build the Workbench frontend from its frozen offline
pnpm store. Use the extracted host under the extracted Lab harness so the
shared simulator and child environment helpers belong to the same attempt.
Use the four cached native inputs required by the test graph, including
the Storybook Markdown renderer. The production Workbench closure stays
separate. Require three unavailable-document responses over MCP in the
extracted Lab suite. Fixture, provenance and model resources stay readable.

Version 0.9.23 requires the base archive to ship precisely
`priv/documentation/cohort.json` in its documentation directory.
Require the complete set of eleven checks in each installation,
including the source lock digest, catalogue membership and absence
of the documentation checkout. Refuse missing or repeated results.

Version 0.9.22 checks the release and static readers together when the
Workbench archive check receives both a pinned publication and `--browser`.
Run the publication cases first. Require zero sessions in the release VM
before any experiment. Both reader and experiment results must pass before
the check exports either archive.

Version 0.9.21 adds `--browser` to the disposable Workbench archive check.
Use the release's bundled runtime, the extracted static manifest and a
fresh loopback port. An independent Chromium client must complete both
the mounted and fallback journeys before the check accepts the archive.
The default HTTP check remains available without browser dependencies.

Version 0.9.20 adds an optional trusted release input to the Workbench
gate under [WLB.12](WLB.12-unified-documentation.md). Select
`--documentation-root` and `--hosted-digest` together. An invalid pair
fails the run. With neither flag the gate builds its browser fixture.
The input record distinguishes the two and includes the hosted manifest
digest in either case.

Version 0.9.19 requires the archive gate to boot the exact release tar
from a new private directory with a cleared environment, a fresh home and
no Git on PATH. The gate binds only to an ephemeral loopback port. Fetch
the reader page and compare the served Pagefind script with its local bytes
before accepting the artifact. The production SBOM includes Modbus.

Version 0.9.18 makes the Workbench lock the default renderer input to both
archive staging and the local distribution builder. Staging preserves the
project and lock bytes. An explicit pair of DocShell and Phoenix Assets
sources replaces only their own requirements and pins in the staged copy.
Reject incomplete pairs before building archives. Clear inherited renderer
paths when using the lock and when installing the extracted artifact.
The production SBOM and release smoke checks still require an archive run
against the selected inputs.

Version 0.9.17 adds `wotex_streams` to the required distribution. The builder
and validator use the same ordered set of twenty-one Hex archives. Together
with the three source archives and the npm archive, the base layout contains
twenty-five artifacts. Omitting Streams fails validation. The change adds no
Lab runtime dependency and does not renew previous archive adoption evidence.

Version 0.9.16 completes the Nerves source assembly inputs. Firmware targets
require and start `nerves_bootstrap` 1.15.0; the ordinary host cohort neither
requires nor starts it. The release includes its Elixir CLI VM startup template
without loading an additional console script. One shared Nerves archive pattern
owns source packaging and the input digest, including `.gitignore` and
`rel/vm.args.eex`; extracted-byte and digest regressions cover those inputs.
The smoke's compiled source digest includes that template and declares its
inputs as compiler resources so changes invalidate the embedded digest.
The documented cross-build and `fwup --verify` check source assembly and archive
integrity. They do not establish trusted signing, released Hex adoption,
physical boot or hardware effects.

Version 0.9.15 adds `bin/check_oci_runtime.exs` for an exact, already present
local image ID and new absolute output directory. It never pulls an image.
Before running application checks it inspects the actual container's non-root
identity, read-only root, bounded tmpfs mounts, memory/CPU/PID limits, dropped
capabilities, no-new-privileges policy and loopback-only publication. It exercises
health, documentation/search, application pages/assets, numerical execution,
capture and exact approval/replay boundaries. Session revocation, graceful exit,
OOM refusal and container/anonymous-volume removal are checked. Image labels,
logs and actual ExUnit results are retained locally. Input/policy regressions
and the offline OCI source gate run in the ordinary package gate; Docker
execution stays explicit. Runtime APIs and publication authority are unchanged.

Version 0.9.14 makes the local artifact builder and validator share one
explicit twenty-package cohort. Profiles, Routines, UDP and Zigbee are
required alongside the previous sixteen packages. The base layout contains
twenty Hex archives, three source archives and one npm archive; a layout
missing any package fails validation. The source digest now also binds the
relative names and bytes of all twenty Hex archives, alongside the Lab,
Workbench and Nerves source inputs.

The refreshed CycloneDX BOM describes the selected sixty-four-component
production archive closure, including Modbus and DocShell 1.0. The renderer
is a separately inspected local source candidate whose declared requirement
admits that DocShell release. A fresh archive-only build checks the BOM before
production compilation and release smoke with Git unavailable. This remains
local candidate evidence; it establishes no published dependency, Linux image,
hosted service or hardware adoption.

Version 0.9.13 pins published DocShell 1.0.0 consistently in the family
documentation producers, isolated collector and Workbench. Build-only library
dependencies retain their existing environments and do not enter production
runtime closure. Navigation member references replace duplicated member prose;
module artifacts remain the API-page source. The dependency cohort requires
fresh qualification; old artifact and renderer receipts stay historical.

Version 0.9.12 makes the extracted Workbench's frontend commands independent
of a sibling live catalogue. Each host keeps its own frontend input scope;
the complete Lab gate separately enforces the unchanged shared rules on both.
The source archive retains the same tools and ignore configuration as the
checkout. This portability fix adds no dependency fallback or rule exemption.

Version 0.9.11 includes the Workbench's `tools/lint/` modules, regression
tests, Biome plugins and the host's configured ignore file in its source artifact
and source digest. The standalone ignore file covers generated dependencies,
builds and caches, so the unchanged Biome configuration runs outside Git. One shared
source archiver maps relative member names to explicit source paths, so plain
and gzip archives do not depend on the caller's working directory. It refuses
empty selections and symbolic files or parent directories. Compressed static
sites retain their hidden hosted metadata and exact member bytes. The source
archive tests unpack actual Workbench inputs and exercise a separate static
site root; these checks do not establish published artifact adoption.

The repository-wide [native artifact foundation](https://github.com/wotex-project/wotex/blob/main/docs/architecture/native-artifact-contract.md)
owns verification, safe local adoption, target dependency closure and exact
prebuilt retrieval. This specification owns Lab consumer, distribution and
reference-host requirements. Local construction remains distinct from
independent adoption, maintainer publication and physical Nerves evidence.

## Implementation and qualification status

`implementation_status` records whether the source, build tasks, workflows and
executable local contracts exist. `evidence_status` records how much of that
source has current results. `adoption_status` records use by an independent
artifact or hosted environment. Missing credentials, publication, hosted
services, Nerves hardware or a particular runner affect evidence or adoption;
they do not keep implemented source partial.

## Dependency modes

1. `workspace` is `WOTEX_PATH_DEPS=1`, allowed only in dev/test/docs. Path
   dependencies explicitly select `:dev` for nested WoTEx packages, avoiding
   their production path guard and keeping dependency test helpers out of Lab.
   It supports development, never independent artifact evidence.
2. `candidate` uses digest-verified local package archives in an isolated
   consumer. Source is extracted from those archives only. A private local Hex
   repository/cache may deliver them; Mix requirements remain Hex requirements.
   No path/git dependency, symlink to a sibling or hidden copied source is allowed.
3. `released` uses published immutable Hex versions with recorded lock/checksum
   and archive digests. Base dependencies are core, Wotex Nx and Nx. Runtime,
   bindings, Directory, Continuum, conformance and heavyweight integration
   dependencies belong to explicitly selected host profiles inside this package.
   The base package must not make brokers, SQLite, Maude, Axon, EXLA, Phoenix or
   an LLM necessary for the first tensor. Profiles share public Lab contracts.
   In source, `mix.exs` declares Runtime, both bindings, Directory, Continuum
   and Exqlite as optional requirements and the conformance runner as a
   development and test dependency; every Lab module behind one of those seams
   is compiled only when its package is loaded, so the base closure is core,
   Wotex Nx, Nx and telemetry. The package gate's `optional_deps` step proves
   it on every run: it compiles Lab without any optional dependency, with
   warnings as errors and in its own build path, and
   `bin/check_optional_deps.exs` then checks that no module behind a seam was
   compiled and that the remote-write and OTLP sinks answer
   `:client_unavailable` and the MCP tools answer that the runtime or formal
   profile is not part of the host.

The dependency arrow points only from Lab to public packages. Unavailable
artifacts fail the applicable gate. Do not silently switch to workspace mode,
claim source builds as published adoption, or change repository visibility.

`elixir bin/check_source_cohort.exs` is a read-only workspace drift guard over the
explicit source/spec/test/fixture cohort. It requires all source owners. It is
an explicit evidence-refresh check run beside the `WOTEX_LAB_INTEGRATION=1`
lanes, not part of the everyday `mix check` gate, which exercises the sibling
packages in `packages/` without binding them to content digests; package-only
checks do not require the sibling packages. Dirty content is covered by content digests;
the historical revision snapshot is not relabeled. A changed hash requires
review and renewed evidence, not automatic readiness promotion.
WLB.04–06 and WLB.09 evidence digests include the reviewed content cohort;
their `missing` dependency archives remain source-only evidence. A package's
new source implementation status does not change the historical index or imply
independent artifact adoption. Dated follow-up decisions live in the seam review.

## Distinct gates

The foundation through documentation-distribution gates are executable source
and candidate-artifact contracts. General distribution, hosted adoption,
physical-device results and maintainer release/API decisions use the
qualification runbook. A source implementation may provide every command and
workflow before those external claims are available.

| Gate | Required proof |
| --- | --- |
| `foundation_green` | WLB.01, implemented WLB.02/WLB.03/WLB.11 surfaces; warnings-as-errors, format/Credo, >=95% lines, docs/Doctor, Dialyzer, audits, metadata/boundary/package checks |
| `package_contents_green` | Exact built archive has public lib, `priv/` fixtures/models/cookbooks/containment source/provenance data, README, changelog and license files; no Markdown specification, plan, decision or provenance documents (they reach consumers through HexDocs), trackers, credentials, deps, build output or private paths; production dependency metadata has no path/git refs |
| `archive_consumer_green` | Fresh unrelated Mix application, exact archive-only dependency closure, read-only admitted archives, Git absent from executable PATH during resolution/build/run; TD and Nx positive/negative cases |
| `workbench_archive_green` | Fresh extracted Workbench source artifact, complete host dependency closure from admitted local/public archives, exact cached native-artifact digests, Git absent during resolution/build/release smoke, production compilation and executable release |
| `reference_consumer_green` | WLB.02–WLB.07/WLB.09–WLB.12 complete scenarios against the same cohort; real transport, dual-store, metric/AI, workbench and documentation tests; independent target; exact ownership/effect boundary |
| `documentation_distribution_green` | WLB.12 pinned cohort; isolated source collections; built-in Workbench docs; root/subpath static archive; semantic parity, link, search, browser, accessibility, offline, bundle and rollback evidence |
| `distribution_green` | Hex/Mix.install, all Livebooks, OCI, generated npm client, unified static documentation, disposable hosted demo and declared Nerves target tested; installed-artifact smoke repeated for published cohort |
| `public_release_candidate` | All above plus SBOM/provenance/license/security/API review, verified source/lock/archive/image/model digests and all documented links/commands |
| `stable_api_candidate` | Explicit compatibility decision over every public result/error/default/schema and minimum/current supported cohort; no inference from version or coverage |

`bin/check_package.exs` implements content inspection only.
Package inspection, archive consumers and reference runs allocate separate
private attempts through `bin/support/work_directory.exs`: 128-bit random
names and exclusive directory creation replace per-VM integer names. Reusing
a staging directory can retain removed files in an unpacked candidate, so
existing directories are never merged or overwritten. The helper's test
checks private permissions, fresh allocation and prior-content preservation.
Successful archive consumers delete only their own generated build/registry
scratch material and retain their evidence; they do not erase earlier attempts.
`bin/check_archive_consumer.exs` implements the `archive_consumer_green` gate
for the base profile: it builds the core, Wotex Nx and Lab archives from the
sibling package directories without the workspace switch, admits public dependencies only
at the versions in the Lab lock and only from the local Hex cache, builds a
local Hex registry from those archives, serves it from OTP `httpd` on a
loopback port, and drives a fresh Mix application through a PATH that links
every executable except Git (asserted from inside the consumer) with a fresh
`HEX_HOME` and the registry as the only mirror. The consumer lock is inspected
recursively: every package must be an admitted archive and no profile package
may appear. The smoke runs Thing Description and Nx positive and negative cases
through public APIs and proves the profile modules are absent. A second fresh
directory runs those checks through `Mix.install/2`, its own install root and
the registry-only environment, so notebook-style installation cannot silently
use the workspace or a network repository. The gate writes
a `Wotex.Lab.Evidence.Record` with archive digests and retains only that
record. `bin/check_reference_consumer.exs` is the complete source
implementation of the `reference_consumer_green` runner: it runs Lab suites
against the same cohort with broker, GreptimeDB and formal lanes enabled where
a Docker daemon with provisioned images and an explicitly supplied Maude engine
are present, records a lane that could not run as `not_run` rather than passed,
and retains an
evidence record with the cohort digests. Each service lane checks its own
already provisioned image; a missing Greptime image no longer disables the
broker lane or silently admits a database pull. No image is pulled by this
admission step. The formal lane requires an explicitly supplied engine path. Clear inherited
Lab settings before each child invocation and enable only the selected
service inputs. Keep the primary Workbench invocation free of an engine.
Require explicit unsupported results and empty formal evidence there.

When the operator supplies Maude, record its digest before the Lab suite.
Use that engine for the Lab formal checks. Run a separate installed Workbench
process with the engine and expected digest, the standard file limit and
no other service lane. Require exactly three successful `:reference_formal`
tests. Check the admitted engine and model identity, complete search in the
safe model, the broken model's counterexample, isolation between sessions,
unchanged Action decisions and the rendered and exported evidence. Verify
the engine digest again after execution. Keep the digest in fixtures and
the status and counts separate from the primary Workbench run. Without the
engine record `not_run` for this additional check.
The harness passes and records seed 1, requires one valid nonempty terminal
ExUnit summary in addition to process exit success, and preserves failures and
exclusions. Old-format totals are normalized to executed tests by subtracting
excluded cases. Check test, property and doctest counts against the
formatter's totals, including each per-type failure count when present.
Reject ambiguous, unsupported, oversized and nonterminal summaries.
Record the exit, exact output size and summary validity for each invocation.
A missing summary cannot establish zero failures. Its
`ReferenceSummary` helper has independent positive and adversarial tests.
Source identity is checked before and after execution. The
`bin/support/reference_inputs.exs` definition includes the harness, Elixir/test
and native containment source, executable Livebooks, fixtures/models,
configuration and the package README, changelog and license files; the
specification, plan, decision and provenance documents live outside the
package and are not inputs. The historical source index and evidence manifests are inputs too; a changed,
removed or newly added matching resource invalidates the digest. Generated
builds, dependency caches, PLTs and retained attempt output are excluded.
`reference_inputs_test.exs` exercises these content/name boundaries. This
strengthens source identity, not output containment or artifact adoption.
The reference harness requires explicit
workspace mode and checks all sibling content against the reviewed cohort at
both boundaries. Bind the Modbus source tree separately from that historical
owner list. The cohort file and guard are themselves part of its input
digest. Changed inputs invalidate the run. Each attempt
gets a new private directory, and earlier evidence is never deleted.

`bin/check_workbench_archive.exs` independently exercises the explicit full
host. It builds all nine selected WoTEx packages without workspace paths,
admits every public dependency at the exact Workbench lock version from the
local Hex cache, and admits only the platform-specific Explorer, ExMaude and
BeamLens/BAML precompiled archives needed by this host. Their bytes and the
generated Workbench source tar are digested. The source tar contains only the
declared host source/config/static/lock cohort, is extracted into a fresh
private directory and is rejected if it contains a symlink. The shared local
registry and restricted PATH implementation keeps Git unavailable for
resolution, recursive graph inspection, production compilation and release
creation. Extract the release outside the build tree and run its own launcher
in `eval` mode. Require the bundled runtime and applications, absence of the
source documentation tree and successful HTTP reads without creating an
experiment. Remove the extraction on exit. When an output directory is
specified, copy the same verified tar there without repacking.
This is clone-free local candidate evidence and
promotes WLB.08 adoption to `reference_available`; it is not published-Hex,
OCI-runtime, hosted-browser, independently contained runner or hardware
evidence, so it does not pass `reference_consumer_green` or
`distribution_green`.

## Release review artifacts

`priv/provenance/workbench-bom.cdx.json` is a deterministic CycloneDX 1.7 SBOM
for the exact active production tree resolved by `workbench_archive_green`.
CycloneDX 1.7 was the current official version at the 2026-09-08 review; the
official JSON schema is the reference representation. Every component records
its Hex package URL and declared archive license. Published-cache components
carry their Hex outer SHA-256; locally built, unpublished WoTEx components are
explicitly marked `built` and omit a component hash because the SBOM is itself
inside the Lab archive and cannot truthfully hash its containing archive. The
separate gate evidence records those exact candidate archive digests. All
dependency references must resolve inside the BOM and every direct host
requirement must be present.

`priv/provenance/wotex-lab-api.json` is the pre-1.0 public review baseline for
the base Lab application. It records every application module's exported
function/arity, declared behaviour, struct keys, retrievable typespec clauses,
documentation state and documentation digest. Documented function signatures
and default-argument counts are retained without copying prose into the record.
`bin/generate_api_surface.exs --check` fails on drift and requires an explicit
`--write` review. `priv/provenance/wotex-lab-compatibility.json` digest-links
that complete inventory, counts its documentation, default, typespec, struct
and behaviour coverage, records the exact minimum/current toolchains and
classifies each accepted gate. Its generator refuses unknown fields, schemas,
decisions or incomplete toolchains. Publication, release-candidate and
stable-API remain explicit maintainer decisions; tooling cannot promote them.

The reference harness compiles the package-owned Rust process-group runner
and executes both artifact suites through it. The runner captures stdout and
stderr in a single stream. Only the supervising process holds the private
output file. Retain at most eight MiB per invocation and fail on the first
excess byte even after a successful exit. Refuse an incomplete drain.
Bound file descriptors, memory, descendants and wall time. Observe descendants
by process identity, kill the whole group and every observed escaped descendant,
and require cleanup, outcome, exit status and exact captured bytes in the
receipt.

Apply an eight MiB regular-file limit before exec for the Lab and ordinary
Workbench suites. The two Workbench tests tagged `:reference_large_file` run
in their own mandatory invocation. The hosted worker writes its native library
in a private request directory with a 64 MiB total resource budget. The
publication test creates a sparse file one byte over the 32 MiB site limit.
Only this invocation selects `--workbench-files`, a fixed 64 MiB per-file
limit. It retains the same eight MiB combined output ceiling. Bind that file
profile in the receipt and require both tests to execute. The flag accepts
no caller-supplied size. The
Elixir harness accepts no result without that receipt and retains the runner
digest with the evidence. A passing suite exit is still artifact source
evidence rather than publication, hosted or device evidence. Before running
archive-consumer tests, the harness MUST assert
Git is unavailable (`command -v git` must fail) and inspect the resolved
dependency graph recursively, including optional/profile/transitive deps.
Resolution of the normal graph must occur in that restricted environment;
merely hiding Git after dependencies were fetched does not prove the condition.
Registry setup and artifact admission happen explicitly and are captured
separately.

CI modes are foundation/package, archive, lab, interop, chaos, conformance,
matrix, benchmark, distribution and release-candidate. A disabled or unsupported
mode is not green. Locked and newest permitted dependencies are separate jobs.
Minimum cohort is Elixir 1.18/OTP 27 and current baseline 1.20/OTP 29; exact
patches and OS are recorded. Nx/EXLA and Maude have explicit supported-platform
matrices. Scheduled benchmarks use pinned machines; shared runners have no
unqualified absolute performance gate.

## Service cleanup in the extracted tests

When the reference consumer selects a broker or database suite, its
parent creates a private directory and a fresh, unpredictable identifier
for that invocation. Tag each disposable broker and database container
with that identifier. Keep broker configuration inside the directory.
The normal test exit hooks still remove their resources. A service
owned by the container engine can outlive every process in the native
runner's receipt, for example if a test VM exits during setup.

Use the same digest-qualified image references for local availability,
container startup and inspection. A local tag on its own cannot select
a lane. The record's `fixtures` map includes `broker-image` and
`greptime-image` only for the corresponding selected lanes. Each value
is the digest from the image reference. Use the local image cache
throughout the extracted check.

On success, nonzero exit, exception, missing receipt or timeout, the
surviving parent must check for containers with that exact label and
discard its directory. Bound the command duration, output and number
of results. Verify the complete container identifiers, ownership
labels and expected fixture images before removing any survivor and
its anonymous volumes. Recheck that the selection is empty. Never
select a service for deletion by its image or name alone. An ambiguous
result, leftover service, failed cleanup or lost engine connection
fails the run. Recovering a leftover does not turn a failure into a pass.

Record `WLB-C10:reference-consumer:service-cleanup` separately from
process cleanup. With neither service selected, issue no fixture
cleanup commands and record `not_run`. The check covers the selected
broker and database fixtures while the parent remains alive. It makes
no guarantee after loss of the parent or engine. It does not cover a
separate optional dashboard network, devices or production services.

For acceptance compare a clean suite with an interrupted child.
Leave a second disposable fixture running under a different owner.
Verify removal of the interrupted child's service, private files and
anonymous volumes, and continued availability of the other fixture.
Exercise malformed lists, changed labels and failed commands without
using any real unrelated service.

## Clone-free deliverables

Hex and Mix.install run the numerical entry point. Livebooks install the same
artifacts. `bin/build_artifacts.exs` emits the complete local Hex/npm/source
cohort and, when its explicit Workbench inputs are supplied, the executable
Workbench release and combined static documentation/Storybook archive. The
documentation build accepts a local override for every admitted repository and
an offline mode that fails before collection when any repository is absent;
that mode performs no fallback network checkout. `bin/check_distribution.exs`
recomputes every manifested digest, checks the closed candidate layout and
inspects every archive path. OCI provides the full disposable host with least-privilege user,
read-only base filesystem, quotas, ephemeral instance storage, health/cleanup
checks and optional digest-pinned broker. npm is schema-generated control
client code. The checked-in `clients/typescript/` projection has no runtime
dependencies and its gate runs Node behavior tests plus `npm pack --dry-run`.
The local artifact builder also checks the actual tarball in a fresh
offline installation. Hosted sessions expire, isolate users and cannot
reach arbitrary devices; DNS/domain/deployment actions remain operator-owned.

The checked-in Workbench Dockerfile uses the pinned multi-architecture digest
of `hexpm/elixir:1.20.2-erlang-29.0.4-debian-bookworm-20260713-slim`, runs the
release as uid/gid 65532, declares only `/tmp` and `/var/lib/wotex-lab` as
ephemeral write locations, and uses the fixed `/healthz` loopback probe. The
documented run profile adds read-only root, tmpfs mounts, memory/CPU/PID limits
and loopback-only publication. `bin/check_oci_source.exs` validates these
properties without building; its opt-in Docker `--check` lane validates the
build graph. Those source checks do not establish runtime execution.
`bin/check_oci_runtime.exs` separately exercises an explicitly supplied local
Linux image under the documented limits and records its identity, actual
checks, shutdown and cleanup. A candidate may use an explicitly admitted local
archive registry only in its build stage; the image's runtime stage keeps the
same source policy. This candidate qualification does not establish published
Hex, container registry, deployed service or another platform's adoption.

The reference host owns Phoenix/LiveView, PromEx and BeamLens dependencies.
WLB.10's GreptimeDB process is opt-in; its endpoint/data volume/TTL and resource
limits are explicit. Do not bundle an unauthenticated public database listener.
The no-LLM/no-durable-store profile must run the same core experiments. UI,
metric codecs, BeamLens provider/native dependencies and chart assets have
separately pinned compatibility/license/security cohorts. Whole-VM dependency
state cannot be used as an untrusted multi-tenant isolation boundary.

The Explorer analytics profile follows the
[interactive analytics decision](../decisions/0005-interactive-elixir-analytics.md).
Chart presentation follows the
[native SVG decision](../decisions/0007-native-svg-chart-rendering.md).
Record Explorer/Polars native artifact, Nx, Decimal and chart compatibility
independently; the base archive consumer must still exclude Explorer and Kino.
Archive status and vulnerability warnings need explicit adoption decisions.
An advisory metadata conflict requires version-specific evidence, not a broad
audit disable. `kino_explorer` is not an admitted new required dependency.
Chart wrappers cannot introduce a client-side renderer/dialect or widen the
native descriptor to external URLs, arbitrary expressions or raw JavaScript.

Nerves source must name the supported target (`rpi5` reference), pin the Nerves
system/firmware/toolchain, build a bootable image with integrity/license
information, and supply the offline/start/reconnect and smoke procedures.
Physical execution and prebuilt-image adoption follow the qualification
runbook. Host compilation does not claim hardware execution.
The target uses the numerical baseline and explicit supported network adapters;
native EXLA/Maude are capability-specific, not assumed available on firmware.
Build instructions accompany the image; no embedded compiler is required to
try it. Real hardware availability is an evidence prerequisite, not a fabricated
result or removal from scope.

The operator supplies one Mix target. An unset target selects `host`.
Reject other targets before bootstrap or dependency installation. Use
Nerves and nerves_bootstrap 1.15.0, nerves_system_br 1.34.4, and the
GNU toolchains at 15.3.1 with glibc. Use a separate build directory per
target and never fall back to another system.

| Target | System | Toolchain | Evidence boundary |
| --- | --- | --- | --- |
| `rpi5` | `nerves_system_rpi5` 2.1.2 | AArch64 | Reference board |
| `rpi3` | `nerves_system_rpi3` 2.1.2 | ARMv7 hard float | Optional Model B or B+ |
| `rpi4` | `nerves_system_rpi4` 2.1.2 | AArch64 | Existing compatibility target |
| `qemu_aarch64` | `nerves_system_qemu_aarch64` 0.4.2 | AArch64 | Disposable virtual machine only |
| `host` | None | Host | Ordinary source tests only |

Use one root artifact profile per non-host target, named `nerves-`
followed by the target with underscores changed to hyphens. Bind the
configuration, sources, VM arguments template, lock, product, system,
GNU toolchain, ABI and production image path. Reject hosted output as
firmware. A developer image remains development evidence even if it
passes the checks below.

#### Offline firmware inspection

Inspect a locally built archive only on explicit request. Require a
known non-host target, a nonempty regular file of at most 256 MiB
and a new private workspace at absolute paths. Work on a copy.
Check integrity with `fwup --verify` before inspection. Require
one matching platform, product (`wotex_lab_nerves`), version and
architecture in `fwup --metadata`. The pinned `rpi5` image declares
`aarch64`. The other three declare `arm` even where the installed
runtime is 64-bit. Verify the following independently.

1. Stream only `data/rootfs.img` into a new regular file, up to 128 MiB.
   Read the system name, system version and `nerves_system_br` version
   from the embedded `etc/os-release`. Reject missing or duplicate values
   and mismatches with the selected target.
2. Require exactly one packaged `beam.smp` in the runtime directory.
   Check its little-endian ELF class, machine and single interpreter
   segment. Require ARM and `/lib/ld-linux-armhf.so.3` for `rpi3` and
   AArch64 and `/lib/ld-linux-aarch64.so.1` otherwise. Reject truncated
   tables and ambiguous paths. Bound the runtime to 32 MiB, listings
   and metadata to 512 KiB per command and each tool to 60 seconds.
3. Return only the selected target, checked system and ABI, digests
   of the archive and runtime, integrity outcome and the unrun signing
   and hardware outcomes. Join children and remove private output on
   success, refusal and timeout. Never apply firmware, run image code
   or access a block device during inspection. These checks do not
   establish signer trust, deployment or device behavior.

#### Source distribution and startup

Use `source/wotex-lab-nerves.tar` for the common source. Accept the old
`source/wotex-lab-nerves-rpi4.tar` in a distribution v1 inventory for
compatibility. Require exactly one of the two names. Neither file
establishes a firmware build. Historical 2.1.1 observations apply only
to those inputs. Firmware
boot starts one eight-child Lab instance but no experiment, listener,
discovery, model or effect. `WotexLabNerves.Smoke.run/0` is operator-invoked:
it runs the BinaryBackend thermal baseline and reads a simulated Property
through two separately owned loopback Thing processes, returning a public
evidence record without invoking an Action. The smoke records its compiled target,
`hardware: "not-run"` and `:not_run` for `WLB-C10:<target>-boot`.
Use `nerves-<target>-smoke` as its scenario id. Replace underscores with
hyphens only in those two identifiers. A host test changes the runtime
setting for each firmware target and checks that the build
identity and both outcomes stay unchanged. Only a separate physical
qualification record can report a successful boot. Bind that observation
to the tested board and firmware digest in the qualification runbook. Released
package resolution, firmware adoption, offline boot, physical reconnect and a
recorded on-target smoke remain separate qualification claims.

For the guest use a new regular disk image, the system's matching
loader, a local serial console and no network, USB or host directories.
Bound startup and command time. Require two complete smoke observations
in one boot with no leftover Things, thermal proposal 22.0 and separate
reads of 20.0 then 21.0. Refuse mismatched targets, missing or malformed
observations, timeouts and unconfirmed process exits. Stop the guest and
remove the temporary disk on all outcomes. Never write to block devices.

#### Running a board runtime in a virtual machine

WLB-C10-F is a separate development command. It starts code from one
trusted local firmware archive on QEMU's [virtual ARM platform](https://www.qemu.org/docs/master/system/arm/virt.html).
It must never run during inspection, an ordinary build, CI, application
startup or deployment. A successful result covers the selected application,
runtime and root filesystem under a different kernel. Leave the board
kernel, bootloader, persistent storage, hardware and signing unassessed.

1. Require one target, the firmware, its expected SHA-256 as 64 lowercase
   hexadecimal digits, the virtual kernel and a new private workspace.
   Use absolute paths and regular input files. Compare the digest of
   the private copy before processing it. A match checks identity only.
   Apply all [offline checks](#offline-firmware-inspection) to that copy.
   Select `rpi5` with Cortex-A76, `rpi3` with Cortex-A53 or the existing
   `rpi4` target with Cortex-A72. Reject `host`, `qemu_aarch64` and unknown
   targets. Never retry with another CPU or firmware.
2. Use the unmodified `images/Image` from
   [nerves_system_qemu_aarch64 0.4.2](https://github.com/nerves-project/nerves_system_qemu_aarch64/releases/tag/v0.4.2).
   Limit the kernel to 32 MiB. Require the copied file's SHA-256
   `33f2d8aa71b67cec15c8445d8144fd92564caf62bfea679a66fa61ca04a45d1c`.
   Use one emulated CPU, 384 MiB of RAM and a single read-only raw drive
   containing exactly the inspected SquashFS bytes. Redirect the serial
   console to the local process. Use a 32 MiB temporary filesystem at
   `/root`. Do not attach networking, a shared directory, host devices,
   writable drives or a persistent data partition.
3. Give the console 120 seconds to start, 30 seconds per exchange and
   512 KiB per response. Match the executing `/proc/self/exe` digest
   against the inspected `beam.smp`. Check the word size, Linux ABI,
   read-only root, temporary data mount and the loaded smoke module's
   path. Require two identical, canonical smoke records from one VM.
   Verify target, toolchain platform, source, lock, fixture, budgets,
   thermal result, both readings, cleanup and unrun boot assertion.
   Refuse an echo, a missing, repeated or reordered result, a different
   runtime and an oversized or incomplete record.
4. Require the emulator to exit successfully within five seconds of the
   shutdown request. On failure stop the owned process and confirm its
   exit. Recheck the root filesystem digest after execution and remove
   the private directory before returning the result. Retain the checked
   firmware and runtime identities, root and kernel digests, CPU,
   execution environment and both records. Never retain a raw console
   or promote either observation to a physical result.

Maude licensing, binary provenance and platform support follow WLB.09. The
native containment distributions follow WLB.06 profile 2.0.2: ship reviewed
platform/architecture binaries with SHA-256, source/Cargo-lock identity,
licenses, signing/provenance and no Python interpreter requirement. The package
currently includes Rust sources, not precompiled binaries. Provisioning is
explicit; the first tensor neither builds nor starts the helper. Source tests
compile the feature-gated Rust probes separately. macOS source evidence is not
proof of Linux Bubblewrap integration; the WLB.06 Linux lane executes that
integration in source. The WLB.06
kernel-isolated OCI profile carries hostile-target isolation in source; a hosted
worker still owns runtime hardening, image provenance and lifecycle. Those
profile and artifact obligations remain required.

All optional distributions declare their dependency/license closure. Creating or
publishing remote state, domains, packages, firmware releases or images is a
maintainer action. Visibility changes are always manual user-only actions.
