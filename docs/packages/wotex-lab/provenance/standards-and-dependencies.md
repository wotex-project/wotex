# Source and dependency baseline

Observation date: 2026-09-07. The companion `priv/provenance/source-index.json`
is a checked-in inspection snapshot, not a generated release ecosystem
manifest or a progress tracker. It records immutable repository revisions,
catalogue/plan paths, observed source statuses and exact public behaviour
source locations. All eight inspected WoTEx worktrees were clean. No private implementation or local
filesystem path is a published input.

That original revision snapshot remains historical. The follow-up
[seam review](consumer-seam-review.md) describes scoped source repairs and the
separate content-based cohort, which includes uncommitted input. It does not
rewrite the original snapshot as though repairs existed at those commits.
The [workbench/observability decision](../decisions/0003-native-workbench-and-observability.md)
records the additional primary references and dependency boundaries.

The snapshot names every revision in this repository. The core package was
inspected at a commit of this repository from before the packages moved under
`packages/`, so its `directory` is the repository root (`.`). The other seven
were inspected in their former per-package repositories; after the import
each entry names the commit of this repository whose `packages/<name>/`
directory is byte-identical to the inspected tree, with `directory` set to
that path. Statuses, paths and catalogue/plan digests are unchanged.

| Package | Inspected revision | Revision in this repository |
| --- | --- | --- |
| `wotex` | `bb042182d3cb16e7ad47cd204881ecca8388281d` | same |
| `wotex_runtime` | `63dac84c63ae621b8c383d78811b4322c45b35e3` | `bdfd244ed74ec3427a29adbbb713413a0fc68ed6` |
| `wotex_binding_http` | `ceb76c68c493013ed29b89b3c0a5f5476f0c7fd7` | `5543238698294a4c9bb6b2aa2b13c4f5539e1ad4` |
| `wotex_binding_mqtt` | `3b6239301e87c6fd1218910dddae509ea765792b` | `29fe3116f03bd6bc683a9418d33f63b61498a6c7` |
| `wotex_directory` | `1607f98c8d1bf43579464cf25c5d1a52baae4bf2` | `dcb90c0660e6c7d4e3968959e129fd0cd3692f31` |
| `wotex_continuum` | `d722d4d20ed13316e49d87fe0d0b8c286e920f68` | `3a0f933a8654c6bd976a210a8fd478f304ba5f72` |
| `wotex_conformance` | `d7d2218bb5562cf21a73067473d42451691f4170` | `fd8bd121055343187fc6bd1fbafa2b410a816236` |
| `wotex_nx` | `6050169f2699ac5b3a9c69f61c3e6fb1353c1e94` | `8955bb278c7a09122624c353938f2f226d232aed` |

The WoTEx Hex API routes for `wotex`, `wotex_runtime`, `wotex_binding_http`,
`wotex_binding_mqtt`, `wotex_directory`, `wotex_continuum`, `wotex_conformance`
and `wotex_nx` returned HTTP 404 at inspection. This is a dated observation,
not a permanent assertion. Candidate metadata uses 0.1.0 source baselines;
archive digests are not invented. `ex_maude` was available as 0.4.1.

## Primary references

| Source | Selected use and limitation |
| --- | --- |
| [W3C TD 1.1 Recommendation](https://www.w3.org/TR/2023/REC-wot-thing-description11-20231205/) | Core owns supported TD/TM/DataSchema meaning; no new Lab conformance claim |
| [Nx 0.13.1](https://hexdocs.pm/nx/0.13.1/Nx.html) and [Serving](https://hexdocs.pm/nx/0.13.1/Nx.Serving.html) | Explicit tensor/backend/defn/batch execution; Serving names/options follow this cohort |
| [Axon 0.8.1](https://hexdocs.pm/axon/0.8.1/Axon.html) | Optional consumer training integration selected explicitly by the host; the bounded room-model lane exercises `Axon.Loop` without adding model authority |
| [EXLA 0.13.1](https://hexdocs.pm/exla/0.13.1/EXLA.html) | Optional compiled CPU backend cohort for the room-model and tensor seams; the Lab asserts declared numerical tolerance, host transfer and deallocation, and makes no GPU claim |
| [Req](https://hexdocs.pm/req/Req.html) | Chosen finite HTTP and streaming reference; SSE lifecycle remains explicit Lab work |
| [Telemetry 1.3](https://hexdocs.pm/telemetry/readme.html) | Event emission library for Lab-owned spans and measurements under `[:wotex, :lab, ...]`; exporters, metrics and dashboards are separate WLB.10 host concerns |
| [EMQTT 1.16.0](https://hex.pm/packages/emqtt/1.16.0) | Chosen MQTT 5 client behind the optional `{:emqtt, "~> 1.15"}` requirement, resolved to 1.16.0 by `mix.lock`; credential custody and no-automatic-reconnect are asserted against this revision, and wire/session behaviour beyond the exercised cases is not claimed |
| [eclipse-mosquitto 2](https://hub.docker.com/_/eclipse-mosquitto) | Disposable local MQTT broker for the WLB.04 broker lane, selected by tag; not a digest-pinned release artifact and not a broker conformance claim |
| [Exqlite 0.40.0](https://hexdocs.pm/exqlite/0.40.0/Exqlite.html) | Chosen SQLite access, pinned by `mix.lock`; the transactions, conditional SQL and conflict mapping belong to the independent Lab adapter |
| [ExMaude 0.5.0](https://hex.pm/packages/ex_maude/0.5.0) | Optional `{:ex_maude, "== 0.5.0"}` requirement, MIT; the Lab uses `ExMaude.Pool.child_spec/1`, `ExMaude.Pool.transaction/2`, `ExMaude.Pool.broadcast/2` and `ExMaude.Server.execute/3` with the port backend only. Its compile step fetches a precompiled NIF for the unused native backend through rustler_precompiled; the Lab never selects that backend |
| [Maude 3.5.1](https://github.com/maude-lang/Maude/releases/tag/Maude3.5.1) | Rewriting logic engine, GPL-2.0, provisioned by the operator and pinned by digest as a profile input; the macOS arm64 release archive inspected on 2026-09-08 has SHA-256 `95851274f57b3853aab833674e2b770ed800f38fb1f3d03c97dcac56346c13dc`. Finite-model claims and the executable license are separate from WoT standards |
| [Livebook](https://livebook.dev/) and [Nerves Livebook](https://github.com/livebook-dev/nerves_livebook) | Executable notebooks and bootable embedded adoption convention; Lab supplies its own tested artifacts |
| [ExDoc 0.40.4](https://hexdocs.pm/ex_doc/0.40.4/readme.html) | Markdown/llms documentation inputs, not a replacement for normative catalogues |
| [OpenAPI 3.2.0](https://spec.openapis.org/oas/v3.2.0.html) | Selected Lab HTTP description dialect; no claim about all generators supporting it |
| [AsyncAPI 3.1.0](https://www.asyncapi.com/docs/reference/specification/v3.1.0) | Selected event/MQTT interface description dialect |
| [JSON-LD 1.1](https://www.w3.org/TR/json-ld11/) and [RDF 1.1 Turtle](https://www.w3.org/TR/turtle/) | Ecosystem graph representations only |
| [MCP transports](https://modelcontextprotocol.io/specification/2025-11-25/basic/transports) | Pinned stdio/Streamable HTTP baseline; transport conformance and control policy require separate tests |
| [Prometheus text exposition 0.0.4](https://prometheus.io/docs/instrumenting/exposition_formats/) | Pinned input contract of the WLB.10 self-scraper; counters, gauges and classic histograms only, parsed and rendered by `Wotex.Lab.Metrics.Exposition` |
| [Prometheus Remote Write 1.0](https://prometheus.io/docs/specs/prw/remote_write_spec/) and [prompb](https://github.com/prometheus/prometheus/tree/main/prompb) (Apache-2.0) | `WriteRequest`/`TimeSeries`/`Label`/`Sample` field numbers hand-encoded by `Wotex.Lab.Metrics.RemoteWrite`; no generated protobuf and no claim beyond the tested receiver |
| [Snappy block format](https://github.com/google/snappy/blob/main/format_description.txt) (BSD-3-Clause) | Pure Elixir literal and 16-bit-offset copy encoder plus full block decoder in `Wotex.Lab.Metrics.Snappy`; stream framing is not implemented |
| [opentelemetry-proto v1.5.0](https://github.com/open-telemetry/opentelemetry-proto/tree/v1.5.0) (Apache-2.0) | Trace and log export request and response field numbers hand-encoded by `Wotex.Lab.Otlp.Encoder`; no generated protobuf, metrics signal, gRPC or collector compatibility claim |
| [greptime/greptimedb:v1.1.4](https://hub.docker.com/r/greptime/greptimedb) | Disposable standalone container for the `:greptime` lane, selected by tag; ingestion through `/v1/prometheus/write` (optionally with `x-greptime-db-name`), read-back and retention DDL through `/v1/sql`, `ADMIN flush_table`, OTLP trace and log ingestion through `/v1/otlp/v1/traces` and `/v1/otlp/v1/logs`, and PromQL range reads through `/v1/prometheus/api/v1/query_range` are the only exercised endpoints, not a digest-pinned release or a server conformance claim |
| [grafana/grafana:13.2.2](https://hub.docker.com/r/grafana/grafana) | Disposable server for the Workbench `:grafana` lane, pinned by manifest digest `sha256:ac461fb352abc50da10a51c7d02462e9c05488f11f53f14b3ad79a8145f638a0`; the lane pins the GreptimeDB image by the digest recorded below. Only the health, data source, folder, dashboard import/read and data source query APIs are exercised; no plugin installation, browser rendering or other Grafana revision is claimed |

## Workbench Elixir browser-test cohort

The 23 October refresh selects test-only `phoenix_test_playwright` 0.19.0,
`phoenix_test` 0.12.1 and `playwright_ex` 0.15.0 in the Workbench lockfile.
The explicit `playwright_ex` pin requires Playwright 1.64 or newer.
The frontend lock selects [Playwright 1.66.1](https://github.com/microsoft/playwright/releases/tag/v1.66.1)
and its matching driver. This replaces 1.64.1 for new checks. Earlier
receipts retain their recorded driver version. The 1.65.1 trial
reproduced the [Firefox 1572 page crash during axe-core use](https://github.com/microsoft/playwright/issues/44135).
The Elixir packages use the MIT license. Playwright and Playwright Core
use Apache-2.0. All are browser-test tooling outside the production
release closure. Their supervisor and loopback server start only for the
explicit Elixir end-to-end lane; the tests add no provider or device service.
See [PhoenixTest.Playwright](https://hexdocs.pm/phoenix_test_playwright/PhoenixTest.Playwright.html)
and [PlaywrightEx 0.15.0](https://hex.pm/packages/playwright_ex/0.15.0).

## Native containment source cohort

Observation date: 2026-09-08. The external Rust helper and its lifecycle probes
require no Python interpreter. Production `cargo tree --no-default-features`
contains only `wotex-contained-exec` 2.0.0 and libc 0.2.189. The locked
`test-probes` feature adds serde_json 1.0.151 and its test-only closure. Cargo
Audit 0.22.2 reported no vulnerabilities for the 13 lock entries against
RustSec database revision `8a1eb4f933fb5821add5b4e98601ebd90b8b3538`.
The helper and libc use Apache-2.0 and MIT/Apache-2.0 respectively; no native
third-party source is vendored and the helper exposes no NIF.

The Darwin aarch64 cohort uses Rust/Cargo 1.97.1 with Elixir 1.20.2/OTP 29.
After reproducing a transient `libproc` exec-accounting gap, the bounded retry
passed 300 short-lived BEAM launches (ten runs of the 30-launch regression).
Persistent absent accounting still fails closed. The six native unit tests
and four lifecycle tests also passed strict Clippy and rustfmt on Linux with
Rust 1.85.1, in the disposable `rust:1.85.1-bookworm` image manifest
`sha256:e51d0265072d2d9d5d320f6a44dde6b9ef13653b035098febd68cce8fa7c0bc4`
with two CPUs, 512 MiB and 128 PIDs. The container mounted a read-only source
snapshot; it did not alter host namespace or security settings. This proves
the native Linux helper cohort, not Bubblewrap/cgroup integration or published
binary adoption. The renewed WLB.06 record identifies the actual Darwin helper
binary and retains an explicit not-run hostile-worker assertion.

## Explicit Workbench PromEx cohort

Observation date: 2026-09-08. The host alone selects PromEx 1.12.0 (MIT) and
Telemetry.Metrics 1.2.0. Its lock also records Peep 4.4.0 (Apache-2.0),
telemetry_metrics_prometheus_core 1.2.1, telemetry_poller 1.3.0, octo_fetch
0.5.0, castore 1.0.21 and ssl_verify_fun 1.1.7. Existing locked releases did
not change; archive checksums remain in `hosts/workbench/mix.lock`.

The public [PromEx.Storage behaviour](https://hexdocs.pm/prom_ex/1.12.0/PromEx.Storage.html)
supports the host's own bounded aggregation adapter. Inspection of the pinned
[Core adapter](https://github.com/akoutmos/prom_ex/blob/1.12.0/lib/prom_ex/storage/core.ex)
and [Peep adapter](https://github.com/akoutmos/prom_ex/blob/1.12.0/lib/prom_ex/storage/peep.ex)
found that Core buffers histogram samples while the Peep dependency's custom
bucket helper uses strict comparisons and its atomic backend rounds sample
sums to integers. The Lab catalogue instead requires inclusive buckets and
fractional seconds. The Workbench therefore uses neither backend: its own
adapter stores bounded aggregates with inclusive thresholds and nanosecond
integer sums. Source tests compare the real public PromEx scrape against the
Lab collector, including 1/5/25 ms boundaries and subsecond sums. No private
PromEx/Peep storage API or dependency patch is involved.

Activation is explicit and custom-catalogue-only. PromEx's default status group
is dropped; its optional Cowboy listener, Grafana agent and dashboard upload
are disabled. The absent optional Plug.Cowboy module produces an upstream
compile diagnostic; adding an unused HTTP server or hiding that diagnostic is
not part of this cohort. BEAM/Phoenix/LiveView built-in introspection requires
a separate admission review and is not enabled. The base library still has no
PromEx dependency. The portable JSON uses classic Grafana schema 39 and fixed
[Prometheus rate/histogram queries](https://prometheus.io/docs/prometheus/latest/querying/functions/#histogram_quantile).
Export shape/query equality is tested by those source tests. The Grafana import
cohort below is separately selected evidence.

## Grafana import cohort

Observation date: 2026-09-17. With `WOTEX_LAB_GRAFANA=1`,
`hosts/workbench/test/wotex_lab_workbench/grafana_import_test.exs --seed 1`
passed 1 test in 12.0 seconds on Elixir 1.20.2 / OTP 29 / aarch64 Darwin.
The lane created a private Docker network, one Grafana 13.2.2 container at the
digest above and one `greptime/greptimedb:v1.1.4` container at
`sha256:9726587eac95d0360755254cd59a528dbf48abfdf268478aea6a644f62afe44c`.
Each container had 2 CPUs, 1 GiB memory with no additional swap, 512 PIDs and
an ephemeral loopback-only published port. Grafana ran with a generated
administrator password, no anonymous access or sign-up, no reporting, update
checks or news feed, and no plugin preinstallation. The lane removed both
containers and the network afterwards.

The Workbench bridge wrote two real PromEx captures to GreptimeDB, with one
thermal fixture run before each capture. Grafana imported three downloaded
exports of 16, 16 and 11 panels into separate folders. It bound
`DS_PROMETHEUS` to a proxy data source for the GreptimeDB Prometheus API and
stored every expression unchanged. All 43 stored targets returned HTTP 200
without a query error. Nine panels returned values: three counter rates, two
bucket-derived p95 histograms and four gauges, including the exporter backlog.
The other 34 returned no values. Counters with only one captured sample
returned no rate. Gauge values equalled captured values, and a range ending ten
minutes before capture returned no values for any value-bearing panel.
GreptimeDB 1.1.4 retained `__name__` on `rate` and `histogram_quantile`
results, whereas Prometheus drops it. The lane asserts neither behaviour.

## History admission and metrics source cohort

Observation date: 2026-09-08. The eight metrics/Greptime test files passed
52 tests with seed 1 on Elixir 1.20.2 / OTP 29 / aarch64 Darwin, including the
real Remote Write ingestion and SQL read-back test. The disposable
`greptime/greptimedb:v1.1.4` image resolved to
`sha256:9726587eac95d0360755254cd59a528dbf48abfdf268478aea6a644f62afe44c`.
Its source-test profile uses a loopback-only ephemeral HTTP port, no persistent
volume, 2 CPUs, 1 GiB memory with no additional swap and 256 PIDs; cleanup was
verified after the test. This does not prove authenticated remote deployment,
official-sender compatibility or the HTTP/MCP/durable-query and BeamLens
integrations.

Observation date: 2026-09-17. With `WOTEX_LAB_GREPTIME=1`,
`test/wotex/lab/greptime_bridge_test.exs --seed 1` passed 3 tests against the
same image digest, including retention provisioning. On that server a database
TTL applies to metric-engine tables, is reported in normalized humantime units
and removes a flushed file whose newest row is older than the TTL; unflushed
rows and rows sharing a file with newer data remain readable. This observation
is limited to GreptimeDB 1.1.4 standalone and is not a hosted-service claim.

Observation date: 2026-09-17. `test/wotex/lab/greptime_otlp_test.exs --seed 1`
passed 1 test against the same digest. The server accepted protobuf OTLP trace
requests only with `x-greptime-pipeline-name: greptime_trace_v1`, answered a
missing pipeline with HTTP 400 and a JSON error, accepted log requests without
a pipeline header, returned empty protobuf bodies on success and created the
default `opentelemetry_traces` and `opentelemetry_logs` tables with the
selected database's TTL.

Observation date: 2026-09-17. `test/wotex/lab/greptime_durable_query_test.exs
--seed 1` passed 1 test against the same digest. The server's
`/v1/prometheus/api/v1/query_range` API answered the fixed templates from seven
remote-written captures at five-second fixture timestamps. `last_over_time` and
`sum(last_over_time(...))` with a five-second window returned exactly the
local-history points, including the missing capture. A bare selector would
instead repeat the previous value for up to its five-minute lookback. On this
server, `increase` over a window holding fewer than two samples returned no
point. Durable increases therefore use at least three capture intervals.

Observation date: 2026-09-17. With `WOTEX_LAB_GREPTIME=1`,
`hosts/workbench/test/wotex_lab_workbench/greptime_durable_read_test.exs
--seed 1` passed 1 test against the same digest, with 2 CPUs, 1 GiB memory
and no additional swap, 512 PIDs and an ephemeral loopback-only port; the
container was removed afterwards. Real PromEx captures written with
`x-greptime-db-name` to a provisioned database were read back through
`/v1/prometheus/api/v1/query_range?db=<database>`, and `sum` answers for
three catalogue metrics equalled local history. Separate probes against the
same image showed that the `db` query parameter overrides the
`x-greptime-db-name` header, a `db` form field is ignored, and a query naming
a missing database returns an empty success. Captures carry millisecond
wall-clock timestamps. In a randomized probe of `last_over_time` with a
window equal to the step, 64 queries whose start was a whole multiple of the
step returned all 1,392 expected points, whereas 19 of 64 queries with other
starts each omitted one point whose window held a stored sample; windows of
three steps showed no omission. `Wotex.Lab.Metrics.DurableQuery` therefore
refuses unaligned starts, and the Workbench reader checks
`information_schema.schemata` before reporting an empty answer from a
selected database.

History queries now require explicit instance binding; snapshot slots, query
leases and catalogue metric semantics are independently admitted. Tests cover
within-bucket resets, no-data/stale histograms, rollback, forged descriptors,
scope substitution, caller-death cleanup and cooperative deadline refusal.
Atomic diagnostic export additionally binds the admitted query to its exact
history watermark and emits content-addressed masked rows with explicit quality,
loss, transform and unsplit provenance. It neither rereads history nor starts a
training path. No new dependency or automatic history/HTTP/database activation
is introduced.

The same source/toolchain cohort subsequently exercised the explicit Workbench
PromEx-to-ETS sampler: five dedicated tests cover receipt matching, unavailable
capture, reset/stale/gap semantics, periodic retention and startup/lifecycle
boundaries. The owning observability pair passes 11 tests. A separate actual
application boot with both activation flags and its HTTP endpoint explicitly
disabled ran the thermal scenario and admitted one 2,923-byte snapshot into the
default 120-snapshot / 8 MiB history, with zero sampling failures. The application
was stopped afterward. This is source-host integration, not browser-tenant
history, a protected HTTP listener, durable activation or artifact adoption.

The protected local scrape cohort uses the existing Bandit 1.12.5,
ThousandIsland 1.5.0 and Plug 1.20.3 lock entries. Five additional tests exercise
closed auth/configuration and real loopback sockets, including an unread large
body, eight-connection capacity and cleanup; the three observability test files
pass 16 tests. A separate actual application boot used an explicit ephemeral
metrics port, a disposable test credential and a disabled browser HTTP endpoint.
The thermal scenario produced a 5,917-byte HTTP 200 scrape, with no token in the
response or listener options, and application shutdown removed the listener.
No remote/TLS, slow-header whole-request deadline, untrusted-hosted or artifact
adoption claim follows. The ordinary browser Metrics page was not repurposed.

The local-query capability cohort adds 11 base gateway/request tests and four
Workbench integration tests on that same source toolchain. The nine owning
metrics files pass 63 tests, including actual Greptime ingestion; the host's
history/inspection pair passes nine. Suspended real history processes reproduce
deadline/cancellation and late lease-admission cases, without a successful fake
query backend. A real opt-in application boot, with browser HTTP disabled, ran
the thermal example and returned one ETS query point with cumulative value 3
and a query digest, then revoked the scope and stopped the application. No
scope broker survived. These are local source-query results, not tenant/HTTP/
MCP/LLM cancellation evidence. No dependency or lockfile changed.

### BeamLens integration admission

Observation date: 2026-09-21. Upstream tagged 0.3.1 remains the latest Hex
release and is exactly locked in the Workbench reference host. Its
[main supervisor](https://github.com/beamlens/beamlens/blob/v0.3.1/lib/beamlens/supervisor.ex)
starts a log store independently of the selected skills and uses fixed global
names. An empty skill list selects the built-in set; it does not disable it.
Therefore the standard supervisor is not admitted merely by naming a Lab skill.

The [base callbacks](https://github.com/beamlens/beamlens/blob/v0.3.1/lib/beamlens/skill/base.ex)
include node identity, uptime and OS information. The
[operator](https://github.com/beamlens/beamlens/blob/v0.3.1/lib/beamlens/operator.ex)
merges those callbacks into custom skills, queues invocations while running,
and implements the public call timeout as a waiting-client timeout. The idle
invocation handler does not apply its supplied options. The Workbench therefore
composes only BeamLens's public coordinator/operator-supervisor building blocks,
puts the eight-iteration limit into both live process states, and places a
no-queue owner-bound broker in front. No dependency source is copied or patched.

The Lab query gateway addresses the separate local data-access lifecycle using
only its own public history contract. It does not close BeamLens admission.
The Workbench provider boundary uses Codex App Server with an existing ChatGPT-plan login
with available reported quota, uses an ephemeral read-only/no-network turn with
all tool and inherited MCP/plugin surfaces disabled, and retains no account
identity. A disclosed fallback calls only the fixed, already-served local
Ollama model `qwen3.5:4b-q4_K_M`, with no automatic pull. Fake app-server and
Req transport tests cover restrictions, identity omission, API-key refusal,
quota exhaustion, exact-model admission, malformed responses and bounded
worker death. No live provider was invoked during acceptance.

The activated trusted-local tree contains the exact custom skill,
coordinator/operator, BeamLens task supervisor/registry and the dependency's
unavoidable log store. Tests assert that anomaly, tracer, exception and
VM-event processes do not start. They also assert the upstream base callbacks
`get_current_time` and `get_node_info`. Node name, OS and uptime can therefore
reach the selected model. The profile is admitted only when
`WOTEX_LAB_BEAMLENS=trusted-local`, and its browser entry point starts only a
revalidated session-room investigation.

The public profile does not place another tenant in that VM. Every request
starts a target-specific Escript containing the hosted skill in a new external
BEAM VM. The dependency's global names, base callbacks and empty log store are
confined to that worker and disappear at exit. The worker has no tenant,
receiver or provider credential; random loopback capabilities bind its provider
and durable-query calls to the parent request. A Rust custodian owns the process
group, bounds wall time, CPU, resident memory, descendants, file descriptors
and output, and kills observed descendants before returning.
`Investigation.HostedCommand` re-verifies the full digest of the custodian,
Escript runtime and worker archive for every invocation.

The custom skill exposes exactly the four WLB callbacks. Metric calls use
one-call owner-bound gateways and fixed five-minute/query limits. Run summaries
are server-supplied JSON with digests, limited to 8 KiB combined; callback
output has a 16 KiB cumulative budget. The broker admits one host-wide request,
no queue, 4 KiB prompt, 30 seconds and eight turns/actions. Completion, failure,
cancel, timeout and owner death clear context and replace both BeamLens agents.
The loopback-only BAML bridge is disabled outside the profile and refuses
streaming, remote peers, unknown models and oversized/malformed messages. A
boot-random 256-bit Bearer capability from the private client registry is
accepted only during the broker's active request and consumes its eight-call
budget; direct, inactive and over-budget loopback calls are refused. Browser
room death, including session expiry or revocation, cancels the active worker.
The LiveView evidence seam supplies a closed run summary, selects an older
baseline only within the same experiment and keeps the LiveView process as the
broker owner. Tests cover hostile answer text, ignored model URLs, structured
fact/hypothesis presentation, successful completion and worker-killing cancel.

Hosted acceptance builds the native custodian and Escript from source, checks
the generated manifest and digests, and runs the external BeamLens/BAML worker
through the real loopback provider controller with a fake provider transport.
The builder uses clean private Mix, Rebar and Cargo paths, a checksum-verified
private NIF cache and a closed Escript archive. Separate tests cover the
digest-only tenant registry, server-bound durable queries, a real TLS 1.3
listener, cross-tenant substitution, capability exhaustion, output overflow,
timeout and descendant cleanup. The executed artifact is Darwin aarch64. Linux
targets and a deployed public receiver remain unrun evidence cells.

The lock addition is BeamLens 0.3.1 plus `baml_elixir` 1.0.0-pre.27, `lua`
0.4.0, `luerl` 1.5.1, `nimble_ownership` 1.0.2, `puck` 0.2.25, `recon` 2.5.6
and `zoi` 0.18.7. The inspected package licenses are Apache-2.0 except recon's
BSD-3-Clause. BAML uses a precompiled native library; the exercised
`libbaml_elixir-v1.0.0-pre.27-nif-2.15-aarch64-apple-darwin.so` hashes to
`sha256:558904399ecac2c8547e5794f286f47e1066f65db63f590251829acb5980e136`.
This is not Linux or other-architecture evidence. `mix hex.audit` and
`mix deps.audit` reported no matching vulnerability on 2026-09-08; Hex also
warned that the retained Decimal advisory acknowledgement no longer matched
its current feed, which does not override the separately recorded maintainer
range conflict. Fake provider and agent workers plus real BeamLens and metric
processes are the default acceptance path; the integration test asserts the
fake model identity so a live provider cannot satisfy the gate.

## Acknowledged dependency advisories

### Optional Explorer source cohort

Observation date: 2026-09-08. The optional Lab profile and explicit Workbench
host resolve Explorer 0.12.0, aws_signature 0.4.3, table 0.1.2 and table_rex
4.1.0; existing locked versions, including Decimal 3.1.1, are unchanged.
The exact Hex archive checksums are in both lock files. The exercised native
target is `libexplorer-v0.12.0-nif-2.15-aarch64-apple-darwin.so`: upstream's
archive checksum is `sha256:daf57367a83a0cc731af14a7474dfd17f204fa891efa38973983480839ee48c2`,
and the loaded, extracted library hashes to
`sha256:84154cdd12b555990453f6dae40d1c28af51f49490bb264fc0615d3e6cb221ce`.
This is an Elixir 1.20.2 / OTP 29 source cohort, not a Linux, minimum-toolchain,
Nerves or installed-host artifact claim. Explorer/table_rex emit upstream
compiler diagnostics on Elixir 1.20; the Lab and host compile cleanly with
warnings as errors. No dependency code or warning policy was patched to hide them.

`Analytics` uses only admitted in-memory scalar data and closed Polars
operations. It does not call Explorer filesystem, cloud, SQL or arbitrary
expression APIs. Native computation remains inside the VM and is not a
replacement for WLB.06's external-executable containment boundary. The base
archive gate proves neither Explorer nor its profile module enters the first
tensor's dependency closure. No `kino_explorer` or chart wrapper is selected.

### Native SVG chart cohort

Observation date: 2026-09-08. The Workbench's admitted line, area and point
charts are rendered by its own HEEx component from geometry computed in Elixir.
Explorer 0.12.0 remains the optional bounded filtering and aggregation engine;
it is not described as a renderer. The chart descriptor admits inline series
only and exposes no URL, transform, expression, signal or arbitrary JavaScript
execution seam.

The removed vendored Vega 6.4.0, Vega-Lite 6.4.3 and Vega-Embed 7.2.0 files
totalled 832,280 bytes raw and 280,484 bytes gzipped in the reviewed source
tree. Their browser hook, asset provisioner and vendored license copies were
removed with the runtime because the host no longer distributes or executes
those packages. This is a source-composition decision, not a negative claim
about those projects. Consumers needing their broader grammar may compose a
separate renderer and own its compatibility, licensing, CSP and browser tests.

The native renderer retains bounded tables, accessible title/description,
axes, ticks, legend, semantic series classes, missing-value gaps and an explicit
zero baseline for area marks. LiveView updates make Explorer-driven inspection
dynamic without a browser chart compiler. Pan/zoom is neither implemented nor
claimed. Real-browser and packaged-artifact evidence remain separate WLB.08
obligations.

### Nerves firmware systems

The reference is [Raspberry Pi 5](https://hexdocs.pm/nerves_system_rpi5/readme.html).
The [Pi 3](https://hexdocs.pm/nerves_system_rpi3/readme.html) and
[Pi 4](https://hexdocs.pm/nerves_system_rpi4/readme.html) are separate
targets. The [AArch64 guest](https://hexdocs.pm/nerves_system_qemu_aarch64/readme.html)
runs only under emulation.

On 2026-12-30 the source at `packages/wotex-lab/hosts/nerves` in
`909746d15ba8ff68e5dde18c3e7a030b358e796e` produced four unsigned
development images with `mix firmware`. The lock selects Nerves
1.15.0, `nerves_system_br` 1.34.4, the three board systems at 2.1.2
and the guest system at 0.4.2. The GNU toolchains are 15.3.1.
`fwup --verify` accepted each archive. The packaged BEAM executable
is 32-bit ARM hard float on `rpi3` and AArch64 on the other systems.
The `arm` platform architecture labels on `rpi4` and `qemu_aarch64`
are less specific than those executables. Only the guest ran. Neither
signer trust nor physical startup was tested.

### Development firmware inspection and guest replay

The repeat on 2026-12-30 used `packages/wotex-lab/hosts/nerves`
in `92b4843d6d7caf26fa28c6adaf96fea4ea7a9101` and its locked
systems. The [build guide](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/hosts/nerves/README.md)
describes the isolated tool installation. Each target ran
`mix deps.get --check-locked` and `mix firmware`. Each resulting
unsigned image passed `fwup --verify`, `fwup --metadata` and
`bin/check_nerves_firmware.exs` with its own target and empty
workspace. These identify individual builds. A new build needs
its own inspection.

| Target | Role | Firmware SHA-256 |
| --- | --- | --- |
| `rpi5` | Reference board | `9f8d2ebfc1f23c0c226197af55e367c83d3cdc60e42af6bfbd8d99619780f984` |
| `rpi3` | Optional ARMv7 board | `f7d3debe0293dafe345a452cbc6efefd28d1538d8d3410762bf035b3a76779d2` |
| `rpi4` | Compatibility build | `4516a1fb9a9258f4618beffae5d3b574f569b7cd270813a7476384918907ee12` |
| `qemu_aarch64` | Isolated guest | `b8d4e2ed871d48d7330237503aeba693ad90b3536d72a9d66cee72b050919ddc` |

Only `qemu_aarch64` ran. The guest check in
`bin/check_nerves_guest.exs` used a loader with SHA-256
`bcac25387c9ee094d10c0c2d256144004b769af7df429632ba73dc1196e058f4`.
Two isolated runs produced the same observations. The thermal model
proposed 22.0. The loopback Property read returned 20.0 before
restart and 21.0 after reconnect. No Thing remained after cleanup.
Signer trust and all physical boot assertions remain untested.
A guest run cannot qualify USB, GPIO, power behavior or radios.

### Board runtimes on the isolated virtual kernel

On 2026-12-31, `packages/wotex-lab/hosts/nerves` at
`63042e61ccd9e65a422d83c9e961770d188f296e` produced four new
unsigned development images with the same locked systems. The inspection
and runtime commands in `packages/wotex-lab/bin` at
`5c320b109e890059077b85133c28dc0c864b4de3` checked these
images. The six smoke inputs and the thermal fixture were unchanged.

| Target | QEMU CPU | Firmware SHA-256 | BEAM executable SHA-256 |
| --- | --- | --- | --- |
| `rpi5` | Cortex-A76 | `84ca63812964f873d4f56cb77a52a0bcc25b038883b3db1d80488506c0a40f0b` | `8bf020b7ea24fe56a90a96e0371280ea722ff10d3a397795c8d3fe92bb9b2b3a` |
| `rpi3` | Cortex-A53 | `7356994651b0d2968ebc0476de039009711a82b7cc0d7b6c61b98a7faa5b5b6b` | `a020c546a1c645a8eb33e61b5a85116d33a68afb16c1eadf44aff73b22de2696` |
| `rpi4` | Cortex-A72 | `b6919ef7892a99c3f37ba0167789b32650737c2ef1e4fd405ff71021e94a5f75` | `e3fe9e461e904bca5bd9278eedc9ff543210b444756237bea019bdd7a342b421` |

`check_nerves_runtime.exs` ran each extracted SquashFS root read-only
on [QEMU's virtual ARM machine](https://www.qemu.org/docs/master/system/arm/virt.html)
with QEMU 11.2.0, one CPU, 384 MiB of RAM, a 32 MiB temporary data
mount and no network device. The
[0.4.2 portable system](https://github.com/nerves-project/nerves_system_qemu_aarch64/releases/tag/v0.4.2)
archive `nerves_system_qemu_aarch64-portable-0.4.2-31CF801.tar.gz`
had SHA-256 `f10b101fd49cc616060b2a8574b214ebf42c96fb4c4c2913f6c6aebe9a448491`.
Its Linux `Image` had SHA-256
`33f2d8aa71b67cec15c8445d8144fd92564caf62bfea679a66fa61ca04a45d1c`.
The [kernel configuration](https://github.com/nerves-project/nerves_system_qemu_aarch64/blob/v0.4.2/linux/linux-6.18.defconfig)
enables 32-bit execution for the Pi 3 user space.

Each running executable matched the one extracted offline. The word
size was four bytes for `rpi3` and eight for the other two systems.
The separate `check_nerves_guest.exs` run used `qemu_aarch64` firmware
`a7850145885e30dda47c3ffc7df246ad203f1f47a2a3d1a274095e38433c010c`
(SHA-256) and the loader above. Each run produced two matching reports,
with a proposal of 22.0, loopback Property values of 20.0 and 21.0
across reconnect and zero remaining Things. Both the minimum and current
host toolchains verified the Pi 5 and Pi 3 reports.

The board data partition was absent. The virtual kernel used volatile
storage. These checks cover the board user space with that kernel.
They leave signature trust, boot firmware, board kernels, peripheral
behavior and actual boot unverified.

### Historical Nerves Raspberry Pi 4 source cohort

Observation date: 2026-09-08. `hosts/nerves/` pins Nerves 1.15.0,
`nerves_system_rpi4` 2.1.1 and
`nerves_toolchain_aarch64_nerves_linux_gnu` 15.3.1 in its exact lock. The host
test resolves workspace WoTEx dependencies, runs the BinaryBackend and
loopback-reconnect smoke, and deliberately records the hardware boot assertion
as `not_run`. The rpi4 cross-build resolved and compiled the selected system,
toolchain and dependency closure, then stopped at firmware assembly because the
machine has no operator-installed `fwup`. This is source compatibility evidence,
not a firmware, offline-boot, physical-reconnect or released-artifact claim.

### OCI build-source cohort

Observation date: 2026-09-08. The Workbench Dockerfile selects
`hexpm/elixir:1.20.2-erlang-29.0.4-debian-bookworm-20260713-slim` at the
multi-architecture manifest digest
`sha256:290e52da1c5d5cbf62344d384387e8bdfa7d8a64784302bb7770e76ad13c88a5`.
Registry inspection resolved the Linux amd64 child manifest to
`sha256:c079461a18e8a6e5deefd955291cd1e5871de51175b1844bf7b87637aff9d65d`
and Linux arm64 to
`sha256:7abf86163bd3bc60b38bed46116755ffce6a9a960ac57a8c24a3dcb1d9fe67fd`.
Docker's build-graph check accepted the source on Docker 29.4.0; that command
resolved builder metadata and populated the local builder cache, but did not
execute the image stages.

The runtime is uid/gid 65532, emits logs to standard output, uses `/tmp` for
release scratch/crash output and declares `/var/lib/wotex-lab` as ephemeral
instance storage. The documented invocation supplies read-only root, tmpfs,
memory, CPU and PID ceilings and loopback-only port publication. No broker,
database, Maude engine, model provider or remote device route is enabled by
the image source. The local archive gate now produces a successful Workbench
release and a CycloneDX 1.7 production-closure SBOM from candidate archives.
The WoTEx Hex artifacts remain unpublished, so no image digest, signature,
container runtime health or container cleanup result is recorded.

### Optional MQTT cohort

Observation date: 2026-09-08. The optional `emqtt` requirement resolves `gun`
and `cowlib`, which carry open advisories with no patched Hex release at that
date: `GHSA-w4f7-4cxr-rv3c` (gun), `EEF-CVE-2026-43966`, `EEF-CVE-2026-43969`
and `EEF-CVE-2026-43971` (cowlib). Every affected code path is Cowboy/Gun HTTP,
cookie, link-header or HPACK/QPACK handling reached through emqtt's WebSocket
and QUIC transports. `Wotex.Lab.Adapters.MQTT.Session` selects `emqtt_sock`,
the plain TCP transport, and never `emqtt_ws` or `emqtt_quic`.

`mix.exs` (`hex: [ignore_advisories: ...]`) and `.mix_audit.ignore` therefore
acknowledge exactly these identifiers so `mix check` reports a real regression
rather than a permanent failure. This is a dated, scoped acknowledgement, not a
claim that the advisories are invalid: a consumer that also uses gun or cowlib
for HTTP is affected independently of Lab, and the acknowledgement must be
removed once a patched release exists.

### Dependency review, 2026-10-19

At that date, the Lab test server and the then-separate Workbench and Storybook
hosts selected Bandit 1.13.1 with Thousand Island 1.6.0. The
[Bandit changelog](https://github.com/mtrudel/bandit/blob/1.13.1/CHANGELOG.md)
records the security fixes in 1.13.0 and its connection regression fix in 1.13.1.
No Bandit advisory is acknowledged.

The unchanged optional MQTT cohort is emqtt 1.16.1, Gun 2.7.0 and cowlib 2.21.0.
The current CNA ranges exclude that cowlib release from
[the cookie advisory](https://cna.erlef.org/cves/CVE-2026-43969.html) and
[the Link-header advisory](https://cna.erlef.org/cves/CVE-2026-43971.html).
Their acknowledgements and the obsolete Decimal entries have been removed.

An unfiltered MixAudit run reports only `GHSA-w4f7-4cxr-rv3c`: its record
combines Cowboy's `< 2.16.0` range with Gun's `< 2.4.0` range. The
[CNA record](https://cna.erlef.org/cves/CVE-2026-43966.html) identifies Gun's
default outgoing-header guard from 2.4.0. The dependency security test verifies
that locked Gun 2.7.0 rejects CR/LF injection before dispatch with default
options. Only that MixAudit identifier remains acknowledged. Hex retains only
`EEF-CVE-2026-43966` for cowlib's unbounded affected range. The adapter calls
`emqtt:connect/1`, selecting its TCP/TLS socket path; it does not select the
WebSocket or QUIC HTTP paths. This review covers that adapter and locked
cohort, without clearing other consumers of cowlib's affected encoders.

### Dependency review, 2026-12-28

The Lab lock now selects emqtt 1.16.2, Gun 2.9.0 and cowlib 2.23.0.
It contains no Cowboy entry. After the update to Mint 1.12.2,
`mix hex.audit` found no advisories or retired packages.
The unfiltered `mix deps.audit` still reports one identifier for Gun.
The [advisory](https://github.com/advisories/GHSA-w4f7-4cxr-rv3c)
lists Gun before 2.4.0 and Cowboy before 2.16.0 separately. MixAudit
applies both ranges to Gun. The existing exception covers only this
identifier. Recheck both package names when the lock changes, and remove
the exception once the unfiltered audit distinguishes the ranges.

### Decimal affected-range inconsistency

Observation date: 2026-09-08. `decimal` 3.1.1 is reported as vulnerable by the
current EEF/OSV record for `EEF-CVE-2026-32686`, even though that record's prose
says versions before 3.0.0 are affected. The upstream
[3.0.0 changelog](https://github.com/ericmj/decimal/blob/v3.1.1/CHANGELOG.md)
records the decimal128 input limits that reject pathological exponents, and the
[GitHub advisory](https://github.com/advisories/GHSA-rhv4-8758-jx7v) names
3.0.0 as the patched version. The [EEF/OSV record](https://osv.dev/vulnerability/EEF-CVE-2026-32686)
nevertheless listed 3.0.0 through 3.1.1 in its affected-version data on the
observation date. There is no later Decimal release to select.

Hex now reports that `EEF-CVE-2026-32686` matches no locked dependency, so the
Lab no longer suppresses it. `test/wotex/lab/dependency_security_test.exs`
still binds Decimal 3.1.1 and exercises the reported unbounded-exponent payload
behind a deadline, requiring both parse entry points to reject it. A future
matching advisory must fail the audit unless a new dated review establishes a
different exact cohort; contradictory historical metadata is not a standing
waiver.

Selected versions are design baselines, not claims that they are universally
the newest or compatible. Runtime dependencies are pinned by `mix.lock`; full
profile dependency and binary cohorts are admitted by WLB.08. Changing a source
revision requires checking its spec/API/claim differences and renewing affected
evidence. External standards schemas are linked, not copied into Lab fixtures.

The current source selects ExMaude 0.5.0 and Nerves Pi system 2.1.2. The
older archive, cross-compilation and device observations above retain their
original inputs; upgrading a requirement does not transfer that evidence.

### Frontend build and catalogue advisory review

Observation date: 2026-10-23. The Workbench lock selected Storybook 10.6.0,
Vite 8.3.1 and transitive `source-map-js` 1.2.1. The complete pnpm audit
reported nine matching advisories: one critical, three high, four moderate
and one low. The selected replacements are Storybook/framework/a11y 10.6.2,
Vite 8.3.3 and `source-map-js` 1.2.2. No advisory suppression or forced
dependency override is used.

The upstream [Storybook advisory](https://github.com/storybookjs/storybook/security/advisories/GHSA-f2ph-cmg5-wxc8)
identifies the patched preview event-origin handling. The
[Vite patch release](https://github.com/vitejs/vite/releases/tag/v8.3.3)
updates the affected development-server cohort. The
[`source-map-js` release](https://github.com/7rulnik/source-map-js/releases/tag/v1.2.2)
fixes malicious indexed-source-map denial of service.
`pnpm run audit:dependencies` audits the complete lock at every severity and is part
of the frontend gate. A clean audit is dated dependency evidence, not a claim
that future advisories cannot match. Component/browser behavior and production
asset budgets are qualified separately against the replacement lock.

A subsequent compatible patch refresh selects Storybook/framework/a11y 10.6.3,
Vite 8.3.5 and Svelte 5.57.2. The complete lock audit remains clean at every
severity. The [dated dependency review](https://github.com/wotex-project/wotex/blob/main/docs/plans/dependency-refresh-2026-10-23.md)
records the compiler API compatibility alias, published-renderer limitation and
version ranges retained for the numerical and native cohorts.

### Crypto argument-error redaction

Observation date: 2026-10-23. Hex reported `EEF-CVE-2026-105963` against
the locked `plug_crypto` 2.2.0: wrong-typed arguments could expose the secret
key base in a function-clause stack trace. The root tooling, Lab and Workbench
locks, including Workbench's Phoenix Storybook dependency, now select the upstream
[2.2.1 patch](https://github.com/elixir-plug/plug_crypto/releases/tag/v2.2.1).
No advisory exemption is added. The Workbench dependency-security regression
passes malformed salt/options to all four public token operations and checks
the formatted exception and stack trace for synthetic key/salt canaries. Valid
sign/verify and encrypt/decrypt round trips still pass. The normal host audits
and browser session journeys qualify this lock change alongside the frontend
refactor; earlier receipts retain their original dependency cohort.
