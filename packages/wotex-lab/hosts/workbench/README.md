# WoTEx Lab workbench

This is the non-umbrella Phoenix LiveView reference host owned by
[WLB.11](../../../../docs/packages/wotex-lab/specs/WLB.11-workbench-and-design-system.md). It consumes
the public Lab and profile-package APIs; the base `wotex_lab` library does not
depend on Phoenix.

The host exposes three bounded experiments, disposable session-owned Things,
scoped live metrics and downloadable evidence. Running an experiment never
approves a Thing Action. The smart-room experiment stops at a named, expiring
decision and dispatches only after the separate exact approval form passes the
policy and freshness checks again. Mounting or reconnecting starts no room or
experiment.

Session measurements can be frozen using the last successful component and
operation filters. Evidence lists each capture with a direct download, and its session-report download
contains every captured row, including null durations. Captures bind the query,
source, interval, watermark and loss to their digest and remain unchanged as
live measurements arrive. Limits are eight captures per room, 2,000 rows and
256 KiB of canonical content per capture. Reports retain the one-MiB ceiling.

The entry at `/` is a spatial workbench. Search board in its menu or Command/Control K
finds current Things, processes, Directory entries and owned pins. Filtering and
opening a result perform no operation. Back restores the search and selected row. Things, connections, selection and
viewport remain on the same canvas while `/experiments`, `/runs/:id`, `/metrics`
and `/evidence` open contextual panels. Closing a panel returns to the board.
The experiment drawer retains bounded drafts across these transitions. A run's
evidence link selects that exact session-owned run; the separate session report
export includes the session's records. Documentation keeps its own reading
layout. Metrics provides an explicit room-history query builder: choose a metric
and range, query, then pin a measured result. Pins retain units, source, window
and missing samples. Their context menu offers Rename / sources, Refresh,
Pause / Resume and Remove. Save layout retains positions, pin sizes and viewport
for reloads and documentation returns within the signed session. Restored pins
stay paused until Resume; a failed refresh retains the previous timestamped data.
Docs entry retains unsaved geometry, selection, drafts, explicit readings and
completed results in a bounded session snapshot. Return consumes that snapshot
without replaying operations or replacing Save layout; room death, expiry and
revocation discard it. Built reader alignment and live Property observation
remain incomplete. With a configured trusted-local
provider, Metrics also offers Ask: it queries only the admitted room and returns
recorded charts with Pin controls. Pin retains those executed results, without
parsing model text or re-querying. Unavailable providers leave the question
editable and expose Build query. Questions survive panel changes and failures;
navigation cancels running investigations.

## Modbus rooms

The host can offer up to four explicitly configured Modbus TCP endpoints:

```elixir
config :wotex_lab_workbench,
  room_profiles: [
    %{id: "zone", title: "Zone controller", host: {127, 0, 0, 1}, port: 5020, unit_id: 1}
  ]
```

The board menu lists these choices. Start selects one; End room releases it
without resetting the device. An endpoint belongs to one room at a time.
Opening a page, listing profiles and starting a room perform no network reads.
Inputs are closed and validated before startup; the browser supplies only a
configured id. Classic Modbus TCP has no authentication or encryption, so the
host owns endpoint trust and network access.

This reference profile reads big-endian float32 temperature from Input Registers
0–1, power from Input Registers 2–3 and target from Holding Registers 0–1
(zero-based offsets). `setTarget` writes the target through function 16 after
the existing separate approval. Values come from transport results; the profile
does not seed the device. It offers explicit reads and no observation or Event
capability. Each request opens and closes its own connection with a 1000 ms
maximum. Failed reads preserve the last timestamped reading with an error.
Ending, revoking or expiring a room discards its pending decisions and results;
transport workers must stop before the endpoint can be reused.

The Elixir browser lane boots the independent PyModbus Testcontainers peer:

```sh
WOTEX_LAB_E2E=1 WOTEX_LAB_SIMULATORS=1 mix test test/e2e
```

It checks reads, approval, actual register readback, peer failure, endpoint
isolation and cleanup. Docker is required only for the explicitly selected
simulator lane. The peer and Testcontainers remain test dependencies.

## Development

From this directory:

```sh
WOTEX_PATH_DEPS=1 mix setup
WOTEX_PATH_DEPS=1 mix seed
WOTEX_PATH_DEPS=1 mix phx.server
```

Open the Workbench at <http://localhost:4000/> or its development live
catalogue at <http://localhost:4000/storybook/islands>.

`priv/seeds.exs` owns reference-room simulator values and component and island Storybook
examples. `mix seed` generates deterministic JSON; `mix seed --check` refuses
missing or stale output without writing it. Neither command starts a room or
performs an operation. The host gate checks these files. Room startup validates
the generated seed before starting its Things; invalid or missing data refuses
startup. Browser islands receive only server snapshots. Static Storybook imports
the generated examples; production bundles exclude them. In development and
test, Phoenix Storybook is mounted by this application at `/storybook` and
reads the shared `priv/seeds/islands.json` and `priv/seeds/components.json`
artifacts. Open <http://localhost:4000/storybook/review> or choose
**Lab tasks → Action review → States** in static Storybook. The ten examples
share their payload digests. Expand a digest or enter a local note to check
reflow. No example sends a decision to a room. The Phoenix Storybook
manager is absent from production compilation, the router and the release
dependency closure. In a narrow window, use **Open stories** to show the
index. Press Escape to return to the same control. Use **Story view** to
change views without opening the index.
This host uses disposable room processes rather than Ash resources or a database.

`WOTEX_PATH_DEPS=1` is the sole workspace switch. With it unset, dependencies
are resolved as versioned artifacts. LiveView owns session state, admission and
commands. Svelte 5 enhances closed chart, table, tab and Svelte Flow canvas
projections; semantic HEEx/SVG fallbacks remain available if an island fails.
Assets are built locally with the pinned pnpm/Vite toolchain. The running
Elixir release starts no Node process and loads no remote browser runtime.

The development toolchain also pins Pagefind 1.5.2 for documentation builds.
`pnpm install --frozen-lockfile` installs the local builder at
`node_modules/.bin/pagefind`; a default documentation build uses that executable.
An explicit `--pagefind-executable` overrides it. The legacy
`--phoenix-assets-source` option still selects that source's builder when supplied.
Generated indexes ship as static assets; the running release starts no search
builder. The Workbench uses Phoenix Assets 2.0.1 with DocShell 1.0.0.
The published renderer supplies the inline search controls and static
assets. Run the hosted and static Chromium journeys with the locked graph
and the Workbench Pagefind executable.

```sh
WOTEX_PATH_DEPS=1 MIX_ENV=test mix deps.get --check-locked
pnpm install --frozen-lockfile
pnpm exec playwright install chromium
pnpm run build
WOTEX_PATH_DEPS=1 pnpm run check:browser:documentation
```

The tests use a local fixture and block external requests. They leave the
public site unchanged. Explicit local renderer and DocShell source overrides
remain available for separate development checks.

Build both documentation views from the same generation. The publication
check requires `.wotex/hosted-site.json` version 2. Rebuild older producer
trees before combining them with a new catalogue. Keep the hidden files
and both search copies intact. A changed file or unmatched Storybook
manifest stops activation and leaves the previous site in place.

To check a complete local publication, point the Workbench at the
absolute path of a trusted tree produced by `mix wotex_lab.docs.build`.
Include its hidden `.wotex` directory when extracting a local archive.

```sh
WOTEX_PATH_DEPS=1 WOTEX_LAB_E2E=1 WOTEX_LAB_DOCUMENTATION=1 \
  WOTEX_LAB_DOCUMENTATION_ARTIFACT="$PUBLICATION" \
  mix test test/e2e/documentation_publication_test.exs \
  --include documentation_publication --warnings-as-errors
```

This checks route identities and page digests against the built-in site.
Chromium reads each source's landing page plus a module member, specification
and evidence page at two widths. It runs the local accessibility checks
and searches the generated Pagefind index with external requests blocked.
A `/docs/` build also compares both readers' article contents, links and
accessible names. A repository subpath exercises the static reader only.

For browser coverage of every article, verify the extracted publication's
output digest independently and keep the tree unchanged. Use a new empty
directory outside the source and publication for each set of results.
Set `DIGEST` to that verified `sha256:` value and `RESULTS` to the absolute
directory path. Use the same checkout and browser for every run. From
the Workbench directory run the following in a disposable shell.

```sh
set -eu
export WOTEX_PATH_DEPS=1 WOTEX_LAB_E2E=1 WOTEX_LAB_DOCUMENTATION=1
export WOTEX_LAB_DOCUMENTATION_ARTIFACT="$PUBLICATION"
export WOTEX_LAB_DOCUMENTATION_DIGEST="$DIGEST"
export WOTEX_LAB_DOCUMENTATION_BATCH_DIR="$RESULTS"
file=test/e2e/documentation_publication_test.exs
total=$(elixir -e '
  [path] = System.argv()
  routes = JSON.decode!(File.read!(path))["routes"]
  IO.write(Integer.to_string(div(length(routes) + 63, 64)))
' "$PUBLICATION/site-manifest.json")
i=1
while [ "$i" -le "$total" ]; do
  WOTEX_LAB_DOCUMENTATION_BATCH="$i" \
    mix test "$file" --only documentation_batch --warnings-as-errors
  i=$((i + 1))
done
mix test "$file" --only documentation_coverage --warnings-as-errors
```

Keep all test exit statuses alongside the result directory. Each batch
checks at most 64 routes and writes one file per width without overwriting
earlier results. The final check rejects any missing, extra or altered file.
Use a fresh directory after a failed run. These local checks do not certify
accessibility or demonstrate deployment.

To compare the entire painted document in Firefox, use two independently
verified extractions of the same cohort. Keep `PUBLICATION` and `DIGEST`
set to the root build. Set `PREFIXED` to the absolute path of the static
build under a repository prefix and `PREFIXED_DIGEST` to its output pin.
Run the loop above with the following changes before `i=1`. Set `RESULTS`
to a fresh empty directory for this check. Repeat with `dark` and
`contrast`, using a separate result directory each time.

```sh
export WOTEX_LAB_E2E_BROWSER=firefox
export WOTEX_LAB_DOCUMENTATION_PREFIXED_ARTIFACT="$PREFIXED"
export WOTEX_LAB_DOCUMENTATION_PREFIXED_DIGEST="$PREFIXED_DIGEST"
export WOTEX_LAB_DOCUMENTATION_THEME=light
export WOTEX_LAB_DOCUMENTATION_BATCH_DIR="$RESULTS"
file=test/e2e/documentation_height_test.exs
```

The check compares contiguous PNG strips from Workbench and both static
mounts. All three must agree exactly. Keep the two original Chromium
runs for accessibility, viewport and semantic coverage.

For the disposable Workbench archive check, use a trusted `/docs/` release
publication. Pass the original SHA-256 pin of `.wotex/hosted-site.json`
recorded by the producer, including the `sha256:` prefix. Run from the
Lab package directory with a fresh absolute output path.

```sh
WOTEX_PATH_DEPS=1 mix run --no-start bin/check_workbench_archive.exs \
  --documentation-root "$PUBLICATION" --hosted-digest "$HOSTED_DIGEST" \
  --output "$OUTPUT"
```

With both publication flags omitted, the check builds a small fixture.
A supplied pair must match. The check never substitutes a fixture on error.

Add `--browser` to run the Workbench Playwright tests against the extracted
release. Install the same Chromium build used by the local browser suite.
The client runs from the source project. The server runs from the private
extraction with the bundled runtime and a temporary loopback port. One
session mounts the islands. A second blocks the lazy modules listed in the
release manifest and exercises the server controls. Both sessions export
their own evidence before the launcher exits.

With `--browser` and both publication flags, the client first compares
the extracted Workbench reader with the static site at 320 and 1280 CSS
pixels. It checks the real search index. The release confirms no session
was created. A failed comparison prevents export. With the fixture only
the two experiment journeys run.

Biome owns frontend formatting and linting, including Svelte scripts and markup.
The pinned configuration uses two-space indentation, a 100-column line width,
semicolon-free JavaScript/TypeScript, braces on control flow, sorted imports and
explicit type imports. Unused code, explicit `any`, non-null assertions and
functions above a cognitive complexity of 20 fail the check. Accessibility
exceptions identify the exact ARIA interaction; required CSS overrides carry
local explanations. Selector-specificity ordering is exempt because component
variants span independent DOM scopes.

The frontend uses Svelte 5 runes, typed props and named arrow functions.
Protocol transitions stay in pure helpers; each mounted island owns a closure
controller. `createLiveViewHook` adapts LiveView's receiver to explicit callback
arguments. Application code defines no classes or object methods. Event markup
allows expression-bodied handlers; blocks use named script functions. Branching
and async work live in named functions. Functions have blank lines between them.

`assets/primitives/<name>/` owns base controls; `assets/components/<name>/`
owns composed UI and colocated stories. `assets/design-system/` owns tokens,
icons and styles. `assets/islands/<name>/` contains thin transport adapters;
grid, tabs and chart adapters render the shared components. Storybook-only
wrappers live in `assets/catalogue/` and consume Mix-generated examples.
Internal imports use `$lib/...` or `$seeds/...`, with actual `.ts` extensions.
Vite, Storybook, TypeScript and Node unit tests resolve the same aliases.
Node 22.15 or newer is required for the unit runner's synchronous alias hooks.

The AST architecture check rejects classes, function/method declarations,
relative application imports, `.js` source imports, inline event callbacks,
raw domain controls, components over 300 lines, missing spacing and missing
component stories. It also follows eager local calls to detect load-order
failures that TypeScript does not detect. Its negative tests distinguish code
from strings and exercise Svelte handlers, scope and deferred callbacks.
`pnpm run format` fixes spacing without running the style gate; `pnpm run lint`
checks it. The [frontend standard](../../../../docs/packages/wotex-lab/frontend-standard.md)
owns the complete contract, source paths, CI reach and constructor exemptions.

From the repository root, run
`pnpm --dir packages/wotex-lab/hosts/workbench run format` to format or
`pnpm --dir packages/wotex-lab/hosts/workbench run lint` to check without writing.
`pnpm run check` and the host gate both enforce Biome before building assets.

The local completion gate is:

```sh
WOTEX_PATH_DEPS=1 mix check --no-retry
```

It fetches the locked dependencies first, then compiles with warnings as
errors and runs formatting, strict Credo (the Lab's `.credo.exs` plus this
host's), unused-dependency and advisory audits, Dialyzer, Doctor, docs, the
tests with the 90% coverage floor of `coveralls.json` and the boundary scan.
It also installs the locked frontend dependencies and runs Svelte/TypeScript
diagnostics, layout/graph/protocol units, Vite, production asset-budget checks
and the static Storybook build. `pnpm run audit:dependencies` checks the full
frontend lock and fails on advisories of any severity; it is part of
`pnpm run check`.
The Lab's full gate (`mix pkg wotex-lab check --no-retry`) runs it as its
`workbench` tool. The host uses a small native check runner because its
accepted location is two levels below another Mix project, a shape that
ex_check interprets as a possible umbrella child. `.check.exs` remains the
declarative list of the same checks. Node and pnpm are build and verification
tools; generated Vite assets are not checked in. The exact Decimal 3.1.1 parser regression and removal of
the now-unmatched advisory waiver are documented in the Lab's
[dependency review](../../../../docs/packages/wotex-lab/provenance/standards-and-dependencies.md) and
protected by the host's own locked-version and bounded-parser regression.

End-to-end journeys live in `test/e2e/` as Elixir ExUnit tests using
PhoenixTest.Playwright. From the repository root, run the complete suite:

```sh
pnpm --dir packages/wotex-lab/hosts/workbench run build
pnpm --dir packages/wotex-lab/hosts/workbench run storybook:build
WOTEX_LAB_E2E=1 mix pkg wotex-lab cmd --cd hosts/workbench mix test test/e2e
```

The suite requires the locked Playwright installation and its Chromium browser;
it does not download either. It starts an ephemeral loopback endpoint and owns
disposable sessions, rooms and browser contexts. Normal `mix test` excludes
the `e2e` tag and starts no browser or HTTP listener. The connection suite checks
keyboard focus, retained drafts, Apply/Remove, concurrent stale edits, replaced
edges and layout boundaries. Other journeys cover backend metric pins,
captures/downloads, Action review/cancel/approval, observations, reconnect,
search and no-JavaScript fallbacks. The current Lab CI lane explicitly
installs Chromium and runs these journeys. Ordinary local checks do not
download browsers.

In static Storybook, open the preview appearance menu in the toolbar.
Choose Light, Dark, High contrast or System. System follows changes in
your browser's color preference. Light is the default. For a direct
preview link, use the Storybook global, for example
`iframe.html?id=components-canvas--connected&viewMode=story&globals=appearance:dark`.

The browser suite runs static Storybook on an owned loopback server.
It checks the keyboard menu and focus return, then verifies each story's
colors and accessibility results for all three explicit appearances and
both system preferences. Asset tests cover frontend units separately.

## Interactive charts and browser evidence

The host explicitly selects Explorer 0.12.0 and invokes the shared
`Wotex.Lab.Analytics` profile when “Apply analysis” is submitted. Series and
inclusive event-time filters, line/point/area selection and compatible-unit
comparisons are read-only: they cannot re-run an experiment or change its
evidence. Summaries distinguish observations, missing and nonfinite values;
tables show at most 100 rows and both source and query digests. Empty ranges
are not measured zeros. Reload does not replay the query. No `kino_explorer`
dependency, arbitrary SQL/expression or browser-selected instance is admitted.

The server owns chart data and accepts no URL, expression, signal or arbitrary
Vega grammar. LiveView supplies each admitted analysis result to the Svelte
chart and its native SVG/table fallback. Both retain source units and missing
steps; the table shows at most 100 rows. Spatial canvas pan/zoom moves the board,
not the query window or chart's numerical domain. Explorer remains the dynamic
analysis engine.

Tensor previews split the lazy batch before stacking and slice before copying
to host lists. Their observed/filled counts describe only the shown elements,
with row/feature/vector truncation disclosed. Min/max downsampling keeps gap
sentinels around retained extrema; it cannot draw a line across an omitted gap.
Its interval is input points per bucket, not an assumed event-time duration.

The Elixir browser suite above covers analysis marks and exact chart links,
saved dashboard definitions and downloads, keyboard-loaded history, narrow
reflow and reload without replay. It also checks escaped Thing Description
titles, disabled investigation without a provider, unavailable formal engines,
immutable frozen datasets and approval/cancellation around reconnects.
`pnpm run check:browser:islands` selects the reconnect and failed-chunk/snapshot
journeys. `WOTEX_LAB_E2E=1 mix test test/e2e/storybook_islands_test.exs`
selects the live catalogue journeys on the same endpoint.

These checks use the pinned Playwright installation and an owned ephemeral
loopback server. They establish source behavior for that cohort, not a complete
browser compatibility matrix, WCAG certification or installed-artifact adoption.

## Optional operator-owned metrics

`WOTEX_LAB_PROMEX=1 WOTEX_PATH_DEPS=1 mix phx.server` explicitly activates the
fixed host collector. It is off by default and describes the Workbench Lab
instance as a whole, not individual browser sessions. It starts no public
scrape listener, Grafana agent, database, LLM or built-in VM/LiveView inspection.
The 43 custom definitions come from the Lab catalogue. The selected public
PromEx storage adapter has a 256-scalar-series budget; histogram buckets, sum
and count each consume capacity. It aggregates synchronously without buffering
raw samples, preserves inclusive buckets/subsecond sums, and counts drops and
invalid source measurements. Backend labels default to `other`, not an inferred
or changed Nx backend. An attached operator IEx session can call
`PromEx.get_metrics(WotexLabWorkbench.Observability.PromEx)` without self-HTTP.

Add `WOTEX_LAB_METRICS_HISTORY=1` to explicitly activate local history alongside
PromEx. Enabling history without PromEx refuses startup. The sampler captures
every five seconds into 120 snapshots / 8 MiB of volatile ETS, with one writer
and no catch-up queue. It starts no database and uses no fake successful sink.
Reviewed host configuration can set `metrics_history_options` (`interval_ms`,
`max_snapshots`, `max_bytes`, `max_queries`) within the documented hard bounds.
An operator can inspect `WotexLabWorkbench.Observability.Sampler.stats()` and
`Wotex.Lab.Metrics.History.stats(WotexLabWorkbench.Observability.Supervisor.History)`.

The public capture API pairs PromEx text with the custom adapter's body-hash
receipt, preserving reset identity, clocks and loss counters. Changed or
unavailable receipts fail the sample; the sampler counts failures and subsequent
gaps, preserves one-time stale markers and exposes evictions through history.
Its fixed instance is `workbench`, not the current browser session. No browser
route reads this host-wide history; only the separately activated loopback
query listener described below does. Public tenants use the durable-only
gateway described below. Restarting the optional supervisor discards its history;
neither sampling nor dataframe conversion makes it durable or training data.

Set `WOTEX_LAB_GREPTIME_URL` to the exact local endpoint
`http://127.0.0.1:<port>/v1/prometheus/write` together with
`WOTEX_LAB_PROMEX=1` to activate the bounded remote-write exporter. Other hosts,
paths, URL credentials, queries and fragments are refused; remote/TLS export is
not silently treated as this local profile. If `WOTEX_LAB_GREPTIME_TOKEN` is
present, it must be a 43–128 character URL-safe Bearer token and is resolved
from that fixed environment reference inside each export worker rather than
stored in application state. Adding `WOTEX_LAB_METRICS_HISTORY=1` writes the
same captures to volatile ETS and GreptimeDB through the exporter; the periodic
standalone sampler is then omitted so captures are not duplicated.

Retention is provisioned explicitly. From an attached operator session, run
`WotexLabWorkbench.Observability.Provisioning.provision("http://127.0.0.1:<port>", database: "wotex_lab")`
to create the database with the seven-day default TTL, or pass `ttl: "30d"`
(whole hours or days from `1h` to `3650d`). The call verifies the TTL that the
receiver reports and repeats safely to change it. Then set
`WOTEX_LAB_GREPTIME_DATABASE=wotex_lab` so each write carries
`x-greptime-db-name`; without it writes go to `public`, which the Lab does not
provision. GreptimeDB removes expired data per flushed file, so recent unflushed
rows can outlive the TTL briefly. Durable-row verification remains operator
work.

For a hosted receiver, set `WOTEX_LAB_GREPTIME_ADMIN_TOKEN` in the attached
operator session and call
`WotexLabWorkbench.Observability.Provisioning.provision_hosted("https://metrics.example", database: "wotex_lab", ttl: "30d")`,
adding `tls_ca_certfile:` for a private CA. The administrative token follows
the 43–128 character URL-safe rule and must differ from every export, query,
OTLP and listener token; the call refuses it otherwise. It uses the same
hosted DNS, pinning and TLS checks as hosted export.

For an operator-provisioned remote receiver, explicitly select the separate
hosted profile:

```console
WOTEX_LAB_PROMEX=1 \
WOTEX_LAB_GREPTIME_PROFILE=hosted \
WOTEX_LAB_GREPTIME_URL=https://metrics.example/v1/prometheus/write \
WOTEX_LAB_GREPTIME_AUDIENCE=https://metrics.example \
WOTEX_LAB_GREPTIME_TOKEN=<43-128-character-url-safe-token> \
mix phx.server
```

`WOTEX_LAB_GREPTIME_CA_CERTFILE` may name an explicitly provisioned private CA;
otherwise the system trust store is used. Hosted export requires HTTPS, an
exact audience origin and Bearer authentication. Each write re-resolves the
host, refuses private/link-local/metadata/multicast or mixed DNS answers, pins
one public peer, and verifies the original hostname through TLS. It follows no
redirect and performs no implicit client retry. This is an egress transport
profile, not evidence that a remote receiver retained the row; remote scrape
ingress and deployment verification remain separate.

An operator attached to this same VM can explicitly open a short-lived query
scope. This requires the history activation above; it never enables it:

```elixir
alias WotexLabWorkbench.Observability.Inspection
alias Wotex.Lab.Metrics.Gateway

{:ok, access} = Inspection.open()
monitor = Process.monitor(access)
now = DateTime.utc_now()
{:ok, reference} = Gateway.query(access, %{
  "schema_version" => "1.0.0",
  "metric" => "nx_operations_total",
  "aggregation" => "sum",
  "start_at" => DateTime.to_iso8601(DateTime.add(now, -60, :second)),
  "end_at" => DateTime.to_iso8601(now),
  "step_ms" => 5_000
})
receive do
  {:metric_query, ^access, ^reference, result} -> result
  {:DOWN, ^monitor, :process, ^access, _reason} -> {:error, :inspection_unavailable}
after
  3_000 -> Gateway.cancel(access, reference)
end
:ok = Gateway.revoke(access)
Process.demonitor(monitor, [:flush])
```

The owner is the calling process, not a supplied identifier. The broker admits
one scope per process and 32 for the host, binds the exact history PID and
generates its session identity. A scope defaults to 30 seconds, 12 calls and
two in-flight queries; `open/1` accepts only `ttl_ms` (1–60,000), `max_calls`
(1–128) and `query_limits` that tighten the Lab defaults. The two-second query
deadline includes blocked history calls. Cancellation, expiry, owner/history
death and host shutdown stop pending workers; failures consume admitted-call
budget. Already delivered results are inert and must be ignored after closure.
Monitor the gateway: abrupt process/VM death can prevent a terminal reply and
must be reported as unavailable, not a completed query or cancellation.
There is no result-retention service or queued-query backlog.

Request fields cannot select scope, credentials, limits, endpoints, SQL or
modules. Copied gateway PIDs do not authorize a different process. This local
operator API is not exposed by a browser event, HTTP route or MCP tool, and
does not imply hostile shared-VM isolation.

The browser BeamLens profile is trusted-local only and requires all four
explicit settings:

```console
WOTEX_LAB_PROMEX=1 \
WOTEX_LAB_METRICS_HISTORY=1 \
WOTEX_LAB_BEAMLENS=trusted-local \
WOTEX_LAB_BEAMLENS_PROVIDER=codex_then_ollama \
mix phx.server
```

Use `WOTEX_LAB_BEAMLENS_PROVIDER=ollama` to prohibit Codex entirely. The first
mode uses an existing signed-in ChatGPT-plan Codex session and visibly falls
back to the fixed local model `qwen3.5:4b-q4_K_M`; it never accepts Codex
API-key auth or downloads a model. Codex runs one ephemeral read-only/no-network
turn in an empty private directory with tools, search, connectors and inherited
MCP/plugin entries disabled. The internal BAML bridge accepts only bounded,
non-streaming loopback requests carrying its boot-random capability while the
broker owns an active investigation. The capability is call-bounded and
inactive between requests; the bridge is unavailable when the profile is off.

`WotexLabWorkbench.Investigation.Broker.ask/2` is the trusted-local prompt entry
point used by the run and evidence LiveViews. It admits one host-wide
investigation with no queue, binds browser work to the live session room,
returns an owner-only reference, and sends
`{:investigation, reference, result}`. Its 30-second/eight-turn lifecycle clears
run context and replaces the BeamLens agents after every terminal state.
Session expiry/revocation terminates the room-bound worker. The four custom
callbacks cannot issue Actions or select scope/endpoints. BeamLens
0.3.1 nevertheless adds node/OS/uptime callbacks and starts its log store. The
public profile below confines those processes to a new external VM for each
request instead of sharing this trusted-local tree.

Before a question is submitted, the composer states whether investigation data
leaves this host. With `codex_then_ollama` it does: Codex is attempted first,
then the configured Ollama endpoint. With `ollama` it stays on the host only
for a loopback base URL. The composer lists the bounded content a request can
include, including the node name, operating system, uptime and current time
that BeamLens adds.

The browser revalidates the signed session and live room on every submit and
cancel, then supplies only the selected run and nearest older same-experiment
run through a closed summary. It renders one escaped terminal answer with
facts, hypotheses, missing evidence and provider/model status. Model-supplied
URLs are ignored; evidence links remain local, and the answer has no Action or
approval seam. A finding appears only when it cites `sha256:` digests that
this investigation received from its run summaries or callbacks. Other findings
are withheld and counted under missing evidence. When no finding remains, the
answer is marked unsupported.

## Public tenant metrics and investigations

The public profile reads only a configured durable receiver. It never exposes
the Workbench's volatile history or accepts a browser, scrape, operator-query,
Greptime write/query/admin or OTLP credential as a tenant credential.

Build and qualify the target-native worker from the repository root. Both
commands are local and offline; neither publishes or adopts an artifact.

```console
mix pkg wotex-lab wotex.lab.hosted.build \
  --workspace /srv/wotex/hosted-investigation \
  --runtime /opt/erlang/bin/escript

mix pkg wotex-lab wotex.lab.hosted.check \
  --workspace /srv/wotex/hosted-investigation \
  --runtime /opt/erlang/bin/escript
```

The workspace contains `native-build.json` and two executables under
`output/bin`. Copying the files elsewhere changes the configured paths but not
their required full SHA-256 digests. The Escript runtime must remain in its
installed Erlang tree; copying that executable alone can break its runtime
lookup. The build task accepts only the repository's pinned Erlang, Elixir and
Rust versions, clears ambient compiler flags and performs clean Mix, Rebar and
Cargo builds in private directories. It verifies each precompiled NIF against
the dependency's checked-in checksum before copying it into a private read-only
cache, disables network retrieval, and records those inputs in
`native-build.json`. The final Escript contains only the hosted worker, the Lab
metric modules it calls and their runtime dependencies.

Provision a JSON file owned by the Workbench account and readable only by that
account. It contains digests, not Bearer tokens:

```json
{
  "schema_version": "wotex-lab-hosted-tenants/v1",
  "tenants": [
    {
      "id": "tenant-a",
      "instance": "tenant-a-metrics",
      "token_sha256": "sha256:0000000000000000000000000000000000000000000000000000000000000000"
    }
  ]
}
```

Replace the example digest with the lowercase SHA-256 of a randomly generated
43–128 character URL-safe token. Keep the token in the client secret store; do
not put it in this file or the Workbench environment. Tenant ids, instances and
digests must each be unique, and a tenant token must differ from every other
Workbench credential.

The profile requires the durable reader settings described above and these
additional values:

```console
WOTEX_LAB_HOSTED_PORT=4443 \
WOTEX_LAB_HOSTED_BIND=0.0.0.0 \
WOTEX_LAB_HOSTED_TLS_CERTFILE=/etc/wotex/tls/server.pem \
WOTEX_LAB_HOSTED_TLS_KEYFILE=/etc/wotex/tls/server-key.pem \
WOTEX_LAB_HOSTED_TENANTS_FILE=/etc/wotex/hosted-tenants.json \
WOTEX_LAB_HOSTED_PROVIDER=codex_then_ollama \
WOTEX_LAB_HOSTED_RUNNER=/srv/wotex/hosted-investigation/output/bin/wotex-hosted-investigation-runner \
WOTEX_LAB_HOSTED_RUNNER_SHA256=sha256:<full-runner-digest> \
WOTEX_LAB_HOSTED_ESCRIPT=/opt/erlang/bin/escript \
WOTEX_LAB_HOSTED_ESCRIPT_SHA256=sha256:<full-runtime-digest> \
WOTEX_LAB_HOSTED_WORKER=/srv/wotex/hosted-investigation/output/bin/wotex-lab-hosted-worker \
WOTEX_LAB_HOSTED_WORKER_SHA256=sha256:<full-worker-digest> \
WOTEX_LAB_HOSTED_WORK_ROOT=/var/lib/wotex/hosted-work \
mix phx.server
```

Create the work root before startup, make it a real directory rather than a
symlink, and grant access only to the Workbench account. The configured runner,
runtime and worker must be stable regular files without group or other write
permission. The tenant file and TLS private key must have no group or other
permissions; the certificate must not be group- or other-writable.

Use `WOTEX_LAB_HOSTED_PROVIDER=ollama` to prohibit Codex. The internal provider
and query bridge URLs default to the Workbench endpoint on `PORT`; override
`WOTEX_LAB_HOSTED_PROVIDER_URL` and `WOTEX_LAB_HOSTED_QUERY_URL` only with exact
loopback URLs when the endpoint uses another local topology.

The TLS listener serves only `POST /v1/query` and
`POST /v1/investigations`. Authentication binds the tenant's configured metric
instance before decoding the query. Query bodies cannot select an instance,
receiver, database, endpoint, credential or limit. Investigation bodies contain
only `prompt`, `current` and `baseline`. Each investigation starts a fresh
external BEAM VM under the native process-tree custodian; the worker receives
expiring loopback capabilities and no tenant, receiver or provider credential.
The [WLB.10 contract](../../../../docs/packages/wotex-lab/specs/WLB.10-metrics-storage-and-ai-inspection.md#public-tenant-gateway)
defines the request, rate, concurrency, resource and evidence limits.

The Metrics page's portable-panel selector exports only catalogue definitions
through `/metrics/dashboard.json`, with 1–16 known IDs. A verified browser
session is required; no room or collector starts. Importing the JSON and
choosing a Prometheus-compatible source are operator actions. The export
preserves label sets, uses five-minute counter rates and bucket-derived p95,
and never fills missing data with zero. Saved arrangements are session-only and
cannot activate either the collector or the separately configured durable
exporter.

Once a room exists, **Load history** charts the saved panels from that room's
own history. Each room owns a catalogue collector attributed to the room
process, the processes it started and the tasks it awaits. It also owns a
volatile history of at most 120 snapshots and 1 MiB. The room captures after
each run or approval and every five seconds, and discards both with the room.
Things' server processes, shared host processes and other sessions are not
included. Choose a 5-minute, 15-minute or 1-hour range. Counters show the
per-second rate inside each step, gauges the last value and histograms the
bucket-derived p95. Each panel shows at most eight label sets, states the total,
and lists its freshness, history markers and query digests. Empty steps are
gaps. Opening the page runs no query, and this history is separate from the
host-wide PromEx collector.

The separately selected Grafana lane checks import and query execution for one
pinned server cohort. It needs Docker and the digest-pinned Grafana 13.2.2 and
GreptimeDB 1.1.4 images, which it does not pull:

```sh
docker pull grafana/grafana:13.2.2@sha256:ac461fb352abc50da10a51c7d02462e9c05488f11f53f14b3ad79a8145f638a0
docker pull greptime/greptimedb:v1.1.4@sha256:9726587eac95d0360755254cd59a528dbf48abfdf268478aea6a644f62afe44c
WOTEX_LAB_GRAFANA=1 WOTEX_PATH_DEPS=1 mix test test/wotex_lab_workbench/grafana_import_test.exs
```

The test writes two real PromEx captures through the bridge. It imports the
downloaded JSON for all 43 panels, runs every stored target through Grafana
and removes its containers and network. It covers neither Grafana browser
rendering, other Grafana versions nor a Prometheus server.

### Protected local scrape

The optional scrape listener has its own port and serves only `GET /metrics`;
it does not replace the browser host's `/metrics` page. Set
`WOTEX_LAB_METRICS_PORT` explicitly (for example 9464) alongside
`WOTEX_LAB_PROMEX=1`, and supply `WOTEX_LAB_METRICS_TOKEN` through your process
manager's secret environment. Use a cryptographically random URL-safe token
of 43–128 characters (32 random bytes encoded as unpadded base64url is 43).
No credential is discovered or generated, and only its SHA-256 enters the
listener's options. Rotate it by restarting with a newly provisioned token.

Clients must send `Authorization: Bearer <token>`. Cookies, browser sessions,
query strings and forwarding headers grant no access. The address is fixed to
127.0.0.1; binding another address is not an option. HTTP/2, WebSockets, CORS,
compression and connection reuse are disabled. It admits eight connections,
16 headers of at most 2,048 bytes, a 1,024-byte request line, no request body
and at most one MiB of response text. Socket read/write inactivity timeouts
are two seconds; this is not an absolute slow-header deadline or an untrusted
remote-service claim. The same custom metric collector remains host-wide.

An unavailable collector returns 503, never empty success. Responses are
non-cacheable; protocol/exception logging is disabled on this listener to
avoid reflecting credential-bearing input. HTTP status remains observable to
the client. This local operator profile is not a TLS/remote deployment, and
must not be port-forwarded or exposed by a proxy as if it were one. Neither
the listener nor its credential starts a database, history, experiment or LLM.

### Protected local query

The optional query listener is a second loopback listener for the operator
history. Set `WOTEX_LAB_METRICS_QUERY_PORT` and `WOTEX_LAB_METRICS_QUERY_TOKEN`
together with `WOTEX_LAB_PROMEX=1` and `WOTEX_LAB_METRICS_HISTORY=1`. The query
token follows the scrape token rules and must differ from it; startup is
refused otherwise.

Send `POST /query` with `Authorization: Bearer <token>`,
`Content-Type: application/json` and a `Content-Length` of at most 8,192 bytes.
The body holds only `schema_version`, `metric`, `aggregation`, `filters`,
`quantile`, `start_at`, `end_at` and `step_ms`:

```sh
curl -sS -X POST http://127.0.0.1:9465/query \
  -H "Authorization: Bearer $WOTEX_LAB_METRICS_QUERY_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"schema_version":"1.0.0","metric":"nx_operations_total","aggregation":"sum","start_at":"2026-01-01T00:00:00Z","end_at":"2026-01-01T00:05:00Z","step_ms":5000}'
```

The server chooses the instance and session scope. Each request gets one
short-lived inspection scope limited to a six-hour range, 2,000 points,
256 KiB of output and a two-second deadline. Refusals are JSON objects with a
stable `code`. Like the scrape listener, this profile is loopback-only unless the remote
transport below is selected, and it is not a tenant endpoint.

To read the same descriptors from the local GreptimeDB receiver, also set
`WOTEX_LAB_GREPTIME_QUERY_URL=http://127.0.0.1:<port>` and send the body to
`POST /durable/query`. Reads use the database named by
`WOTEX_LAB_GREPTIME_DATABASE`, or `public` without it, and the `workbench`
instance label that the exporter writes; the request cannot choose either.
Durable reads still need `WOTEX_LAB_PROMEX=1`, but with them the listener no
longer needs `WOTEX_LAB_METRICS_HISTORY=1`. Durable answers come
from fixed PromQL templates, so `avg` over gauges and steps that are not
whole seconds are refused, and `start_at` must be a whole multiple of
`step_ms` in Unix time. A receiver that refuses the template or answers
outside it gives 502; an unreachable receiver or a missing database gives
503. The local reader sends no credential.

For an operator-provisioned hosted receiver, set
`WOTEX_LAB_GREPTIME_QUERY_PROFILE=hosted`, set
`WOTEX_LAB_GREPTIME_QUERY_URL` to its exact HTTPS origin, such as
`https://metrics.example`, and provide `WOTEX_LAB_GREPTIME_QUERY_TOKEN`.
`WOTEX_LAB_GREPTIME_QUERY_CA_CERTFILE` may name a private CA. The query token
follows the same 43–128 character URL-safe rule and must differ from
`WOTEX_LAB_GREPTIME_TOKEN`, `WOTEX_LAB_OTLP_TOKEN`,
`WOTEX_LAB_GREPTIME_ADMIN_TOKEN`, `WOTEX_LAB_METRICS_TOKEN` and
`WOTEX_LAB_METRICS_QUERY_TOKEN`; startup is refused otherwise. Each read
re-resolves the host, refuses private or mixed DNS answers, pins one public
address and verifies the hostname through TLS.

### Remote operator transport

To scrape or query from another host, set `WOTEX_LAB_METRICS_TRANSPORT=remote`
for both listeners and provide:

- `WOTEX_LAB_METRICS_BIND`, the IP address to bind, such as `10.0.4.12`;
- `WOTEX_LAB_METRICS_TLS_CERTFILE` and `WOTEX_LAB_METRICS_TLS_KEYFILE`, the
  server certificate and key;
- `WOTEX_LAB_METRICS_TLS_CLIENT_CACERTFILE`, the CA that issues client
  certificates for your scrapers and operators;
- `WOTEX_LAB_METRICS_ALLOW`, up to 16 comma-separated CIDR ranges such as
  `10.0.4.0/24,2001:db8:4::/48`.

The listeners then accept only TLS 1.3 connections that present a client
certificate from that CA and originate inside a listed range, and still require
their Bearer tokens. Use SHA-256 or stronger certificate signatures; TLS 1.3
refuses SHA-1 chains. Forwarding headers are ignored, so place the listener
where the scraper connects to it directly. Issuing, rotating and revoking
certificates is operator work.

## Runtime configuration

Production requires `SECRET_KEY_BASE`. Optional variables are `PHX_HOST`,
`PORT`, `WOTEX_LAB_WORKBENCH_SESSION_TTL_MS`, `WOTEX_LAB_PROMEX`,
`WOTEX_LAB_METRICS_HISTORY`, `WOTEX_LAB_CONTROL_MUTATIONS` and `WOTEX_LAB_MAUDE`. A Maude
path is verified and supervised explicitly; no configured engine is reported
as unsupported, never as successful evidence.

The separately requested operator listeners also use `WOTEX_LAB_METRICS_PORT`
and `WOTEX_LAB_METRICS_TOKEN`, or `WOTEX_LAB_METRICS_QUERY_PORT` and
`WOTEX_LAB_METRICS_QUERY_TOKEN`, and durable reads use `WOTEX_LAB_GREPTIME_QUERY_URL`;
invalid or incomplete options refuse startup.

## OTLP spans and exception logs

Set `WOTEX_LAB_OTLP_URL=http://127.0.0.1:<port>/v1/otlp` to send Lab spans and
exception logs to a local GreptimeDB receiver, and optionally
`WOTEX_LAB_OTLP_DATABASE` to write them into a database provisioned with a
retention TTL. The exporter needs no PromEx or history activation. Each span
carries only the component, operation, outcome class, profile and, for
exceptions, the exception kind; Thing references, scenario identifiers,
results and exception reasons are never exported. The exporter buffers at
most 512 records per signal, sends one request at a time every five seconds and
drops records instead of retrying, so treat these signals as diagnostics.

For an authenticated hosted receiver, set `WOTEX_LAB_OTLP_PROFILE=hosted`,
`WOTEX_LAB_OTLP_URL` to its exact HTTPS base URL, such as
`https://traces.example/v1/otlp`, `WOTEX_LAB_OTLP_AUDIENCE` to that URL's
origin and `WOTEX_LAB_OTLP_TOKEN` to a 43–128 character URL-safe Bearer token.
`WOTEX_LAB_OTLP_CA_CERTFILE` may name a private CA. The token must differ from
`WOTEX_LAB_GREPTIME_QUERY_TOKEN`, `WOTEX_LAB_GREPTIME_ADMIN_TOKEN`,
`WOTEX_LAB_METRICS_TOKEN` and `WOTEX_LAB_METRICS_QUERY_TOKEN`; startup is
refused otherwise. Each export
re-resolves the host, refuses private or mixed DNS answers, pins one public
address and verifies the hostname through TLS.

## Control API mutations

The `/api/v1` control API always serves the catalogue reads and the
bearer-bound `readEvidence`, `readRun` and `queryMetrics` operations.
`queryMetrics` (`POST /api/v1/metrics/query`) takes the same JSON query
descriptor as the operator query listener and answers from the session room's
own history, with a one-hour range, 2,000 points and a one-second deadline. `startRun`, `cancelRun`
and `approveDecision` answer 403 `mutations_disabled` until the operator sets
`WOTEX_LAB_CONTROL_MUTATIONS=1`, which starts the host's rate and concurrency
limiter with 30 admissions per session per minute, one mutation in flight per
session and eight across the host.

Each mutation needs the session bearer, an `Idempotency-Key`, a JSON body of
at most 4,096 bytes with `deadline_ms` from 1 to 30,000, and either no `Origin`
header or the endpoint's own origin. The session room executes a key once and
replays the retained outcome for an identical retry with
`Idempotent-Replayed: true`. An approval must repeat the granted decision's
identifier, Thing, Action, input, proposal digest, state revision and expiry;
the room policy then rechecks freshness and dispatches the simulated Action at
most once. The full contract is in
[WLB.07](../../../../docs/packages/wotex-lab/specs/WLB.07-cookbooks-and-machine-interfaces.md#http-control-mutations).

## OCI release source

`Dockerfile` builds the released Workbench dependency cohort from Hex and then
runs its release as uid/gid 65532 on an exact multi-architecture base-image
digest. The public `/healthz` endpoint reads only required-process liveness and
does not create a session; the image health check reaches it over loopback with
OTP itself. `/tmp` and `/var/lib/wotex-lab` are the only declared ephemeral
write locations. A hardened local run is:

```sh
docker run --rm --pull never --read-only --tmpfs /tmp:rw,noexec,nosuid,size=64m \
  --tmpfs /var/lib/wotex-lab:rw,noexec,nosuid,size=64m \
  --memory 512m --cpus 1 --pids-limit 256 -p 127.0.0.1:4000:4000 \
  --cap-drop ALL --security-opt no-new-privileges \
  -e SECRET_KEY_BASE -e PHX_HOST=localhost wotex-lab-workbench:candidate
```

`elixir ../../bin/check_oci_source.exs` is the offline source-shape gate.
`WOTEX_LAB_OCI_CHECK=1` additionally asks Docker to validate the build graph;
it resolves image metadata and may populate the local builder cache, but does
not execute the image build. The default build requires the WoTEx packages
named in `mix.lock` in the selected Hex repository. A local candidate build
can instead explicitly admit those archives and compatible documentation
renderer archives through a disposable local registry in the build stage;
that does not establish public Hex or image adoption.

The explicit Elixir runtime gate accepts an already built local image ID
(`sha256:` followed by 64 lowercase hexadecimal digits), rather than a tag.
From the repository root, set `WOTEX_LAB_OCI_IMAGE` to the exact ID returned by
`docker image inspect` and `WOTEX_LAB_OCI_OUTPUT` to a new absolute directory:

```sh
elixir packages/wotex-lab/bin/check_oci_runtime.exs \
  --image "$WOTEX_LAB_OCI_IMAGE" --output "$WOTEX_LAB_OCI_OUTPUT"
```

The gate never pulls an image. It inspects the effective user, read-only root,
tmpfs mounts, quotas, dropped capabilities, privilege policy and loopback port
binding before exercising health, docs/search, all application pages and local
assets, a numerical Run, dataset capture, explicit approval and replay refusal.
It revokes its sessions, checks clean shutdown without OOM and removes its
container and anonymous volumes on failure too. Logs, image identity and test
results go to the supplied directory. Ordinary checks run the offline source
gate; Docker runtime qualification remains explicitly selected.

All rooms and their child processes are session-owned and bounded. Reports are
limited to one MiB, previews to 100 rows and 32 columns, charts to 2,000 points
per series and eight series, request bodies and LiveView frames to 64 KiB, and
metrics to the configured fixed-size ring.
