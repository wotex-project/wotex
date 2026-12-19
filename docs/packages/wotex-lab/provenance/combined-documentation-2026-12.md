# The combined documentation site at two base paths

On 2026-12-18 the Workbench in `packages/wotex-lab/hosts/workbench`
built and served two local static sites with DocShell 1.0.0, Phoenix Assets
2.0.1 and Pagefind 1.5.2. Both used the same twenty-three sources.

| Input | Revision or SHA-256 |
| --- | --- |
| Family guides and twenty-one packages | `126cf3800bb9aa425f20f82ece4bd4a98334c3fa` |
| Organisation guides | `e7780928f5e1a77507d1ea09b1b66ca8b03fe65f` |
| Workbench Storybook source | `987f0db253672077694ba558e6f5ea717ebce733` |
| Documentation cohort | `sha256:7d43f2a543fc02680accf8fa8112731c49cccc092c011433967ca80dc30fba1e` |

The isolated collector rebuilt the family inputs from their pinned trees.
The cohort at `721ea9d3f1116a99122c52dc84cddc12f8501c11` in
`packages/wotex-lab/priv/documentation/cohort.json` records the collection
digests used for these historical checks. Both runs of
`mix wotex_lab.docs.build` used the release profile, offline resolution,
the local organisation checkout and the Workbench Storybook source.
The generation ID was the family revision. The Workbench source tree
was identical at the family and Storybook revisions.

| Reader | Components | Files before the publication manifest | Combined SHA-256 |
| --- | --- | ---: | --- |
| `/docs/` | `/design-system/` | 15,748 | `sha256:f2cac71be510146dec0bd79b77a4e16673b8dedb5c82b65c52757e1d2676edd5` |
| `/wotex/docs/` | `/wotex/design-system/` | 15,748 | `sha256:a740390fd2b301ffb146c4c1001452a967325d461c84fedfd054cb9fc94f2bcc` |

For each site a separate check recomputed the combined digest over sorted
relative paths and file bytes, with a NUL after each path and file. A local
Bandit listener served the resulting tree. All 2,953 documented routes
returned HTTP 200 and the exact file bytes without redirects. Requests also
covered both entry points, the component index and iframe, Pagefind, the
search records, the Streams guide and the RTP module.

Both manifests selected the same route identities and design-system digests.
Each HTML page contained its own manifest content digest. After checking that
attribute, decoding the search contract and accounting for the mount paths,
the paired pages matched. Absolute digests can differ because links include
the mount path.

This run exercised local directories. Archive installation, public deployment
and assistive-technology qualification require separate checks.

## Locating the original files

Each pair of commits has the same Git tree. The results above retain the
revision identifiers used during the runs.

| Recorded revision | Commit in the current history |
| --- | --- |
| `126cf3800bb9` | `bb48f5d1e6e1ec5f88eaee090c88442c36f0482a` |
| `987f0db25367` | `89a9338de59f6b38f74ddc57f350d6a5997208a6` |
| `721ea9d3f111` | `28c5d440b74b57c94c858c2748fa4dc13201bae6` |
