# Wotex Lab completion contract

Plan version: 1.57.1. Package baseline: 0.1.0. Normative Lab owners:
[specification catalogue](../specs/catalogue.yaml).

## Software extensions

These additions use the existing work packages. Their acceptance is
independent of prior source and archive results and of C15–C16 design
review. Neither extension requires physical devices.

| Milestone | Work packages and order | Required acceptance |
| --- | --- | --- |
| M1 · [Multi-protocol room](../specs/WLB.13-multi-protocol-room.md) | C04 admits each route and isolates three clients. C06 binds fresh observations to a decision. C13 separates acknowledgement from readback. | WLB13-T1–T8. Compare traffic with Chromium state. Test independent TLS roots, changed identity, lost or conflicting feedback and cleanup. Keep the existing room inputs usable. |
| M7 · [External collector](../specs/WLB.14-external-collector.md) | C12 verifies one writer, samples and recovery with a local receiver. C13 offers separate dashboard compatibility checks. | WLB14-T1, T2, T4 and T5 cover delivery, gaps and isolation without dashboard software. T3 and the viewer part of T4 apply only to the optional browser profile. |

Use the [qualification runbook](qualification.md) for recording results.
The new browser cases run explicitly in Chromium only. They add no CI
matrix or deployment prerequisite. Hardware qualification is reserved
for M8.

## API heading order

Version 1.57.1 maps WLB-V12-16 to `documentation_api_members_test.exs`,
`documentation_build_test.exs` and the publication journeys. Check
the projected markup and the hosted heading and search records together.

Version 1.57.0 adds [WLB-S12-14](../specs/WLB.12-unified-documentation.md#warning-labels-in-api-pages)
to C14. First reproduce the skipped levels in a module, a member page
and a guide. Correct guide headings at their source. Project ExDoc
labels before the site builder computes heading anchors. Use WLB-V12-16
to compare link targets, section order and generated pages at both
prefixes. Bind the results to the tested inputs. CI continues to use
Chromium.

## Native chart scales

Version 1.56.1 maps these checks to `WotexLabWorkbench.Chart.Scale`,
`WotexLabWorkbench.Chart` and the Workbench chart component. Run
`chart_scale_test.exs` with `chart_contract_test.exs` and
`chart_preview_test.exs`. Exercise the chart in `analytics_test.exs`,
`layout_profiles_test.exs` and `run_pins_test.exs` in Chromium.
Keep hardware and design review outside this source check.

Version 1.56.0 extends WLB-C13 for WLB-S11-07 and WLB-V11-07.
Check line, area and point charts at both sizes. Exercise adjacent
integer and floating-point timestamps on either axis and both sides of
zero, the smallest positive float, a flat series, empty input and gaps.
Compare positions with exact differences. Check the axis labels, zero
baseline, original table values and truncation at the largest series
and point counts. Compare ordinary charts with the existing renderer.
Use Chromium for the Workbench journeys and keep C15 and C16 separate.

## Built-in reader

Version 1.55.1 maps WLB-C14 to the Workbench reader and index,
`documentation_index_test.exs` and `documentation_live_test.exs`.
Browser fixtures start the same optional owner after selecting their
artifact. Keep the release and adoption evidence separate.

Version 1.55.0 adds [WLB-S12-13](../specs/WLB.12-unified-documentation.md#reading-the-built-in-site)
to WLB-C14. Follow [WLB-D05 and WLB-D06](unified-documentation.md#reader-work-for-wlb-d05-and-wlb-d06).
Check direct and shared reads, changed and missing files, owner lifetime,
memory limits, site overrides and both search modes with WLB-V12-15.
Compare full publication and fixture behavior in Chromium. Keep the
additional browser engines outside CI and deployment.

## Named header credentials

Version 1.53.2 records the [WLB-C04 source checks](../provenance/consumer-seam-review.md#transport-and-test-service-review-on-2026-12-31)
and the [WLB-C10 extracted tests](../test-lanes.md#extracted-test-sources-and-mqtt-dependency-selection).
Renew each affected record after a change to the catalogue, contract
or executable inputs it covers.

Version 1.52.1 delivers WLB-C04 with [WLB04-T1–T3](../specs/WLB.04-runtime-and-network-adapters.md#https-header-api-keys).
It also covers [WLB04-T4](../specs/WLB.04-runtime-and-network-adapters.md#sse-owner-lifetime).
Test owner cleanup during and after a handshake. Check scheme selection
and lookup before testing the destination, header and redaction rules
on finite exchanges and streams.
Use a real TLS listener and separate audiences. Test a read, a rejected
handshake, an Event, loss, re-resolution and owner cleanup. Verify that
the base install needs no HTTP adapter. Compare short and maximum fields
with Benchee and renew the API surface and transport evidence after
running the owner suites. Keep hardware and product mappings private.

## Capability rehearsal

Version 1.49.1 clarifies manual control in
[WLB.15](../specs/WLB.15-capability-rehearsal.md). When the source of a
manual override is explicitly offline, wait for a replacement before
offering a new review. A stale report cannot begin a hold.
C03 validates and replays bounded samples first. Compare combined,
split and monitoring-only sources before testing a proposal. C06 checks
the independent feedback and peer trace. C13 supplies a session-scoped
view, keyboard operation and a clean reset. Run WLB15-T1–T5 and retain
the normal host, opt-in peer and benchmark results separately. The
examples add no sibling dependency, profile requirement or device access.

## Service ownership in extracted tests

Version 1.53.1 supplies [the WLB-C10 checks](../test-lanes.md#cleanup-after-a-test-process-exits).
The ordinary tests exercise admission and error handling. The broker
test stops a child VM and checks the surviving control fixture. Report
the extracted suite results separately for each source revision.

Version 1.53.0 extends WLB-C10 with [parent cleanup](../specs/WLB.08-distribution-and-compatibility.md#service-cleanup-in-the-extracted-tests).
First model the unselected path and a bounded engine query with scripted
replies. Test mismatched owners, ambiguous output, lost receipts and
failed cleanup. Confirm that availability uses the same pinned images
as startup and removal, including a cache without a local tag.
Then run a disposable broker through an interrupted
child and a concurrent control fixture. Check normal broker and database
teardown in the Git-free reference consumer. Renew transport evidence
against the changed fixtures. This adds no host service or CI lane.

## Extracted reference tests

Version 1.52.2 completes the extracted test harness under WLB-C10.
[The reference run](../test-lanes.md#extracted-test-sources-and-mqtt-dependency-selection)
exercised the archive-only dependency graph and the separate firmware
and advisory test inputs. Physical boot, publication and deployment
remain independent checks.

Version 1.51.3 adds the [test inputs](../test-lanes.md#extracted-test-sources-and-mqtt-dependency-selection)
to WLB-C10. Exercise the [reference consumer](../specs/WLB.08-distribution-and-compatibility.md)
from a clean source revision. Verify firmware helper changes affect the
digest. Check both dependency audit outcomes and inspect the script in
the disposable harness. Compare production and test dependency graphs
after installing the Workbench. A successful checkout test does not
replace an extracted test.

## Reference firmware and guest

Version 1.54.1 maps WLB-C10-F to `test/wotex/lab/nerves_board_test.exs`,
the guest, firmware and reference input suites and the
[optional command](qualification.md#run-a-board-runtime-on-a-virtual-platform).
The runtime helper belongs to the extracted test harness. No virtual
machine or firmware is required to run those ExUnit tests.

Version 1.54.0 adds [WLB-C10-F](../specs/WLB.08-distribution-and-compatibility.md#running-a-board-runtime-in-a-virtual-machine)
before M8. Bind the input digests first. Reuse the inspection and
smoke verifiers. Check CPU choice, running executable, read-only
storage and both records with synthetic inputs before exercising an
actual development archive. Include broken inputs, a silent peer,
wrong builds and failed cleanup. Run the existing host, inspection
and virtual-system tests separately. Keep every additional prerequisite
out of the ordinary build.

Version 1.51.1 maps WLB-C10-B to
`test/wotex/workspace/native_artifact/nerves_test.exs` at the root,
`test/wotex/lab/nerves_firmware_test.exs` in the package and
`bin/check_nerves_firmware.exs` on each actual image.

Version 1.51.0 adds offline firmware inspection to WLB-C10. Bind each
root artifact identity to the matching lock, target, toolchain,
template and production image. Verify four development archives.
Check embedded operating system and runtime independently. Refuse
ambiguous or mismatched identities and damaged images, exercise time
and size limits and confirm cleanup. Keep signing and device evidence
unrun.

Version 1.48.0 makes [Pi 5](../specs/WLB.08-distribution-and-compatibility.md)
the WLB-C10 reference. A Pi 4 is never a prerequisite. WLB-C07 updates
the [notebook](../specs/WLB.07-cookbooks-and-machine-interfaces.md) and
preserves the host-only record. Check these cases separately.

| Case | Expected observation |
| --- | --- |
| C10-A | With no target or archive, host tests run. Runtime overrides cannot change the compiled identity. Reject an unknown build target. |
| C10-B | Each firmware target selects its own exact system, ABI, template and lock. Match the root artifact inventory and the firmware metadata. Verify the archive and the root filesystem without applying it to media. Check the runtime even when the archive reports only `arm`. |
| C10-C | An isolated AArch64 guest reports two complete runs. Kill a stalled guest and reject wrong-target output. No result can qualify a board. |
| C10-D | The source bundle contains all required files. Distribution accepts one current or historical source name and rejects omission, repetition and ambiguity. |
| C10-E | M8 alone verifies the chosen board, installed firmware, offline boot, smoke, reconnect and cleanup. No board inherits another's result. |
| C10-F | Run the inspected Pi 5 runtime on an isolated virtual platform. Repeat independently for any selected compatibility build. Require a matching executable, two matching smoke records, an unchanged root filesystem, a confirmed exit and no board result. |

## Earlier contract revisions

Version 1.44.34 adds keyboard access to wide tables to WLB-C14. Check
the tab stop, outline and scrolling in both readers at 320 pixels, and
that a table that fits takes no tab stop.

Version 1.44.33 compares every visible rounded box in the WLB-C14
publication checks. Allow one RGB level only at matching four-pixel
corners. Reject changed geometry, other radii and larger differences.

Version 1.44.32 requires visible keyboard focus as WLB-C14
navigation moves between the header, rail and drawer. Verify
the spoken expansion and link order, including rapid Tab, on
the Workbench and static sites.

Version 1.44.31 requires the WLB-C14 reader to offer a single
navigation tree with working keyboard controls during either
module failure and with scripting disabled. Cover both mounts
and the 839/840-pixel boundary. Keep search index failures separate
from loss of the reader modules.

Version 1.44.30 requires the WLB-C14 reader to show the first
selected title before arrow-key navigation. At 400% zoom, verify
visibility after typing and after recovering from an empty search.
Check the spoken source and count when two modules define a member
with the same name and arity.

Version 1.44.29 checks WLB-C13 appearance selection with the static
Storybook toolbar. Verify keyboard focus and the actual canvas.
Exercise each story under the three explicit choices and both
system preferences.

Version 1.44.28 adds the WLB-C14 full-height Firefox check. Compare
the entire document across the built-in reader and both static base
paths at each width in three appearances. Keep these records separate
from the Chromium viewport and accessibility checks.

Version 1.44.27 checks WLB-C13 history deadlines with the store
unresponsive during snapshot retrieval or query admission. Verify
the visible and spoken timeout, query cleanup, cached pin data and
recovery without enabling automatic refresh.

Version 1.44.26 checks WLB-C13 pin state announcements. Distinguish
pending, applied, busy and unavailable results. Keep scheduled reads
silent. Test late replies, keyboard focus and the selected pin after
a manual refresh.

Version 1.44.25 checks WLB-C13 measurement queries, history and dataset
export. Verify the spoken result, sample counts, retained disclosures
and focus after a delayed reply, including navigation away from the
submitter. Reject stale or fabricated success messages.

Version 1.44.24 checks the WLB-C13 analysis form. Require the same
counts in speech and on screen, with explicit submission and focus
preservation across replies.

Version 1.44.23 checks WLB-C13 keyboard navigation between the
result and contextual views of one Run. Preserve command state and
the selected record throughout.

Version 1.44.22 exercises keyboard inspection, search and Thing
Description correction at 400% zoom under WLB-C13. Check the focus
target against the visible area of the panel.

Version 1.44.21 checks that WLB-C14 readers identify each page
with a distinct title and agree on the language and direction of
the document before scripts run.

Version 1.44.20 checks the WLB-C14 reader at 400% zoom. Exercise
long excerpts, keyboard movement, query changes and the visible and
spoken states for no matches and unavailable search in both readers.

Version 1.44.19 checks room status and keyboard focus after explicit
start and end commands. Cover a delayed reply, a refused profile,
duplicate commands, a stale room and a simulated peer. Check the
destination of the Run back link after the room ends.

Version 1.44.18 checks reduced motion on the board, live examples
and every published Storybook story. Compare the board menu title
and its background while changing appearance. Retain the settled
viewport comparisons and check focus and contrast after each change.

Version 1.44.17 separates the WLB-C10 smoke from physical boot.
Change the runtime target of a host build. Check that the input and
outcome still identify the host. A cross-compiled smoke identifies
`rpi4` but must also leave boot unrun. Both builds retain the thermal
proposal, the two loopback readings and the cleanup check.

Version 1.44.16 checks WLB.11 focus after pinning a result from the Run
panel, a composed metric query or an investigation. Confirm the pin
kind without including the Run record or query in the announcement.
Check that a rejected pin cannot announce success. Repeat the Run
capture with the canvas module blocked and with an invalid initial
snapshot. Verify the fallback pin list and focus on the board menu.

Version 1.44.15 checks WLB.11 pin controls with the keyboard. Resume,
pause and remove a restored metric. Verify removal of a captured Run.
Hold a manual refresh while focus moves to Data, wait for the next
board revision and check that focus stays there. The saved pin stays
paused and the room gains no Run.

Version 1.44.14 checks WLB.11 experiment links with unknown values,
unexpected keys and a list in place of a name. Verify the unavailable
state on reconnect, contrast in all three palettes at 320 CSS pixels,
the spoken choice prompt, keyboard recovery and unchanged room
ownership.

Version 1.44.13 checks WLB.11 menu placement and keyboard return
with a Thing inspector open. Exercise pointer activation, resize to
320 by 225 CSS pixels and restore the wide board. Verify the Thing
handler and subscription counts stay at zero.

Version 1.44.12 checks WLB.11 keyboard focus and the spoken outcome
for explicit Property reads. Keep one handler call per admitted read,
including repeated failures, and none for status delivery. Retain the
previous receipt on failure. Verify that a retry clears only its own
error and that the form respects later user focus.

Version 1.44.11 checks WLB.11 board search with a second edit during
the announcement delay. Check both kinds of empty results, the count
after clearing the query, focus and selection after Back and zero
Property or Run activity.

Version 1.44.10 checks WLB.11 Thing Description registration with
keyboard input. Verify the associated error, draft correction, focused
confirmation and unchanged focus after the user moves away. Confirm
that the new entry has no active transport or handler calls.

Version 1.44.9 verifies all five WLB.11 canvas previews at 320 and
1280 pixels. Keep the seeded graph complete, with no extra page
scrollbar or resize error when connections appear.

Version 1.44.8 checks WLB.12 header containment in both directions
across Chromium, Firefox and WebKit. Reject a shifted control, validate
trusted menu input, and verify the actual missing-page and blocked
search module responses in each engine.

Version 1.44.7 exercises WLB.11 in the locked Chromium, Firefox and
WebKit engines. Verify that a patch during measurement restores both
profile markers and that the next resize still works. Check keyboard
and touch focus on charts and tabs across layout boundaries.

Version 1.44.6 checks the WLB.11 Thing inspector, pending Run status
and invalid registration in the browser. Confirm that keyboard access
exposes the full Thing Description, long lines wrap without changing
the text, and status and error text use legible high-contrast colors.

Version 1.44.5 checks WLB-C14 at 320 and 1280 CSS pixels. Exercise
empty and unavailable searches in both readers, verify the status
and keyboard focus, and recover a working result without opening a room.
Check that navigation and search remain separate targets at 375 and
600 CSS pixels.

Version 1.44.4 checks WLB-C13 in the browser at phone, tablet and
desktop widths. Verify the served artwork against the selected source,
measure controls and compare full screenshots across theme changes.
These checks run independently of the private WLB-C15 and WLB-C16
handoff.

Version 1.44.3 checks WLB-C13 when a review ends. Verify the spoken
result, Run identifier and state after a missing reply. Test an approval,
a cancellation from either view and a decision made in another view.
Preserve the user's choice of another control and the single submission.

Version 1.44.2 checks WLB-C13 canvas directions against the actual
shortcuts before and after a disconnect. Verify that Delete preserves
the focused Thing or connection, the wiring revision and idle handlers.
Listen to the editor and menu instructions on the focused subject.
Exercise one Escape to leave the menu and one to clear selection.
Confirm focus stays on the subject and a second menu never opens.

Version 1.44.1 exercises WLB-C13 when a connection drops on the
experiment page. Preserve draft fields, selection, Sources and focus.
Keep Run unavailable before joining, while disconnected and during
submission. Lose one reply and verify one Run after reconnecting.

Version 1.44.0 checks WLB-C08 against the Workbench metric catalogue.
Project the query identifier and complete definition into OpenAPI and
TypeScript. Verify the generated declarations in an isolated installation
and run the typed consumer against a disposable loopback Workbench.
Compare the two rooms, reused keys, rejected late approval and final
Run counts. Keep external device and service profiles disabled.

Version 1.43.0 adds offline installation of the packed TypeScript
client to WLB-C10. Compare the public package files with the generated
projection, run all nine operations through the same import and verify
that malformed archives, changed bytes and extra packages fail the check.
Keep published adoption separate.

Version 1.42.5 checks WLB-C13 with a blocked session registry and
room supervisor. Observe one admission per event, a stable denial,
redacted diagnostics, caller loss and expiry during startup. Check
that queued revocation still takes effect, a late room is stopped
and a later explicit request can start a room.

Version 1.42.4 requires explicit removal of the formal notebook's
Maude pool under WLB-C09. Exercise the exact registered pool with a
checked-out worker, a refused removal, a second pool and an unrelated
session port. Compare both configured and engine-free notebook outcomes.
The notebook runner must reclaim no processes or handlers.

Version 1.42.3 checks WLB-C13 experiment drafts, selected Run details,
tensor previews, exact record disclosure, filtered measurements and the
session report. Check focus, units, digests and the room revision across
all five task widths and back.

Version 1.42.2 checks Storybook output in WLB-C14 with different
module search paths. Require equal manifests and verify the inventory
on adoption. Include the manager and its accessibility addon.

Version 1.42.1 checks the complete development catalogue as part
of WLB-C13. Audit both live pages at narrow and wide viewport widths.
Open and dismiss the compact sidebar by keyboard, follow a story link
and check live navigation. Open it by touch, cross to a persistent
sidebar and back, and confirm the active region after each change.

Version 1.42.0 adds Action review to the WLB-C13 shared catalogue
checks. Verify the generated example order and digests before visiting
both surfaces. Exercise keyboard and touch, reduced motion, all four
themes and the full round trip across content widths. Match the rendered
semantics and current local state at each step. Audit the entire example
inside each catalogue. Keep surrounding manager and physical assistive
technology results distinct.

Version 1.41.1 checks interrupted review replies under WLB-C13.
Keep approval and cancellation distinct while their outcomes are unknown.
Only an authoritative reply or a fresh room snapshot can end the wait.

Version 1.41.0 requires WLB-C13 to reject delayed review commands across
room replacement, even when both rooms assign the same local identifiers.
Exercise competing submissions, other sessions, other views, reconnects
and decision retirement.

Version 1.40.0 adds three installed Workbench checks to WLB-C10 when
the operator supplies Maude. Keep engine absence, positive model results
and counterexamples distinct in the reference record.

Version 1.39.0 extends WLB-C14 to every generated route at both browser
widths. Check the original output digest, distinct route partition and
coverage of both widths for the same publication. Keep the WLB-C10
release sample and its browser inputs independently identified.

Version 1.38.0 requires WLB-C10 to distinguish checkout tests from
the Git-free Lab and Workbench suites. Resolve exact local and locked
public archives, build the frozen frontend offline and recheck the
hosted worker inside the extracted consumer. Require all three native
receipts, including the two large-file tests. Exercise combined output
overflow, the fixed regular-file bounds, repeated or inconsistent
summaries, termination and cleanup. Keep the historical source index.

Version 1.37.4 joins WLB-C10 and WLB-C14 at the default catalogue
path. Verify the pinned source lock through both base installations
without the documentation tree. Reject any other documentation payload.

Version 1.37.3 exercises WLB-C14 against the same extracted Workbench as
WLB-C10 and WLB-C13. Use the complete pinned publication. Compare both
readers, confirm lazy index access and check the release session count
before starting the Workbench journeys.

Version 1.37.2 connects WLB-C10 and WLB-C13 through the extracted Workbench.
Run the optional Chromium check against that release. Both sessions must
use only the selected loopback origin, preserve the server controls and
export the expected Run records. Verify that module failures exercise the
fallback. Require a clean launcher exit before accepting the result.

Version 1.37.1 extends WLB-C13 to cover reflow with a failed and a
successful Property read, a completed history query and a partially edited
analysis. Preserve the receipt, result and draft independently. Check
keyboard and reduced-motion touch input and trace query admission.

Version 1.37.0 binds WLB-C14 to the same full reader tested by WLB-C10.
Exercise the exact root release with an independent hosted-manifest pin.
Refuse partial selection, other profiles and bases, changed files, symlinks
and unlisted hosted inputs. Keep the fixture run separately identifiable.

Version 1.36.1 requires WLB-C10 to exercise the exact Workbench release
tar outside the checkout with bundled applications and runtime. Check the
reader and the exact search asset over loopback with zero active sessions.

Version 1.36.0 requires WLB-C14 to compare both producer manifests
against the staged publication. Exercise missing and changed page,
search, catalogue, hosted site and Storybook bytes. Reject unlisted files,
conflicting route identities, mismatched design contracts and ambiguous
manifests. Verify that every refusal preserves the preceding tree.

Version 1.35.0 requires WLB-C13 to exercise a pending Action in a
disconnected browser. Cross the 599/600 and 839/840 pixel boundaries
with keyboard and touch, check the exact decision and handler counts,
then rejoin and act once. Repeat with an expired decision, a cancellation
from another view and a page with JavaScript disabled.

Version 1.34.2 checks keyboard return in WLB-C14 after crossing from
839 to 840 pixels and back. In both readers verify focus on the visible
section link or closed menu toggle after dismissing search and after
using Back from a catalogue.

Version 1.34.1 repeats the WLB-C13 live and static task comparisons
with touch and reduced motion. Compare the selected controls, names,
payloads and event counts after every measured resize in both directions.

Version 1.34 extends WLB-C14 to the complete publication. Compare the
built-in and static route sets, content identities and design contract.
Exercise all source landing pages and selected reference pages in Chromium
with external requests blocked. Include the repository-subpath build.
Check that parallel index builds can recover from up to three directory
collisions and that a fourth returns the allocation error.

Version 1.33 checks long code and diagram sources in WLB-C14. Both readers
must preserve the exact text while reflowing each block in a narrow and a
wide column. Run the same cases without JavaScript so that a client hook
cannot mask an inaccessible fallback.

Version 1.32 checks the WLB-C13 task surfaces together. At a fixed viewport
of 1,440 pixels, move the live and static chart, grid and tabs between
599, 600, 839 and 840 pixels and back. Require matching fixture payloads,
keyboard outcomes, accessible controls and interaction counts. Verify
that the observer and island have separate lifetimes and that the static
story records only local mock events.

Version 1.31 extends WLB-C13 to disconnect during lazy loading, asynchronous
validation and rendering. Keep the last accepted view during a rejected
update and request one full snapshot. Exercise keyboard recovery on
a real board and all three live catalogue fixtures at the four profile
boundaries. Check the focused control, the new generation, the fallback
handoff and exact event counts. Moving focus away cancels recovery.

Version 1.30 extends WLB-C13 to keyboard and touch journeys across
599, 600, 839 and 840 pixel containers. Check the visible focus target,
accessible Action scope, connection draft, empty board, cancellation
and unchanged handler counts after each change. Exercise the reduced
motion preference in a coarse-pointer browser. Check the application
itself for accessibility violations during search, Thing inspection,
analysis and table navigation. Physical assistive technology and design
handoff remain separate qualifications.

Version 1.29 adds keyboard, touch and accessibility checks to WLB-C14.
Drive both surfaces with real browser keys. Check the focused element is
visible, compare role and name snapshots, and exercise opening and
dismissing search from an article, catalogue and narrow navigation.
Verify history restoration, active option identity and touch activation.
Run the same local axe-core rules on eight states of each reader. Keep
manual assistive technology and broader content review separate.

Version 1.28 checks the composed site through a local HTTP server.
Verify the documentation and Storybook indexes and asset trees under
both root and repository paths. A missing path must return 404.

Version 1.27 uses the locked renderer packages for distribution by default.
Verify byte-preserving staging, rejection of partial source pairs and the
scope of explicit replacements. Renew the production SBOM and release
evidence through the separate Workbench archive check.

Version 1.26 pins Phoenix Assets 2.0.1 and DocShell 1.0.0 in the Workbench.
Exercise the hosted and static reader with both published dependencies.
The documentation workflow must use that lock for the browser checks and
the site build.

Version 1.25 adds Streams to the closed documentation catalogue. Verify the
transport route, the locked collection and rejection of an omitted source.
Browser, publication and host adoption evidence remain separate.

Version 1.24 requires the Streams archive in the base artifact layout. Check
the complete twenty-five-artifact set and repeat without Streams. The latter
must fail before a candidate can be accepted.

For WLB-C16 open `Browse tasks` in the Lab file and compare the selected
width with `wotex/Review/index.html`. The workspace flows use disposable rooms.
Check a reading, a metric pin, all three experiment results, Action cancellation
and a missing run. In the reader, follow search to a function, clear an empty
result and check the API and package indexes. The sample corpus exercises the
reader templates. Full publication, archive adoption and
live device qualification remain separate. Use `Checks/Journey index.json`
to match a screen to its source route and native frame.

Version 1.22 moves identity and Workbench design acceptance to
[FigCraft files](brand-and-lab-design.md#figcraft-handoff). Check local
library updates on copies, preserve overrides and test recovery away from
the source directory. Earlier native reviews remain scoped to their captures.

The default Lab runs against simulated devices over real local transports.
Physical-device qualification is an optional deployment claim, not unfinished
Lab work. The [qualification runbook](qualification.md) separates that claim
from the [software simulator baseline](../labs/simulators.md). This
clarification changes no package API or existing acceptance obligation.

Version 1.20.2 records WLB.11's current native design reconciliation and
independent archive recovery. The corrected Actuator prototype and current
source handoff remain distinct from runtime tests. Final brand review and
complete native lifecycle, keyboard and responsive/theme acceptance remain
open under the design contract.

Version 1.21 folds the Phoenix Storybook development catalogue into the
Workbench Phoenix application. One endpoint, PubSub, session, seed artifact,
frontend gate and browser harness now own the application and live catalogue.
Phoenix Storybook remains a development/test host dependency and is absent
from production compilation, the router and the release dependency closure.
Static Storybook publication and the base library's Phoenix independence are
unchanged.

Version 1.11 requires the complete pnpm advisory audit and static Storybook build in the Workbench gate and
rendered light/dark accessibility scans in the Elixir browser suite. The
current Lab CI lane explicitly runs browser journeys and the Testcontainers
device suite. Production APIs, ordinary test startup and device authority are
unchanged. WLB.04 and WLB.11 own these checks.

Version 1.12 adds WLB.11's frontend structure and functional-style checks:
shared primitives/components with colocated stories, thin island adapters,
arrow functions and closure controllers, delegated events, consistent spacing
and alias-based `.ts` imports. The frontend gate enforces them through AST
checks with negative tests. Native design and artifact adoption obligations
are unchanged.

Version 1.13 strengthens that source contract with named template handlers,
primitive composition, bounded Svelte surfaces, transitive eager ordering and
spacing around types/imports/lifecycle groups. Actual-binary Biome plugin tests
and AST regressions run in the existing CI gate. The
[frontend standard](../frontend-standard.md) owns the exact files and narrow
constructor exemptions; UI behavior and the generated SDK API stay unchanged.

Version 1.13.1 aligns WLB.11 with the accepted inline-handler rule:
expression bodies are allowed; block bodies require named script handlers.
The frontend standard and executable gate retain the same distinction.

Version 1.14 adds explicit host-configured Modbus rooms and simulator-backed
Workbench browser acceptance under WLB.11. Endpoint leases, actual transport
receipts and Action approval remain server-owned.

Version 1.14.1 corrects the host clock anchor for Continuum observations,
results, deliveries and lifecycle timestamps. Policy expiry remains monotonic;
wire schemas and command authority are unchanged.

Version 1.15 requires static and Phoenix Storybook to consume byte-identical
island fixtures generated by the backend Mix task. Both outputs are checked;
the live host validates its own bounded artifact and renders its payload and
canonical digest without independent sample values.

Version 1.15.1 corrects CSS container ownership for embedded workbenches.
Browser boundary-pair regressions preserve empty state, connection drafts,
keyboard focus and pending Action scope independently of viewport width. The
complete task/state/Storybook and assistive-technology cohorts remain open.

Version 1.15.2 retains frontend gate modules and plugins in the Workbench
source archive and its input digest. WLB.08's shared archiver reads explicit
source paths for plain and gzip artifacts, independently of the caller's
working directory, and rejects symbolic input paths.

Version 1.15.3 gives Workbench and Phoenix Storybook separate frontend gate
input scopes. The Lab gate still checks both with the shared rules; extracted
Workbench frontend commands require no sibling checkout or rule exemption.

Version 1.16 adopts published DocShell 1.0.0 as one producer/consumer
documentation cohort. Member navigation carries references while module
artifacts retain prose and signatures for API pages. The accepted compact
reader still needs its separately published Phoenix Assets inline-search seam;
the renderer must also declare support for the 1.0 dependency. The DocShell
upgrade does not close renderer, archive or accessibility claims.

Version 1.16.1 moves hosted/static documentation browser acceptance into
Elixir and shares the existing backend fixture between its tests and the
archive builder. Source-candidate API compatibility, archive resolution and
published adoption remain separate qualification states.

Version 1.16.2 fetches exact documentation revisions into disposable detached
checkouts without configuring remotes. Invalid identities and credential-bearing
URLs fail before checkout; missing objects fail during fetch. Runtime routes,
source membership and Action authority are unchanged.

Version 1.17 admits Profiles, Routines, UDP and Zigbee to the complete
documentation target, bringing it to twenty package sources plus family and
governance documents. All four producers have the same build-only DocShell
dependency. The previous eighteen-source lock is historical until an executed
twenty-two-source build replaces it.

Version 1.17.1 replaces that historical lock with actual twenty-two-source
collection digests. The closed catalogue and taxonomy cover every registered
package, including distinct Profiles, Routines, UDP and Zigbee routes.
Malformed catalogue records fail with structured errors. The documentation
implementation plan now separates existing source from remaining qualification.

Version 1.18 requires the full twenty-package artifact cohort through one
shared builder/validator list and binds all twenty Hex archives into the
candidate source digest. The base distribution has twenty-four artifacts.
The renewed Workbench BOM records the sixty-four-component local candidate
closure; published packages, OCI execution and hosted adoption remain separate.

Version 1.19 replaced the remaining Node browser runners with Elixir journeys.
Those application and live catalogue suites now share the Workbench host and
run together in the current CI lane.
The catalogue applies selected themes and serves its pinned manager stylesheet
without the remote font import. Browser tests cover failed enhancement,
keyboard/reconnect behavior, chart/export boundaries and inert unavailable
engines. Seed ownership, production authority and historical evidence remain
unchanged; full design and artifact qualification remain separate.

Version 1.20 adds a tracked Elixir OCI runtime gate for an explicit local image
identity. It inspects effective restrictions and exercises the release, then
checks shutdown and removes owned resources. The ordinary package gate checks
source policy and input/policy regressions. Candidate archive/image execution
is separate from public distribution, deployment and other platform adoption.

Version 1.20.1 corrects Nerves firmware initialization and supplies its VM
startup template. The host cohort stays independent of the bootstrap archive;
source packaging and its digest retain the required release inputs. Source
firmware assembly/integrity does not establish trusted signing or physical boot.

## Delivery status

This table summarizes the existing work packages; the specification catalogue
remains authoritative. Executable test paths name coverage, not a claim that
every environment or historical artifact has been requalified.

| Scope | Built | Remaining acceptance |
| --- | --- | --- |
| C01–C06, C09 | Isolated Lab instances, runner, numerical lanes, Runtime/transport adapters, stores, smart-room decision flow and optional formal verification | See the catalogue for the verified cohort. Use the [transport lane](../test-lanes.md#https-keys-and-sse-receivers) for C04. |
| Software devices / C04 | HTTP/SSE thermostat, MQTT energy meter and independent Testcontainers Modbus controller; typed reads, writes, Action, bounds, reconnect/reset, exceptions, isolation and cleanup | The independent controller also backs the selectable WLB.11 Modbus room profile. It models register behavior rather than a thermal plant. Physical hardware is outside the default baseline. |
| C07, C08, C10–C12 | Evidence/containment, cookbooks/graph, artifact builders, compatibility inputs, metrics/history and optional investigations | Catalogue evidence remains partial; historical manifests do not establish new source/artifact or hosted adoption. Release/API decisions remain with the maintainer. |
| C13 | Backend-owned rooms, Things, experiments, metrics, pins, captures and evidence | The [Workbench checks](../provenance/workbench-validation-2026-12.md) record the browser matrix and bounded Orca journeys. Broader device and assistive-technology coverage remains separate. |
| C14 | Documentation collections, API member projection, search, hosted reader and static export | Local archives passed on the earlier reader. Repeat the archive and full route comparisons with the updated navigation. |
| C15–C16 | Earlier brand and Lab exports, recovered editable briefs, shared themes and linked local components | Check original artwork, file links, page states and native Play against the three private inputs named in the [design contract](brand-and-lab-design.md). Manual visual fine-tuning is deferred. |
| WLB.13 and WLB.14 | Independent peer routes, feedback fault checks, protected scrape listener and dashboard import exist | The external collector runs with a local receiver. The combined fault case also needs the simulated room. Dashboard import and rendering have separate opt-ins. |

The Workbench additionally requires backend-owned Mix seed definitions,
deterministic generated data checks and an empty initial browser with no
fabricated readings, Runs, pins or evidence (WLB-S11-17 and WLB-V11-17).
Session-telemetry exports retain complete bounded rows and bind their query,
source, interval, watermark and loss to the content identity, as specified by
WLB.10. Each retained capture has a session-scoped direct download independent
of the session-report ceiling. Presentation previews cannot substitute for an
exported capture.

This is a versioned implementation and acceptance baseline, not an execution
tracker. All work packages below belong to the accepted programme. Dependencies
express what evidence must exist before a claim can be accepted; they do not
defer or waive obligations. The catalogue records source implementation,
evidence and adoption separately; an unavailable publisher, hosted service,
runner or device cannot make implemented repository source partial or make
absent evidence pass. Changing an accepted obligation requires a new plan
version and compatibility explanation.

Version 1.1 adds concrete metrics/AI and native-workbench obligations (C12/C13),
including foundation design tokens, and strengthens transport/security seam
evidence. Existing package APIs and accepted WoT semantics do not change.
Reference host dependencies stay optional for library consumers. Sibling fixes
are package-owned changes; this contract does not promote their readiness.

Version 1.2 selects optional Explorer analysis and interactive chart lifecycle
acceptance under C03/C08/C10/C12/C13, following the
[interactive analytics decision](../decisions/0005-interactive-elixir-analytics.md).
It retains the independent numerical, dataframe and rendering layers, bounded
missing-aware previews, the passive first-tensor closure and every existing
acceptance gate. Archived packages and advisory conflicts are not waived.

Version 1.5 selected a shared design system and bounded Svelte islands inside
the LiveView Workbench. LiveView retains routes, authorization, canonical
state, evidence and effectful commands. The same production Svelte components
publish through static Storybook; HEEx fallbacks and Phoenix Storybook cover
no-JavaScript and real-transport behavior. Version 1.21 integrates that route
into Workbench. Version 1.7 corrects the original upstream ownership choice.

Version 1.6 records complete source implementation for C08, C10 and C11. The
contained reference runner, Mix and Mix.install archive consumers, local
artifact/static-documentation builders and compatibility-readiness inputs now
exist. Publication, hosted adoption, physical-device evidence and release/API
decisions remain qualification or maintainer states rather than source gaps.

Version 1.7 restores the product boundary for C13 and C14. Wotex Lab owns its
tokens, components, island protocol, fixtures and Storybook; Phoenix Assets
remains the generic asset and DocShell-renderer substrate.

Version 1.8 adds the missing WoTEx brand identity and Lab page/flow design
deliverables, C15 and C16. The [design contract](brand-and-lab-design.md)
defines their working files, source owners and acceptance. Initial editable drafts
are available; they do not change package APIs or satisfy complete native design,
prototype, final identity or recovery acceptance.

## Work packages

| ID | Prerequisites | Required deliverable | Acceptance |
| --- | --- | --- | --- |
| WLB-C01 | WLB.01 | Passive package, explicit isolated OTP instances, bounded role supervisors | Two live instances; malformed config, capacity, role crash, shutdown; public docs/types and package checks |
| WLB-C02 | WLB-C01; WLB.02 | Closed scenario data, explicit component activation, bounded runner and replay | Unknown capability rejected before startup; identical frontend inputs; concurrent runs, cancellation, late result, partial-start rollback, callback failure, cleanup |
| WLB-C03 | WLB.03; WNX.01 | Nx adoption suite, explicit converter/backend, windows, Serving, Axon training, evaluation and proposal policy | Every WLB.03 lane; deterministic fixtures, mask/quality/provenance, split leakage checks, backend tolerance, failure means no effect |
| WLB-C04 | WLB-C02; WRT.01–03; WBH.01–03; WBM.01–03 | Loopback, NoSec/StaticRef, HeaderKey, Req/SSE, EMQTT/broker and exposed Things | Real transport cases including WLB04-T1–T4, fresh credentials on reopen, owner isolation, limits and cleanup |
| WLB-C05 | WLB-C02; WTD.01; WCT.01–03 | Independent ETS/SQLite stores, explicit directory ports and Continuum channel | Both stores pass same contract suite via different algorithms; all public operations, concurrent conflict, expiry revision, interrupted transaction, envelope/compatibility/replay failures |
| WLB-C06 | WLB-C03–C05 | Canonical smart room and explicit decision/effect state | Discover/interact/observe/exchange/infer/decode/decide/dispatch; stale/duplicate/conflicting/revoked attempts cannot mutate state; WLB.05 complete |
| WLB-C07 | WLB-C02–C06; WCF.01 | Versioned evidence, independent target, telemetry, chaos and benchmarks | WLB.06 positive/negative outcomes, subprocess isolation, private local socket selection and cleanup, pinned artifacts, leak sentinels, calibrated performance cohorts |
| WLB-C08 | WLB-C02–C07; WLB-C09; WLB-C13 | All sixteen executable cookbooks and generated public graph/interfaces | WLB.07 rows run as notebooks and automated scenarios; IDs/callbacks/sources resolve; ownership retrieval corpus passes |
| WLB-C09 | WLB-C03; WLB-C06; WLB.09 | Explicit ex_maude profile, finite control model, bounded verification and counterexample replay | All formal-model cases, inconclusive vs exhaustion proof, no implicit binary install, two pools, timeout/crash/secret/injection tests; verification never dispatches |
| WLB-C10 | WLB-C07–C09; WLB.08 | Complete artifact builders, distribution checks and compatibility dossier | Archive/no-Git consumers, candidate Hex/Mix.install, OCI/npm/static/Nerves artifact checks, minimum/current and allowed-dependency cohorts, SBOM/license/security review; hosted and physical adoption use the qualification runbook |
| WLB-C11 | WLB-C10 | Explicit API compatibility report and readiness inputs | Every retained API/result/error/default and claim has evidence; incompatible changes have migration options; the maintainer's release or stable-API decision is qualification, not source implementation |
| WLB-C12 | WLB-C07; WLB.10 | PromEx metrics/panels, bounded ETS history, GreptimeDB bridge/query port and BeamLens skill | Protocol/store equality, retention, cardinality, loss/reset/clock cases, isolation, secret/prompt injection, cancellation and evidence-grounded AI queries |
| WLB-C13 | WLB-C03; WLB-C07; WLB-C12; WLB.11 | Neutral base theme and explicit Phoenix LiveView workbench with bounded Svelte islands | Lab-owned tokens/components, typed island transport, HEEx fallbacks, bounded enhanced charts, static Storybook, real LiveView catalogue, dashboard exports, no-LLM flow, lifecycle/keyboard/theme/reconnect/security browser suite and clone-free host artifact |
| WLB-C14 | WLB-C08; WLB-C10; WLB-C13; WLB.12; DSH.01; PHA.01 | Unified built-in and static ecosystem documentation | All allowlisted packages and documentation sources emit isolated corpora; routes/links/search resolve; LiveView/static semantics and Lab design-system digests match; docs and static Storybook compose collision-free; offline archive, browser/accessibility and fail-closed workflow-source vectors pass |
| WLB-C15 | WLB-C13; WLB.11 | Separate editable WoTEx brand identity file and asset handoff | Selected default/inverse artwork, approved rules, colours/type/voice/layout, destination artwork and exports, source/rights mapping, visual review and independent native archive restore; design contract complete |
| WLB-C16 | WLB-C13; WLB-C14; WLB-C15; WLB.11 | Editable Lab foundations, pages/states and goal-based FigCraft flows | All six page families and required task-container/theme states; source-aligned native components, adjacent briefs, real prototype connections, exercised hotspots including back/cancel/approval/expiry/reconnect, source comparison and independent native restore; design contract complete |

WLB-C01, descriptor/Nx example source and C13's base tokens form the foundation deliverable.
The catalogue records their status; prose or a source-only test cannot imply
C02–C16 completion. No placeholder module may claim to implement these items.

## Upstream closure map

Lab can expose failures and contribute independent consumer evidence. It cannot
declare another package's partial implementation finished. Native hardening,
exact schemas/errors, package release checks and API decisions stay in the
owning packages. The source index pins the inspected completion contract.

| Package | Lab evidence | Remaining owner obligations that still must be resolved |
| --- | --- | --- |
| wotex | C03/C08/C10 supply WTX-C03/C04 consumers/corpus | WTX-C01 requirement map; C02 malformed/native/resource/error behavior; C05 compatibility/release decision |
| Runtime | C02/C04/C06 supply RT-C02–C04 lifecycle/consumer cases | RT-C01 exact cell inventory; package-owned C02/C03 fixes; C05 release dossier; C06 API decision |
| HTTP | C04/C07/C10 supply WBH-C02–C04 lifecycle/security/artifact cases | WBH-C01 mappings; native C02/C03 fixes; C05/C06 release/stability |
| MQTT | C04/C07/C10 supply WBM-C02–C04 lifecycle/bounds/artifact cases | WBM-C01 seven-operation inventory; native C02/C03 fixes; C05/C06 release/stability |
| Directory | C05/C10 supply WTD-C01–C04 dual adapters/concurrency/archives | Reusable port suite accepted by Directory; C05 claim/cohort review; C06 archive hygiene |
| Continuum | C05/C06/C10 supply WCT-C04 consumer | WCT-C01 all kinds; C02 UTF-8/native/codec limits; C03 schema/constructor agreement; C05 supply chain |
| Conformance | C07/C10 supply WCF-C03/C04 external target and isolation | WCF-C01/C02 assertion/corpus work; C05 explicit Discovery exclusion decision; C06 runtime discrepancy/compatibility; C07 archive hygiene |
| Nx | C03/C06/C10 supply WNX-C03/C04 explicit units/backend consumer | WNX-C01 forged/error matrix; C02 integer/overflow/ties; C05 backend/runtime cohort; C06 archive hygiene |

In the final programme every referenced upstream obligation needs a package-owned
accepted evidence link or its already permitted explicit non-claim. Lab test
success alone is insufficient. For a newly found package defect, reproduce it
through public APIs, attach the exact source/artifact/input and failing outcome,
and route the fix to that spec owner. No private API shim or silent capability
reduction can conceal it. Authorized sibling repairs follow each owning
package's spec, regression-test and verification workflow.

## Independent acceptance

The gates in WLB.08 are independent: foundation, package contents, base archive
consumer, full-host Workbench archive, reference consumer, documentation
distribution, general distribution, public candidate, stable API.
Exercise the Workbench reference consumer without a formal engine. When
Maude is supplied, independently check the admitted binary, bounded model
results and session reports against the installed Workbench as well.
Record exact commands, source tree/lock/artifact/schema/model digests,
toolchains, resource envelope and claim dimensions. The source gates determine
implementation status. Hosted adoption, publication, physical hardware and
maintainer release/API decisions follow the
[qualification runbook](qualification.md). Missing external prerequisites do
not permit a fake pass, visibility change, publication, or a weaker clone-free
definition.

No local tracker, coordinator state, worker attempt or consumer filesystem path
belongs in a published package. Package allowlists exclude the root `docs/tasks/local/wotex-lab/`.
Unpublished source results are labeled source results. Hosted mutations are
disposable and explicit; physical device authorization is outside the baseline.

## Explicit exclusions

The complete Lab is not a WoT framework, production identity provider, universal
database adapter, second protocol implementation, model registry, unrestricted
agent execution platform, physical control safety certification or new W3C
profile. Discovery search/transport corpus expansion is excluded by the current
upstream completion baseline. Adapter extraction into separate packages is not
a deliverable: references remain here and replacement seams are documented.
These boundaries are final scope decisions, not deferred features.
