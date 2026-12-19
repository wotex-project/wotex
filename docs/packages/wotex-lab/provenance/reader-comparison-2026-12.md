# Comparing the published documentation readers

On 2026-12-19, the Workbench at `packages/wotex-lab/hosts/workbench`
built two local release-profile publications from
`bf1fad84142329c61aee4af768f622ce36619831`. The generation id was this
commit, with a fixed generation time of `2026-12-19T14:18:52Z`.
The [previously verified cohort](reproduced-publication-2026-12.md)
supplied the 21 package sources and family documentation at
`e79127c791297b19d8e453a22868ac71e2fbfc2f` and `wotex-dot` at
`e7780928f5e1a77507d1ea09b1b66ca8b03fe65f`. The two builds used
the release cohort digest
`sha256:8a30c47e1f6bbdd1cd81f6642e43a30c8e6a1b2a34a605939457d7ab1268e72a`.

| Static base | Publication output digest (SHA-256) |
| --- | --- |
| `/docs/` | `c6e00ff880a90e46ca88010d772870e14b63939217edaf82eca98e3ae2c0075a` |
| `/wotex/docs/` | `807bbde5d07eef40ea4259ef1f49ada8b339f51d412b1b78c60b0a6ca66915f5` |

For each publication, the loopback server returned the exact local bytes
at all 2,977 routes with HTTP 200. Verification checked the size and
digest of 9,519 documentation manifest entries, 6,409 search assets and
the design contract of the 73-story catalogue. All page ids agreed
after checking the local digest attributes, decoding search contracts
and normalizing URL prefixes. Literal paths inside the prose and code
examples stayed intact.

## Header and article checks

The test revision was `65fff71c16bf4c17b9fee596339be6f829251813`.
The package tree outside `hosts/workbench/test` matched the build
revision exactly. Tests used Playwright 1.64.1 with Chromium headless
shell 156.0.8078.4 on macOS arm64. They blocked service workers and
external requests.

- `test/e2e/documentation_test.exs` passed the four `reader_geometry`
  cases. The tests measured both readers and both text directions at
  eleven widths from 320 to 1,280 CSS pixels. All 18 fixture pairs
  matched byte for byte across three themes, two sizes and three pages.
  Negative controls included a one-pixel move, changed code, an alpha
  change and a color change outside the allowed corners.
- `test/e2e/documentation_publication_test.exs` passed all three
  cases on three runs at the domain root and once at the repository
  prefix. Each run checked 23 entry points and three reference pages
  at 320 and 1,280 CSS pixels, plus a real module search. Root runs
  compared hosted and static articles, navigation, accessibility trees,
  header geometry, Copy button positions and the entire viewport.
  Only the static reader mounts at the repository prefix.

An initial exact PNG check failed on the Modbus entry page. In a separate
diagnostic run, two of 78 desktop comparisons differed. On the CoAP and
Exchange entry pages, respectively 31 and 22 pixels differed by at most
one RGB level at rounded Copy button corners. Both examples passed the
[publication pixel rule](../specs/WLB.12-unified-documentation.md)
with exact article and accessibility checks. The unchanged themed
fixture rule still requires identical PNG bytes.

These are local browser and artifact checks. Visual approval, manual
assistive-technology testing, a fresh Workbench release and hosted
adoption remain separate.
