# WLB.12: Unified ecosystem documentation

Specification version: 0.15.1. Contract: accepted. Implementation status:
implemented. Evidence status: partial. Adoption status: reference_available.

Version 0.15.1 implements the shared outline in
`WotexLabWorkbench.Documentation.ApiMembers`. The module and member
vectors compare parsed prose and the generated pages at both mounts.
[Publication checks](../plans/unified-documentation.md#api-heading-order-for-wlb-d03-and-wlb-d07)
apply separately to each input revision.

Version 0.15.0 specifies [warning labels in API pages](#warning-labels-in-api-pages).
Apply the heading rule before generating page anchors, search entries
and the two reader views. The source packages retain their ExDoc syntax.

Version 0.14.1 implements the shared reader in the Workbench host.
`Documentation.Reader` selects the presentation fields for both
renderers. `Documentation.Index` owns the optional local table.
The [source checks](../plans/unified-documentation.md#reader-work-for-wlb-d05-and-wlb-d06)
and archive qualification have separate evidence.

Version 0.14.0 adds [bounded reuse of the built-in site](#reading-the-built-in-site)
and limits what each LiveView retains. WLB-S12-13 and WLB-V12-15 extend
the hosted and static reader checks. The existing 0.13.11 results cover
their original inputs. Only Chromium runs in CI. The additional engine
comparisons are optional local checks and never block deployment.

Version 0.13.11 makes wide tables reachable from the keyboard. While an
article table scrolls sideways, it takes one tab stop with a visible
focus outline and scrolls with the arrow keys. A table that fits takes
none. Recheck when the page or table changes size, but keep the tab stop
until a focused table loses focus. With scripting disabled, browsers
decide whether a scrolling table accepts focus.

Version 0.13.10 extends the publication pixel rule from Copy buttons
to every visible box with a four-pixel radius. Chromium can round these
corners differently on two loads of the same static page. Both readers
must now agree on the geometry and colors of every rounded box.

Version 0.13.9 keeps keyboard focus visible when the reader crosses
840 CSS pixels. When the rail closes, move focus from a hidden link
or appearance control to Browse documentation. On widening, return
to that control if the reader has stayed on the trigger. Otherwise
keep the new focus or follow the selected section into the header.

Announce expansion before moving focus to the first drawer link.
Allow 150 ms for the state change. A quick Tab must still reach
the second link. Cancel the move if the drawer closes, the reader
moves focus elsewhere or the page unmounts. Routes and search
results are unchanged.

Version 0.13.8 shares one documentation tree between native and
enhanced navigation. If scripting is disabled or either reader
module fails to load, offer a single Browse documentation disclosure
at every width. Keep the links to the API and package catalogues,
article, contents and source available. Leave out controls that need
a running handler, including the drawer toggle, appearance buttons,
interactive search trigger and catalogue filters. Use native links
and disclosure controls for keyboard navigation.

When both modules load, expose the same links in the wide rail or
compact drawer. Keep the current shortcuts and restore the trigger
on Escape. A missing search index after enhancement still uses the
separate unavailable-index message. No catalogue or route changes.

Version 0.13.7 keeps the first result title in view while the reader
edits the query, including the first match after an empty result.
Measure the title itself. A visible edge of a long excerpt does not
establish that the reader can see the title. Keep keyboard focus in
the query field.

Name each search option with its title, source and bounded excerpt
in reading order. Group the highlights into the same name. Describe
the first option with the current result count, so readers announcing
the selection can also report the size of the list. Keep the visible
status, search order, target links and live announcement timing intact.

Version 0.13.6 adds a separate Firefox comparison of full document
height across the Workbench reader and two static base paths.
Each run selects one appearance using the reader controls. Chromium
viewport checks and their pixel acceptance rules stay unchanged.

Version 0.13.5 gives each published page a distinct document title.
Put the article name first. Distinguish API members by kind and module,
module pages by kind and package guides by source. Omit a repeated
name when it differs only in case. Keep the visible heading unchanged.
Identify missing pages and unavailable documentation in the title.

Set the document language and direction in the initial response.
The root element and the reader must agree, including on an Arabic
page without JavaScript. Compare these values and the title with the
admitted page on both hosting paths.

Version 0.13.4 keeps the query and selected title visible while the
reader moves up and down the results. At 400% zoom an excerpt can be
taller than the viewport. Keep it scrollable and keep the title below
the header and focused field. Tab to the search scopes and back.
An empty query result and a failed search must leave the field and
message in view.

Update visible counts immediately. Announce the current status after
300 ms without a change. Repeated edits can replace the selected link
while retaining its id. Refresh the association with the field once
after editing settles. Keep Arrow keys and Enter immediate. Cancel
pending speech when the query changes or the reader closes search.
Reopening search must expose the current status. Run the same cases
on the hosted and static readers.

Version 0.13.3 reserves the entire return link, including the icon,
before shrinking search in the single-row header. Check both text
directions in the hosted and static readers. Reject a quarter-pixel
shift in the gap at 600 CSS pixels. Firefox reports fractional positions
as separate single-precision coordinates. Allow at most the header
width divided by 2²³ CSS pixels for their subtraction. Keep the exact
control dimensions, icon containment and pixel comparison rules.

Verify that the navigation toggle receives a trusted touch or mouse
event of the requested kind, including on hosts that report no touch
points. Check actual HTTP status for each missing-page navigation
and require no response for the intercepted Pagefind module. Chromium
also reports the blocked URL in the console.

WebKit's Playwright screenshot command inserts an empty `body {}` rule.
During each hosted reader capture, check that exact insertion, the
inline stylesheet policy violation and its console report on the
current page. The stylesheet must remain blocked. An application error
or a second unexpected report still fails the test.

Version 0.13.2 requires the reader to distinguish a completed search with
no matches from an unavailable index. In the live and static readers,
announce each status, clear the active destination and keep the query
focused. ArrowDown and Enter must not activate a stale destination.
Escape returns focus to the search button on the same page. A different
query can select a result after an empty search. If the index module
failed to load, verify recovery in a fresh document after restoring the
asset. Neither reader may allocate a Lab session.

At 375 and 600 CSS pixels, open API and Packages from the navigation
drawer with pointer and touch input. Check keyboard focus on the
destination heading. Back must restore the menu trigger and leave
search independently operable. Exercise the same widths in the
keyboard-only navigation check.

Version 0.13.1 excludes the producer's `NODE_PATH` from browser builds.
The CLI can use that path to resolve its own dependencies. Two builds
with the same inputs and different module search paths must still produce
the same files and manifest.

Version 0.13.0 adds an explicit full-site browser check. Keep the
landing-page, search and reference sample as an independent gate.

Version 0.12.1 includes the machine-readable source lock at the
documented default path in the Lab archive. In fresh Mix and
`Mix.install` consumers, load the twenty-three entries in declared
order and compare the file with the exact source digest. The
documentation checkout must remain unavailable. This check reads
no remote repository and does not qualify a built publication.

Version 0.12.0 extends the pinned publication browser check to the extracted
Workbench. At 320 and 1280 CSS pixels compare articles, links, navigation,
accessibility trees and rendered views across all source landing pages and
the reference sample. Check Pagefind over loopback. The server must report
zero sessions after the documentation tests. A fixture or a standalone
source run cannot satisfy this release check.

Version 0.11.0 admits a complete release publication to the disposable
Workbench archive check. Supply both the trusted absolute publication path
and the SHA-256 digest of its original `.wotex/hosted-site.json`. Check the
pin before interpreting the metadata, bind it to the static manifest and
current Lab design, then copy only the verified built-in inventory. A
rolling build, repository subpath, changed byte, extra hosted file or
symbolic link cannot substitute for the root release. The default fixture
and a pinned publication have separate evidence identities.

Version 0.10.0 checks the exact files presented for publication, including
the private copy of the search index and the hosted reader. Rebuild a
version 1 hosted manifest with the current producer before combining it
with a new site. Previously activated trees remain readable.

Version 0.9.9 preserves keyboard return across the 840-pixel navigation
breakpoint in both readers. Start with focus on API or Packages. After
Escape from search or Back from a catalogue, focus the same section
link in the wide header or the closed menu toggle in the narrow header.
Apply the layout visible at return time.

Version 0.9.8 defines pixel comparison for the sampled publication pages.
The eighteen themed fixture pairs retain exact PNG byte equality.

Version 0.9.7 requires every header target to fit inside the sticky
header in both text directions. Compare the rendered viewports of
the two readers in the same browser as well as their article semantics.

Version 0.9.6 binds the Pages build profile to the trigger. A rolling
build must use the configured default branch, including when requested
from another branch. Validate the assembled publication in Chromium
before the workflow retains an artifact.

Version 0.9.5 requires repeatable search and Storybook assets. Two release
builds with the same source cohort, tools, Storybook source or artifact,
generation ID, timestamp and publication options must produce the same
file contents and combined digest. The Workbench disables Storybook's
optional `project.json` report because it includes the local build time
and installation metadata. The story index and the manifest stay required.

Version 0.9.4 adds browser acceptance against a complete publication and
bounds how many times the index builder can reserve a temporary directory.
Compare the built-in site and the combined manifest before reading the
selected pages. Check each landing page on its own merits, including
the source content that a small generated fixture omits.

Version 0.9.3 requires code and diagram source to reflow in both readers
while preserving the source text, including indentation and line breaks.
Test long, unbroken identifiers at 320 and 1280 CSS pixels with JavaScript
enabled and disabled.

Version 0.9.2 requires the hosted and static readers to preserve focus
through inline search, navigation and catalogue history. Their search
results expose one selectable target per link. The local browser suite
checks keyboard and touch interaction, accessible names and automated
accessibility rules on both surfaces.

Version 0.9.1 tests the combined reader and Storybook over loopback HTTP
at both supported bases. Verify the bytes of each index and two distinct
assets with the same relative name. Reject accidental paths outside their
mounts and redirects that hide a missing route. The release lock includes
the Streams packet reader and the Routines conditional-path contract.

Version 0.9.0 selects published Phoenix Assets 2.0.1 with DocShell 1.0.0.
The Workbench and documentation workflow must resolve the checked-in lock
without a renderer checkout or a dependency unlock. A missing renderer must
fail the hosted and static reader tests. Source overrides remain available
for explicit development comparisons.

Version 0.8.0 admits Streams under `/transports/streams/`. Its package and
documentation roots must be present in the release lock. A catalogue that
omits Streams fails validation before resolution.

Version 0.7.3 aligns hosted and static reading layouts. The browser test
in `hosts/workbench/test/e2e/documentation_test.exs` checks the column, sidebar,
keyboard focus and reflow in both readers. That version still required a renderer candidate.

Version 0.7.2 records the live catalogue as a development-only route in the
Workbench Phoenix host. The public static Storybook and documentation artifact
remain independent of that route, so publication behavior and adoption claims
do not change.

The documentation cohort pins published DocShell 1.0.0 across the family
build dependencies, isolated collector and Workbench. Producer and consumer
locks move together; no override hides a mixed 0.5/1.0 cohort. Navigation
contains only member id, title, anchor and kind references. The module corpus
retains member prose and signatures, and Lab derives its API pages from that
corpus. The public extraction/projection regression checks both sides of this
handoff. Existing document identities, routes, Action authority and optional
artifact-capability selection are unchanged. Historical collection and renderer
evidence is not transferred to the new dependency cohort.

The documentation browser acceptance suite lives in Elixir under
`hosts/workbench/test/e2e/documentation_test.exs`. The hosted and static readers
consume the same backend-built fixture, served on isolated loopback listeners.
The suite covers lazy real-index queries, all seven facets, scope controls,
keyboard search, 320-pixel reflow, 400% zoom, themes, reduced motion, RTL,
not-found behavior and native navigation without JavaScript. Context routing
refuses external requests, and browser exceptions and unexpected console errors
fail acceptance. Run the browser suite with the published dependencies
and the Workbench Pagefind executable. The fixture establishes local reader
behavior. Full publication and release archive qualification are separate.

The pinned Pagefind adapter allocates a temporary directory using a
per-VM counter. Two concurrent VMs can choose the same name. Only a bare
`:eexist` before indexing permits another attempt, up to four allocations
in all. Each uses the same records, options and version check. Leave the
occupied directory intact. Propagate the final collision and every other
error, including any indexer failure or timeout, without replaying indexing.

The separate `hosts/workbench/test/e2e/documentation_publication_test.exs`
suite takes a built artifact with its hosted site and search files. Run it
with the `documentation_publication` tag explicitly included. A missing
manifest or source, a profile mismatch, an altered route or page digest,
or a different design-system contract must fail the run.

For each declared source, check its landing page once at each of 320 and
1280 CSS pixels. Include one module member, one specification and one
evidence page. Run the accessibility checks on every sampled page and on
actual search results. The domain-root build must match the Workbench on
article text, headings, links, navigation, article accessibility tree
and the visible viewport.
The repository-subpath build exercises static routes under the configured
prefix. Both must load Pagefind only on demand and leave the room count
unchanged. These samples supplement the full route inventory and fixture
journeys. Keep physical assistive technology and release installation as
separate evidence.

For full-site browser evidence, independently verify the combined publication
digest before selecting a trusted extraction. Sort distinct routes by their
UTF-8 bytes and divide them into consecutive batches of at most 64. Use the
same reader, viewport, accessibility and offline assertions as the sample
at both widths for every page. Select Chromium's
[CPU rasterizer](https://github.com/chromium/chromium/blob/main/gpu/config/gpu_switches.cc)
for both readers throughout a publication run. Require zero eager Pagefind requests and an
unchanged session count. Each successful width records its complete ordered
route list, batch index and count, cohort and publication digest in a fresh
file. Reject missing, extra, reused or changed results. Require successful
test exits for every batch and check the whole set against the original
inventory. Repeat separately for a repository prefix. These checks cover
the rendered viewport and document semantics.

For an optional local full-height comparison, select the two independently
verified extractions of the same cohort, one at the domain root and
one below the repository prefix. In
`hosts/workbench/test/e2e/documentation_height_test.exs`, pair every
route and page identity after removing the prefix. Check the content
digest for the selected base path. Use the same Firefox process and
900-pixel viewport height for each group of three views. Select Light,
Dark or Contrast on each origin and verify the selection after each
navigation. Cover both widths and all routes for each appearance.

Wait for fonts and two paint frames. Check the document height before
and after capture, reject horizontal overflow and capture the entire
vertical extent from the top in adjacent strips of at most 4,096 CSS
pixels. At device scale one, require the expected PNG dimensions and
identical SHA-256 digests of the PNG bytes from all three views.
Apply no pixel tolerance. Require the same offline and session checks
as for the viewport. Keep a separate result directory per appearance.
Bind the batch records to both publication digests, the cohort, browser,
appearance, width and ordered root routes. A viewport result cannot
satisfy this check.

This comparison covers the painted document at its initial scroll
position. Test scrollable controls, keyboard interaction, assistive
technology and design references separately. Hosted adoption requires
deployment evidence.

## Implemented source and evidence boundary

The Workbench pins its own Pagefind 1.5.2 build tool. A documentation build
without an explicit builder or legacy renderer-source option uses the local
Workbench executable. Fixture tests and artifact builders use that same pinned
executable instead of requiring an upstream checkout's `node_modules` tree.
The builder is not a release runtime dependency. This source change does not
renew historical publication, browser, accessibility or archive evidence.

The compact reader composes public Phoenix Assets components within one
Lab-owned shell for hosted and static output. It uses Lab semantic theme
tokens, a 48-pixel header, the supplied unboxed logo, 28-pixel desktop header
controls and four-pixel corners. At 840 pixels and above the 264-pixel
navigation column uses 32-pixel rows. At narrower widths it becomes a drawer.
The article and inline search share a centered column up to 45 rem wide.
Below 1120 pixels the outline moves into the article. The query field and
narrow phone header controls are 36 pixels high. Search focus uses the
shared inset line. A single breadcrumb must not echo the page heading.

Keep all header links, buttons, labels and icons inside a single row.
Below 600 CSS pixels the menu, search and return targets each occupy
36 pixels square. From 600 through 839 pixels keep the menu at 28 pixels
square and let the search control shrink. Maintain the declared gap
between search and return in either direction. Check both readers at
320, 599, 600, 640, 768, 769, 839, 840, 1119, 1120 and 1280 pixels.

At 320 and 1280 pixels compare the visible PNG bytes of the article,
the right-to-left guide and the missing page. Select Light, Dark and
Contrast using each reader's controls. Restore focus, wait for fonts
and compare both surfaces in the same browser at the same viewport.
Each theme must produce a distinct image for the same page and size.
For each sampled publication page at the domain root, compare article
content, the article accessibility tree, the geometry of every visible
rounded box and the entire viewport at both widths. An exact image match passes
immediately. Otherwise transfer the PNGs in bounded parts and compare
decoded pixels of equal-sized images. A failed transfer fails the check.
Test message lengths that previously failed in the browser transport
with equal pixels and with a changed pixel.
In Chromium at device scale one, equivalent antialiased edges may differ
by one code value per RGB channel inside the four 4-by-4 corner squares
of the same visible box with a four-pixel radius. A box with fractional
bounds includes the pixels it partly covers. Require identical bounds,
radius, border and background colors for all rounded boxes in both
readers. Other radii receive no allowance. Reject every alpha change
and any other pixel difference. At a repository
prefix, check the static reader alone because Workbench mounts at
`/docs/`. Matching images do not constitute design approval.

Guides, API and package
search scopes use the existing tag facet; each projected document receives
exactly one namespaced `scope:` tag. Each of the seven supported search facets remains
available when the admitted corpus supplies values. Surrounding
navigation stays usable while search is open. Static output hashes the same
reader CSS, tokens, browser adapter and icon assets used by hosted pages.
API and package catalogues are derived from admitted search records and use
flat, filterable lists. Source titles appear once and retain their original
heading anchors. Pagefind-backed hosted and static pages keep the search
corpus in the generated index instead of embedding it into every page.
Hosted search files use a namespace derived from the complete index digest
map. Changed indexes therefore get distinct URLs; stable renderer and reader
asset URLs require revalidation. This prevents a reader from mixing cached
metadata from one index generation with files from another.
The built reader and its not-found state preserve the host's workbench return
route; static pages use the host root as their return destination.

The build assembly also projects documented module members from the admitted
collection metadata into individual API pages. Module indexes link to those
pages by member kind, name and arity. Each page retains the extracted signatures,
Markdown, `since` and deprecation text, source path and collection revision.
The shared parser, anchor/link resolver, search index and renderer process these
pages just like other admitted documents. The global navigation remains at the
module level; search includes the member pages. This is a Lab-owned content
projection before site construction, not another API renderer.

The projection admits functions, macros, callbacks, macro callbacks, types and
opaque types. Hidden modules and members with hidden, absent or blank public
prose do not produce member pages. Older collection schemas do not distinguish
hidden from absent member prose; both are excluded rather than inferred. Site
metadata records included and excluded member counts. Original collection
digests stay unchanged; generated pages have their own content digests.
There is no runtime source scan, module loading or documentation build.
The shared search records also retain each member's bare name alongside its
name/arity title as source-derived query terms. Both readers and
`search-records.json` consume that same corpus; punctuation in a signature must
not prevent a query for its bare name from finding the member page.

The compact reader uses the inline presentation in
`PhoenixAssets.DocShell.Components`. The
[2.0.1 release](https://hex.pm/packages/phoenix_assets/2.0.1)
admits DocShell 1.0 and ships the browser assets and the static renderer.
The earlier 1.2.1 archive lacked that presentation and its dependency
requirement excluded DocShell 1.0. The historical 0.3.2 evidence below
remains scoped to its original inputs. The [Workbench checks](../provenance/workbench-validation-2026-12.md)
record archive and publication results for the search revision and
separate browser and screen-reader results for the later navigation
changes. The [revised reader checks](../provenance/revised-reader-2026-12.md)
repeat the installed and full-corpus checks through version 0.13.11 in
both publication profiles. The evidence manifest still describes its
original inputs, so the evidence status stays partial.

Lab now owns the validated source catalogue, isolated checkout and staging
rules, release and rolling cohort resolution, collection admission and the
single route/taxonomy projector. The Workbench builds that model with the
pinned DocShell and Phoenix Assets contracts, serves inert LiveView routes and
the same generated Pagefind tree, and exports the same page model as a static
site. The combined publication stage admits separately manifested DocShell and
Storybook trees only after link, asset, collision and design-contract checks.
The release task accepts an explicit local source for every admitted repository;
its offline mode refuses an incomplete set before checkout, so a distribution
build cannot silently replace a missing input with network access.

The historical 0.3.2 unit, LiveView, publication, archive and real-Chromium cohorts covered
the declared source types, exact digests, route projection, all Pagefind
filters, live/static parity, keyboard use, 320-pixel reflow, 400% zoom, themes,
high contrast, reduced motion, left-to-right and right-to-left locales,
JavaScript-disabled fallbacks, 404 behavior and blocked network access. The
clone-free release gate builds DocShell and Phoenix Assets candidate archives,
resolves them through a local Hex registry, embeds the generated site and
search tree, removes Git from the release environment and reads both from the
release.

That evidence was complete for its local source and candidate-artifact cohort. It is not a
successful GitHub Pages deployment, a public-site availability claim or a WCAG
certification. Those adoption checks remain in the qualification runbook and
never authorize a repository visibility change.

## Purpose

Wotex Lab owns one documentation catalogue for the complete Wotex ecosystem.
The Workbench serves it as public LiveView pages, and the documentation build
exports the same corpus and presentation as a static site. Package Markdown,
module documentation, Livebooks, specifications, and machine-readable API
descriptions remain authoritative where they are maintained: package sources
under `packages/<name>/`, specifications, plans, decisions and provenance under
`docs/packages/<name>/`, family documents under `docs/`, and project governance
in `wotex-dot`.

The aggregate is generated. Maintainers do not copy source documents into Lab,
rewrite the same guide for a second site, or maintain navigation separately in
the LiveView and static outputs.

This contract consumes DocShell's DSH.01 portable-site contract and Phoenix
Assets' PHA.01 LiveView/static renderer contract. Lab owns Wotex source
membership, taxonomy, branding, theme, product components, optional islands,
public routes, release profiles, domain composition and deployment evidence.

## Source cohort

The catalogue has an explicit allowlist of sources taken from one commit of
this repository, plus the separate `wotex-dot` source. A directory under
`packages/` or a name beginning with `wotex` does not grant membership.

| Area | Source |
| --- | --- |
| Core model | `wotex` |
| Runtime | `wotex-runtime` |
| Binding templates | `wotex-binding-http`, `wotex-binding-mqtt` |
| Protocol bindings | `wotex-modbus`, `wotex-coap`, `wotex-bacnet`, `wotex-opcua`, `wotex-ble`, `wotex-matter`, `wotex-thread` |
| Discovery and exchange | `wotex-directory`, `wotex-continuum` |
| Profiles and routines | `wotex-profiles`, `wotex-routines` |
| Generic transport and coordinator | `wotex-streams`, `wotex-udp`, `wotex-zigbee` |
| Numerical computing | `wotex-nx` |
| Conformance | `wotex-conformance` |
| Laboratory | `wotex-lab` |
| Family documentation | `docs/` outside `docs/packages/`: the root index `docs/README.md`, architecture and guides |
| Project governance | `wotex-dot` |

The accepted membership contains twenty-one registered packages plus the
family documentation and project governance sources. Streams uses the same
DocShell 1.0 build dependency and isolated extraction as the other packages.
The twenty-three-source lock records the collection digests for a single
repository revision and the independently pinned governance source.
Catalogue validation also returns structured errors for malformed source
records or revision types and rejects credential-bearing URLs.

Every row except the last two names a package under `packages/`.
`packages/wotex-lab/priv/documentation/cohort.json` describes each member with
source ID, title, repository URL and path, source kind, Hex package name when
present, documentation roots, default branch for the rolling profile, exact
revision and tree digest for a pinned profile, license, build command, and
expected DocShell artifact digest. A package's documentation roots are its
directory `packages/<name>/` and `docs/packages/<name>/` (`specs/`, `plans/`,
`decisions/`, `provenance/` and package-level documents); its tree digest
covers those paths at the recorded revision. Unknown keys and sources fail
validation.

The family documentation tree and `wotex-dot` are documentation-only sources.
They have no Mix application and are collected through the same Markdown
extractor with an empty module set.

## Source generation

Each lane initializes a fresh Git repository and fetches the exact admitted
40-character revision without configuring remotes, fetching tags or recursing
into submodules. Mutable or malformed revisions and credential-bearing source
URLs fail before Git runs. Missing commits fail during fetch and remove only
the newly allocated checkout. Explicit local transport overrides preserve the
selected revision and the caller's repository configuration.

Each package is extracted in an isolated work directory with its own lock and
toolchain lane. A package runs `mix doc_shell.build --no-start` in
`packages/<name>/` against its compiled documentation chunks and its
allowlisted document roots. A documentation-only source runs the DocShell build
API from the collector without starting an application.

Every package declares DocShell as a build-only dependency for its `dev`,
`test` and `docs` environments and supplies a site-ready collection identity.
`collection.json` binds the exact repository revision and the source's tree
digest, repository-relative sources, extracted module documentation and
artifact content digest. The central builder does not inject code or
configuration into a package or a source checkout.

The collector never adds the protocol packages as production dependencies of
`wotex_lab` or the Workbench. It does not load all applications into one BEAM
instance. This prevents documentation generation from selecting a combined
runtime dependency closure that none of the libraries supports.

An extracted collection includes:

- public module and member documentation;
- the package `README.md`, allowlisted package-level documents and family
  guides;
- `docs/packages/<name>/specs/`, `decisions/` and `plans/`;
- public provenance and standards notes under `docs/packages/<name>/provenance/`;
- runnable `.livemd` notebooks;
- generated OpenAPI or other admitted interface documents; and
- release notes as history content, outside the primary task-oriented
  navigation.

Local task state, credentials, build output, dependencies, private notes,
machine paths, and files outside the allowlist never enter a collection.
`docs/tasks/local/` is excluded before parsing and remains excluded from every
manifest and package.

Every source document retains source ID, exact repository revision,
repository-relative path, content digest, license, and an immutable source
URL. An edit link targets the configured editable branch only when the page
profile permits it; source identity still names the exact rendered revision.

## Build profiles and freshness

The documentation builder supports two profiles:

1. `release` reads exact revisions and digests committed in the cohort file.
   The resulting built-in documentation is coherent with that Lab release.
2. `rolling` resolves the configured default-branch heads of this repository
   and `wotex-dot` once at the start of an automated build, records those
   immutable revisions, checks out exactly those revisions, and writes the
   resolved cohort into the site manifest. It never reads a moving branch after
   resolution.

A default-branch push that changes a cohort source triggers the rolling build.
A scheduled reconciliation catches missed triggers and changes to `wotex-dot`.
A pull request checks the pinned release profile. A manual build defaults
to release and may explicitly select rolling. For a rolling run, resolve
the default branch at checkout, verify that its local head matches the
checkout and record the checked-out commit as the generation ID. Never
relabel another branch as the default. Reject an unknown trigger or
profile before building.

The build job must run the complete publication browser suite against the
same directory it will upload. Failure stops the upload. A successful
check grants no deployment authority.

Pages settings and any deployment credential are operator-managed repository
configuration. They are not stored in source. If a source cannot be resolved,
extracted, validated, or rendered, publication stops and the last complete site
remains deployed.

“Current” means the exact cohort disclosed by the site, not an unrecorded mix
of package states or branch heads. The site exposes cohort digest, generation time, source
revision, and profile. A rolling site reports when a later known build failed;
it does not silently label the retained cohort as newly generated.

## Information architecture

The primary navigation is task and concept oriented:

```text
Start
Concepts
Core Thing Description
Runtime
Bindings
  HTTP
  MQTT
Protocols
  Modbus
  CoAP
  BACnet
  OPC UA
  Bluetooth LE
  Matter
  Thread
Discovery and exchange
Numerical computing
Conformance
Lab and workbench
API reference
Specifications and evidence
Project and contribution
```

Package and source names remain visible as provenance and search filters.
They do not form one unrelated top-level documentation site per package. Each protocol section
places its overview, addressing, WoT Form mapping, lifecycle, structured
errors, examples, interoperability profile, API reference, specifications, and
evidence in a consistent order.

Navigation rules live in one Lab projector. A source page can supply title,
description, ordering, tags, status, locale, audience, sidebar label, and
visibility metadata. It cannot place another package or source into the
cohort or override an unrelated section.

## Routes and links

The Workbench serves public inert routes below `/docs`. They allocate no Lab
room, start no experiment, perform no protocol I/O, and require no LLM,
GreptimeDB, broker, or device.

Canonical route families are:

```text
/docs/start/
/docs/concepts/<page>/
/docs/runtime/<page>/
/docs/profiles/<page>/
/docs/routines/<page>/
/docs/transports/udp/<page>/
/docs/bindings/<binding>/<page>/
/docs/protocols/<protocol>/<page>/
/docs/discovery/<page>/
/docs/numerical/<page>/
/docs/conformance/<page>/
/docs/lab/<page>/
/docs/api/<package>/<module>/
/docs/api/<package>/<module>/<member-kind>/<member-name>-<arity>/
/docs/specifications/<package>/<spec>/
/docs/evidence/<package>/<record>/
/docs/project/<page>/
```

The static exporter supports both a domain root and a GitHub Pages repository
subpath from the same route model. Internal repository-relative links are
resolved to canonical aggregate routes when their target belongs to the
cohort. Unknown local targets, anchors, and assets fail the build. External
standards links remain external and identify their source revision where the
owning specification requires it.

Member names retain ASCII letters, digits, underscores and periods. Other UTF-8
bytes use a reversible `-hh-` hexadecimal escape, including the hyphen itself.
Kind and arity therefore distinguish overloads and names such as `read` and
`read?` without relying on a lossy title slug. Member pages link back to their
own module. Relative links are resolved against the original module source;
derived member pages cannot replace a source document in that lookup.

Assembly admits at most 2,048 members per module, 32 signatures per member,
262,144 bytes of member prose and signatures, and 4,194,304 such bytes per
module. Names are valid UTF-8 of 1–255 bytes; arity is an integer from 0 to 255.
Malformed metadata, duplicate public kind/name/arity identities and oversized
input fail the build before publication. Content is never silently truncated.

Legacy package documentation URLs may redirect to canonical aggregate routes
only through an explicit, tested redirect map. HexDocs remains each package's
automatically published reference and fallback, and `docs/README.md` remains
the in-repository index; Wotex READMEs use the aggregate site as their primary
documentation link when the public site is available.

## LiveView and static presentation

The Workbench consumes `PhoenixAssets.DocShell` components. Lab provides theme
tokens, product composition, logo/title slots, section taxonomy, source links,
and routes. It does not fork the AST, API reference, search, navigation, code,
diagram, or content directive renderers.

The Phoenix Assets renderer carries only renderer-scoped controls and CSS.
Lab wraps it with the Wotex design contract and owns every product-level
component, theme and Storybook fixture. Renderer internals remain in Phoenix
Assets; Workbench semantics and branding do not move there.

The static build invokes the same HEEx components through
`PhoenixAssets.DocShell.StaticRenderer`. The LiveView may add transport
attributes, but both outputs share the same DocShell site/page values, CSS,
browser entry, assets, route graph, search corpus, visible content, headings,
links, and accessible names.

The LiveView route may mount a registered Svelte island for an interaction that
benefits from local client state. The island follows WLB.11's Lab-owned
single-owner DOM, bounded prop/event, revision, resynchronization, fallback and
teardown rules.
Article text, navigation, search fallback, source provenance and ordinary links
do not depend on an island or LiveSocket. The static export includes no enabled
server-backed control and requires no endpoint, WebSocket or Node process.

The default documentation shell includes keyboard search, hierarchical and
collapsible navigation, breadcrumbs, table of contents, previous/next flow,
source and edit links, last-updated/source-revision context, version/status
badges, light/dark/system themes, code copy and highlighting, Mermaid diagrams,
OpenAPI reference, locale and direction support, and useful no-JavaScript
fallbacks.

The visual quality target is a modern technical documentation product:
carefully measured typography, restrained semantic color, consistent vertical
rhythm, responsive navigation, stable code/table overflow, clear current-page
state, and empty/error/404 pages that preserve navigation and search. It does
not reproduce another project's brand or require an external font, icon, CSS,
script, analytics, or search service.

### Warning labels in API pages

[ExDoc admonitions](https://ex-doc.hexdocs.pm/#admonition-blocks)
use level-three or level-four headings at the start of a block quote.
The shared reader places a module or member title at level one.
Readers navigating by heading need a label to follow the surrounding
section without skipping a level.

When projecting module and public member prose, recognize a top-level
block quote whose first child is an `h3` or `h4` with the class `warning`,
`error`, `info`, `tip` or `neutral`. If the label skips a level, set it
one level below the preceding top-level section heading. Begin at the
page title and keep consecutive quotes in the same section. Leave
other headings, deeper content and ordinary quotations as written.

Preserve the title text, inline markup, attributes, heading order,
anchor targets, links, member signatures and input collection digests.
Derive the shared outline from the adjusted heading before the table
of contents, search and either renderer consume it. Affected generated
pages can have new content digests. Correct skipped headings in authored
guides at their source. Keep the heading-order check active on every
published route.

### Reading the built-in site

The Workbench may keep one immutable index of its local Pagefind site.
The host supervisor owns its lifetime. Only the owner can populate it.
Publish it to readers only after validating the source, preparing the
shared navigation, catalogues and filters and indexing the pages and
redirects. Release it when the owner stops. It stores no user, session,
return path, query or experiment data. It requires no sweep, file watcher,
network service or operator setting.

On each mount, prefer the explicitly configured site. For a file, check
that it is regular and at most 256 MiB, then read and check the actual
size. Only an exact byte match admits an indexed answer. A path, revision,
timestamp, size or digest field alone is insufficient. Read all parts
from one generation. If it disappears or differs, decode the bytes from
that read with the same safe decoder and validation used on a cold load.
Never serve an earlier file in place of a missing, invalid, oversized or
symlinked file. A missing route on a valid site retains its navigation
and search. An unavailable site uses the unavailable view.

Use the same 256 MiB ceiling for the declared expanded size of a
compressed term considered for indexing and for the table storage
reported by the runtime. These are separate admission checks. They do
not measure total process or binary memory. A site outside this optional
index budget keeps the ordinary load path. A site with embedded search
keeps its records and needs no index. Absence of an index must never
prevent Workbench startup or operation.

Keep the selected page and the fields needed for presentation on the
socket. Omit other pages, route maps, Pagefind records and build-time
asset digests. Leave the complete site, validation of search assets,
explicit redirect priority, route limits and the public lookup results
unchanged. Both renderers must preserve navigation order, anchors,
catalogue links, search facets, fallback text and accessible names.

## Design-system publication

The documentation build also publishes the Wotex Lab Svelte Storybook at
`/design-system/` unless the host selects a separate origin. This is the public
static component catalogue for the primitives, islands and reporting
components used by the Workbench. It imports the production Svelte modules,
CSS and fixed story fixtures from Lab.

The Storybook build and DocShell site are separate manifested trees combined by
one publication step. Their routes and assets cannot collide. The deployment
records the Wotex Lab host/npm versions, token digest, component registry
digest, story fixture digest and Storybook output digest. A failed
catalogue build leaves the preceding complete documentation publication in
place.

Storybook mock transports demonstrate component presentation and failure
states. They do not claim LiveView authorization, persistence, reconnect or
effect execution. The Workbench's development-only Phoenix Storybook route may
provide real LiveView examples. It is not part of the static Pages artifact,
and the public docs remain complete when it is absent.

## Search and machine interfaces

One search corpus covers guide pages, headings, module/member documentation,
specifications, decisions, evidence summaries, notebooks, and API operations.
Results can be filtered by package or source, section, document kind,
protocol, version, locale, status, and audience. The browser performs ordinary
search without a server or account.

The Wotex public and built-in profiles select Phoenix Assets' pinned Pagefind
adapter. It produces section-level, chunked static indexes and loads them on
first search use. The Workbench serves the same generated Pagefind directory as
the static site, so LiveView does not introduce a separate server-side ranking
algorithm. `search-records.json` retains the canonical DocShell records for
machine consumers and parity checks.

Pagefind 1.5.2 can emit the same filter names and values in different
orders. Before publishing, verify every builder asset against its digest.
Order the filter tables by name and the entries in each table by label,
using UTF-8 bytes. Move each label with its original list of page numbers.
Keep the fragment and term indexes, sort fields and properties unchanged.

The Workbench derives the new filter and language metadata filenames from
the locale and the SHA-256 of their compressed bytes. It updates references
in the metadata and the entry file, then computes the final asset digests.
Unsupported versions, duplicate keys, missing or unreferenced tables and
unreadable index structures stop the build. Both readers consume the same
result. This rule applies only to the pinned builder's local output.

The static tree also contains:

- `site-manifest.json` with routes, files, digests, renderer and cohort;
- `search-records.json` and the manifested Pagefind directory;
- `sitemap.xml` and `robots.txt`;
- `llms.txt` as a concise route/source index;
- `llms-full.txt` as the bounded public textual corpus; and
- Lab's existing graph representations linked from the relevant evidence page.

These files are generated from the same accepted pages. A separate hand-edited
machine corpus is forbidden.

## Publication

Before activation, check both producers in a private staging directory.
The DocShell manifest lists each static file once with a size and digest.
Each page and redirect must resolve to its own declared output under the
selected base. Reject dot segments in the base and ambiguous JSON keys.
Admit only the declared files, the manifests, the hosted site and catalogue,
and the exact search copies derived from the static search digests.

The producer writes `wotex-built-in-documentation/v2` to
`.wotex/hosted-site.json`. It binds the reader and catalogue bytes,
the canonical static manifest digest and the Lab design contract to
the same generation, profile and cohort. Check the bytes before writing
them to the new tree, without evaluating the hosted site. A second
producer cannot supply a different design contract. Verify Storybook's
index count, file count, source revision format, local assets, byte
budgets and output digest on both sides of the copy. A stale input or
failed copy must leave the preceding publication in place. These checks
establish consistency within the trusted build, without authenticating
a producer or authorizing a deployment.

The public output is an ordinary static directory. The reference deployment is
GitHub Pages through a custom Actions workflow because public repositories can
use Pages without a hosting charge. The build and deploy jobs are separate.
Pull requests build and retain the artifact without deploying. Only the
configured default branch can deploy.

Actions use immutable revisions. The build job has read-only repository
permissions and no Pages write permission. The deployment job receives only
the validated static artifact and the minimum `pages: write` and
`id-token: write` permissions. Publication creates no source commit and does
not use a generated branch as the documentation source.

Custom-domain and repository-visibility settings remain manual maintainer
actions. The implementation and tests must work at the default GitHub Pages URL
without either change.

## Accessibility, performance and offline behavior

The documentation surface targets WCAG 2.2 AA with semantic landmarks, skip
navigation, visible focus, keyboard operation, labelled dialogs and controls,
focus restoration, contrast, reduced motion, reflow, zoom, locale language and
direction, text status, and code/diagram fallbacks. Automated checks support
review and do not claim certification.

A keyboard shortcut into inline search preserves its origin. Closing
search returns to that visible control. A narrow drawer moves focus to
its first section link, releases focus on Escape and closes before search
can cover its links. Entering a catalogue focuses its heading. On Escape
from search or Back to the unanchored article, follow the initiating
section link across layout changes. Focus the header link if visible,
or the menu toggle when the link is in the closed drawer. Preserve
native navigation to other anchors.

The inline result list keeps Phoenix Assets' selected id and destination
on one option per link. The combobox owns keyboard focus, Arrow keys
change its active descendant, and Enter or a tap opens that destination.
Give complementary landmarks distinct accessible names. Check the
article, both catalogues, results, open filters, narrow drawer, RTL page
and missing page using the development-only axe-core 4.13.0 rules.
Do not ship the checker as a reader dependency. These fixture tests do
not establish assistive technology or whole-site acceptance.

Code blocks and Mermaid source must stay readable without pointer input,
including before diagram rendering or syntax highlighting. Wrap long
lines within the available column. Keep the text used for selection,
copying and enhancement unchanged. Check the actual dimensions of the
blocks as well as the document width. A fitting page can still hide text
inside an overflowing block.

The normal article path loads no Mermaid or API request code until the page
needs it. Search loads on first use. CSS, browser core, search, highlighting,
Mermaid, and API assets have separate compressed and uncompressed budgets.
Pages render their complete article and navigation before enhancement.

A downloaded static artifact works from a local HTTP server with network access
blocked. The built-in Workbench route works with the same source corpus after
the release is disconnected from GitHub. Runtime never fetches repository
content or documentation dependencies.

## Requirement catalogue

| ID | Requirement |
| --- | --- |
| WLB-S12-01 | Maintain one explicit allowlist and taxonomy for every Wotex package, the family documentation tree and the documentation-only project source. |
| WLB-S12-02 | Require each package to expose a site-ready DocShell build and generate every corpus in isolation without adding protocol packages to Lab's production dependency graph. |
| WLB-S12-03 | Bind every page and site generation to exact source revisions, tree/content digests, package versions, paths, and licenses. |
| WLB-S12-04 | Generate one validated navigation, route, link, search, machine-interface, and provenance model for the whole cohort. |
| WLB-S12-05 | Serve public inert `/docs` LiveView routes without allocating Lab runtime state or requiring optional operational services. |
| WLB-S12-06 | Export the same site/page model through the shared Phoenix Assets HEEx renderer as a complete static site. |
| WLB-S12-07 | Provide the specified modern documentation capabilities, responsive behavior, accessibility target, and no-JavaScript fallbacks. |
| WLB-S12-08 | Support pinned release and automatically resolved rolling profiles without publishing a partial or undisclosed cohort. |
| WLB-S12-09 | Build and validate a provider-neutral static artifact and a fail-closed GitHub Pages workflow with no paid service dependency. Remote deployment follows the WLB.08 qualification runbook. |
| WLB-S12-10 | Keep source documents authoritative where they are maintained and reject copied, private, unallowlisted, unresolved, or stale aggregate inputs. |
| WLB-S12-11 | Apply one Lab-owned design-system contract to Workbench, LiveView docs, static docs and Storybook, with Svelte islands confined to explicit progressive-enhancement boundaries. |
| WLB-S12-12 | Build the production Svelte component catalogue as a separately manifested static Storybook while keeping live-only examples in an optional isolated Phoenix host. |
| WLB-S12-13 | Share only a complete, byte-matched built-in index. Preserve direct reads and keep unrelated content out of LiveView state. |
| WLB-S12-14 | Project API admonition labels under their surrounding section before deriving the shared outline, anchors and search entries. |

## Executable vectors

| ID | Evidence |
| --- | --- |
| WLB-V12-01 | The catalogue includes every source in the accepted cohort exactly once and rejects a glob-discovered or unknown source, including an unlisted directory under `packages/`. |
| WLB-V12-02 | Every package, the family documentation tree and `wotex-dot` emit a valid isolated DocShell collection with exact revision/tree/artifact digests. |
| WLB-V12-03 | A dependency conflict between two packages does not affect collection because their builds use separate work directories and BEAM instances. |
| WLB-V12-04 | All admitted Markdown, modules, members, notebooks, specifications, decisions, provenance and APIs appear once or have an explicit exclusion. |
| WLB-V12-05 | Cross-package links (between `packages/` and `docs/`), anchors, assets, canonical routes, source links and edit links resolve at `/docs` and a configured Pages subpath. |
| WLB-V12-06 | LiveView and static pages share cohort/page digests, visible text, navigation, headings, links, search records and accessible names. |
| WLB-V12-07 | The shared Pagefind index finds fixed guide, module member, protocol, specification, evidence, notebook and API-operation queries, applies every declared filter, and lazy-loads index chunks in both hosts. |
| WLB-V12-08 | Browser tests cover keyboard search/navigation, mobile/desktop layouts, 400% zoom, themes, reduced motion, left-to-right/right-to-left, JavaScript disabled and 404 behavior. |
| WLB-V12-09 | Static output has no remote runtime asset or hosted-service call, obeys bundle budgets, and works with network blocked. |
| WLB-V12-10 | A failed source, extraction, validation, render, link, accessibility, asset-budget or deployment preflight leaves the prior published artifact intact. |
| WLB-V12-11 | The release profile reproduces its payload from the committed cohort; the rolling profile records one resolved immutable cohort and detects a missed trigger by reconciliation. |
| WLB-V12-12 | A fresh Workbench release serves built-in docs with Git unavailable and no source checkout; a fresh static archive serves from a local HTTP server. |
| WLB-V12-13 | Workbench, LiveView docs, static docs and Storybook report the same Lab token, CSS, component-registry and fixture digests; Phoenix Assets contains no product component catalogue. |
| WLB-V12-14 | The combined static artifact serves docs and `/design-system/` from a local HTTP server below root and repository subpaths, contains no route/asset collision or live socket URL, and retains the prior complete staged output when either build fails. |
| WLB-V12-15 | Compare cold, shared and static reader output. Change bytes without changing size, remove or damage the file, use a symlink, stop the owner during reads and replace the configured site. Check fallback, cleanup, redirects, absent routes, both search modes and per-socket state. |
| WLB-V12-16 | Check each label class and both accepted ranks under the page title and a section. Preserve adjacent labels, valid headings, nested content, links and ordinary quotations. Compare hosted and static outlines and run Chromium accessibility checks at both widths and both mounts. |

## Evidence boundary

WLB.12 is complete only after DSH.01 and PHA.01 artifact versions are
pinned and WLB-S12-01 through WLB-S12-14 have executable source or
candidate-artifact evidence. A local workspace build is source evidence. A Pages
workflow file is deployment-source evidence. A successful default-branch
deployment with a recorded artifact and URL is hosted adoption evidence under
the [qualification runbook](../plans/qualification.md); it does not decide
WLB.12 implementation status. None changes repository visibility or publishes a
package.
