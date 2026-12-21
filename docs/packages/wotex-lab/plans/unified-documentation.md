# Unified documentation implementation plan

This plan follows [WLB.12](../specs/WLB.12-unified-documentation.md) version
0.13.9. Its explicit cohort contains all twenty-one registered packages, each
extracted in isolation, the family documentation and the separate
`wotex-dot` governance source. HexDocs remains each package's reference.

Source implementation, current qualification and published adoption are
separate states. The Workbench uses DocShell 1.0.0 and Phoenix Assets 2.0.1
from its lock. Check the locked dependency graph under both docs and test.
Check the source lock digest and all twenty-three entries through
both fresh base installations without a documentation checkout.
For the archive check, preserve the digest of the root hosted manifest at
build time. Supply that independent pin when staging a fresh copy. The
generated fixture alone cannot prove full-corpus release adoption.
Use the published renderer for hosted and static tests and the local
Pagefind executable for indexing. Keep candidate-source checks separate.
Run the fixture journeys in each pinned browser engine. Confirm that
the return link retains its full contents at 600 pixels. Inject a
quarter-pixel displacement and require rejection in both directions.
For a hosted WebKit screenshot, identify the driver's empty stylesheet
and its exact policy rejection before checking for unexpected errors.
Check for duplicate titles across all routes, ignoring case. Verify
the title, language and direction of each rendered document. Include
a guide and module with the same name, a function and type with the
same name and arity, an Arabic guide and both failure states.
At 320 by 225 CSS pixels, move through excerpts taller than the
viewport in both directions. Check the actual title and field hit
areas. Before pressing an arrow key, check the selected title
after the initial search and after recovering from no matches.
Compare each option name with the visible title, source and excerpt.
With a screen reader, distinguish matching API names by module and
verify the count after the initial query and a correction.
Repeat with the index module unavailable. Verify that only the settled status is
announced. Closing and reopening search must preserve its current
query without a stale announcement.

With both modules enabled, alternate between 839 and 840 CSS
pixels while focused on a section, a theme option and the closed
menu. Check the visible destination in both directions. Move to
the brand link to rule out a stale return. Open the drawer with
Enter or Space and verify the spoken expansion, first link and
next link. Repeat with Tab immediately after opening.

Check the native navigation on the Workbench and static sites with
scripting disabled and with each reader module withheld separately.
Open the disclosure, follow its links by keyboard, reach the native
catalogues and check for inactive controls. Restore each module on
fresh navigation and verify the drawer and its focus return.

Vary the module search path between two source builds. Compare all
Storybook bytes through the manifests before adopting either artifact.

| Package | Source | Deliverable | Qualification |
| --- | --- | --- | --- |
| WLB-D01 | implemented | Closed twenty-three-source catalogue, pinned/rolling resolution and explicit membership | Catalogue and workspace-graph regressions reject omissions, unknown sources and malformed identities; WLB-V12-01/V12-02. |
| WLB-D02 | implemented | Isolated package and documentation-only extraction, immutable checkout and source admission | Actual collection extraction renews each locked source digest; WLB-V12-02/V12-03. Runtime dependency closures are unchanged. |
| WLB-D03 | implemented | Site taxonomy, qualified routes, cross-collection links, API-member projection and provenance | The expanded cohort has 2,977 unique routes at both bases. Every served route matches its file. See WLB-V12-04 and WLB-V12-05. |
| WLB-D04 | implemented | Pagefind index, canonical search records, seven facets, scope filters and machine documents | Real-index browser cases cover member search and all facets. Repeated bilingual builds and reordered filter fixtures exercise WLB-V12-04, WLB-V12-07 and WLB-V12-11. |
| WLB-D05 | implemented | Inert Workbench documentation routes and compact Lab reader | Live and static checks cover queries with no matches, unavailable index modules, recovery, narrow navigation by pointer, touch and keyboard and unchanged session counts. The published renderer still needs full Workbench release qualification for WLB-V12-06–V12-09/V12-13. |
| WLB-D06 | implemented | Shared root/subpath static export and manifested machine outputs | The [repeated build and archive checks](../provenance/reproduced-publication-2026-12.md) cover three identical release payloads, a fresh extraction and both base paths. See WLB-V12-05/V12-06/V12-09/V12-12. |
| WLB-D07 | partial | Browser, accessibility, visual, fallback and semantic parity acceptance | Fourteen fixture journeys cover keyboard and touch, lazy search, reflow, 400% zoom, theme, locale, missing pages and native navigation. Long code and Mermaid sources retain their exact text with and without JavaScript. Three Chromium cases passed on each of five publications. They compare the built-in route map, both readers at the domain root and the static reader under a repository prefix. The header checks measure both text directions at eleven widths and compare eighteen pairs of rendered viewports. The [published reader checks](../provenance/reader-comparison-2026-12.md) passed for 26 pages at two sizes on three root runs and one prefixed run. Root runs compared every pixel with the documented Copy button allowance. Moved controls, changed text, color, size and alpha counterexamples failed as required. Full visual and release qualification remain open. See WLB-V12-06–V12-10 and WLB-V12-13. |
| WLB-D08 | implemented | Lab-owned static Storybook and collision-free publication composition | Loopback checks cover the combined archive, the Storybook index and shared design identities at both base paths. See WLB-V12-13/V12-14. |
| WLB-D09 | implemented | Pinned release build, rolling resolver, preflight and fail-closed Pages workflow | Disposable repositories exercise the workflow script, both base paths, profile selection, branch agreement and a missed guide change. The workflow checks the assembled artifact before upload. The maintainer controls deployment. See WLB-V12-10/V12-11/V12-14. |
| WLB-D10 | implemented | Fresh archive/release consumers, inspection and provenance handoff | The combined static archive passed fresh extraction and loopback checks. Full Workbench release adoption remains open under WLB-V12-01–V12-14 and WLB-C14. |

## Implementation layout

```text
priv/documentation/cohort.json
lib/wotex/lab/docs/catalogue.ex
lib/wotex/lab/docs/checkout.ex
lib/wotex/lab/docs/source_tree.ex
lib/wotex/lab/docs/staging.ex
lib/wotex/lab/docs/collection_builder.ex
lib/wotex/lab/docs/cohort_builder.ex
lib/wotex/lab/docs/cohort_resolver.ex
lib/wotex/lab/docs/projector.ex
hosts/workbench/lib/mix/tasks/wotex_lab.docs.build.ex
hosts/workbench/lib/wotex_lab_workbench/documentation/
hosts/workbench/lib/wotex_lab_workbench_web/documentation_live.ex
hosts/workbench/test/wotex_lab_workbench/documentation_*_test.exs
hosts/workbench/test/wotex_lab_workbench_web/documentation_live_test.exs
hosts/workbench/test/e2e/documentation_test.exs
hosts/workbench/test/wotex_lab_workbench/documentation_pagefind_index_test.exs
hosts/workbench/test/wotex_lab_workbench/documentation_search_adapter_test.exs
hosts/workbench/test/e2e/documentation_publication_test.exs
hosts/workbench/test/support/documentation_browser.ex
hosts/workbench/test/support/publication_batches.ex
hosts/workbench/test/wotex_lab_workbench/publication_batches_test.exs
bin/check_workbench_archive.exs
```

DocShell owns extraction, the portable model, indexing and static export.
Phoenix Assets owns its shared renderers. Lab owns membership, source
admission, product composition and publication. At publication time the
Workbench orders Pagefind filter tables without rebuilding the search index.
`PublicationInventory` checks the v2 hosted manifest, the two search
copies, the catalogue and the declared route files before activation.
The publisher admits Storybook through its ordinary artifact checks.
Exercise both producers with altered files and check that the prior tree
survives every failed combination.

## Remaining qualification

1. Run the Workbench archive check with a pinned root release and
   `--browser`. Compare the extracted Workbench with the static publication
   before either experiment session starts. Independently serve the fresh
   static archive at each base path.
2. Check both widths of every route using the Workbench's
   `documentation_batch` cases. Use separate output directories and verified
   publication digests for the two base paths. Separately compare the
   full document height in Firefox across all three mounts in Light,
   Dark and Contrast. Check each complete set with
   `documentation_coverage`. Retain the exit status of every run.
3. Renew archive/release, SBOM, visual and accessibility receipts through their
   owning checks; preserve historical records until those checks succeed.
4. Hand the inspected artifacts and deployment preflight to the maintainer.
   Passing local checks neither deploys Pages nor establishes WCAG certification.

Generated HTML, indexes and site trees are build artifacts and stay outside Git.
