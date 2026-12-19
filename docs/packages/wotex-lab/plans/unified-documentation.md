# Unified documentation implementation plan

This plan follows [WLB.12](../specs/WLB.12-unified-documentation.md) version
0.9.6. Its explicit cohort contains all twenty-one registered packages, each
extracted in isolation, the family documentation and the separate
`wotex-dot` governance source. HexDocs remains each package's reference.

Source implementation, current qualification and published adoption are
separate states. The Workbench uses DocShell 1.0.0 and Phoenix Assets 2.0.1
from its lock. Check the locked dependency graph under both docs and test.
Use the published renderer for hosted and static tests and the local
Pagefind executable for indexing. Keep candidate-source checks separate.

| Package | Source | Deliverable | Qualification |
| --- | --- | --- | --- |
| WLB-D01 | implemented | Closed twenty-three-source catalogue, pinned/rolling resolution and explicit membership | Catalogue and workspace-graph regressions reject omissions, unknown sources and malformed identities; WLB-V12-01/V12-02. |
| WLB-D02 | implemented | Isolated package and documentation-only extraction, immutable checkout and source admission | Actual collection extraction renews each locked source digest; WLB-V12-02/V12-03. Runtime dependency closures are unchanged. |
| WLB-D03 | implemented | Site taxonomy, qualified routes, cross-collection links, API-member projection and provenance | Unit cases exercise the Streams transport routes. Repeat WLB-V12-04 and WLB-V12-05 for the expanded cohort. Combined publication remains separate. |
| WLB-D04 | implemented | Pagefind index, canonical search records, seven facets, scope filters and machine documents | Real-index browser cases cover member search and all facets. Repeated bilingual builds and reordered filter fixtures exercise WLB-V12-04, WLB-V12-07 and WLB-V12-11. |
| WLB-D05 | implemented | Inert Workbench documentation routes and compact Lab reader | Hosted/static reader checks cover search, navigation and no room allocation. The published renderer still needs full Workbench release qualification for WLB-V12-06–V12-09/V12-13. |
| WLB-D06 | implemented | Shared root/subpath static export and manifested machine outputs | The [combined site check](../provenance/combined-documentation-2026-12.md) served 2,953 pages at both root and repository-subpath bases. Combined archive adoption remains separate; WLB-V12-05/V12-06/V12-09/V12-12. |
| WLB-D07 | partial | Browser, accessibility, visual, fallback and semantic parity acceptance | Fourteen fixture journeys cover keyboard and touch, lazy search, reflow, 400% zoom, theme, locale, missing pages and native navigation. Long code and Mermaid sources retain their exact text with and without JavaScript. Three publication cases compare the built-in route map, both readers at the domain root and the static reader under a repository prefix. Full visual and release qualification remain open. See WLB-V12-06–V12-10 and WLB-V12-13. |
| WLB-D08 | implemented | Lab-owned static Storybook and collision-free publication composition | Loopback HTTP cases check index and asset separation at root and repository subpaths. Combined archive adoption remains separate; WLB-V12-13/V12-14. |
| WLB-D09 | implemented | Pinned release build, rolling resolver, preflight and fail-closed Pages workflow | Disposable repositories exercise the workflow script, both base paths, profile selection, branch agreement and a missed guide change. The workflow checks the assembled artifact before upload. The maintainer controls deployment. See WLB-V12-10/V12-11/V12-14. |
| WLB-D10 | implemented | Fresh archive/release consumers, inspection and provenance handoff | Historical receipts remain historical. The changed dependency cohort needs fresh full-host/static adoption; WLB-V12-01–V12-14 and WLB-C14. |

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
bin/check_workbench_archive.exs
```

DocShell owns extraction, the portable model, indexing and static export.
Phoenix Assets owns its shared renderers. Lab owns membership, source
admission, product composition and publication. At publication time the
Workbench orders Pagefind filter tables without rebuilding the search index.

## Remaining qualification

1. Qualify the combined twenty-three-source documentation and Storybook
   publication archive against the selected producer cohort.
2. Renew archive/release, SBOM, visual and accessibility receipts through their
   owning checks; preserve historical records until those checks succeed.
3. Hand the inspected artifacts and deployment preflight to the maintainer.
   Passing local checks neither deploys Pages nor establishes WCAG certification.

Generated HTML, indexes and site trees are build artifacts and stay outside Git.
