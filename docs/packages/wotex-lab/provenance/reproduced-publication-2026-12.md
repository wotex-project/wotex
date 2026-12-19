# Reproducing the documentation and Storybook publication

On 2026-12-19, `packages/wotex-lab/hosts/workbench` at
`e79127c791297b19d8e453a22868ac71e2fbfc2f` built five local publications.
All used DocShell 1.0.0, Phoenix Assets 2.0.1 and Pagefind 1.5.2.
The generation id was the full Workbench commit. The fixed generation time
was `2026-12-19T12:02:24Z`.

The isolated collector read the family guides and all 21 packages from
that same revision. The governance source `wotex-dot` used
`e7780928f5e1a77507d1ea09b1b66ca8b03fe65f`. All 23 sources were local.
The generated release catalogue in
`packages/wotex-lab/priv/documentation/cohort.json` has file SHA-256
`6c0834536393dd6f82c6b34f80a9745c5c53044cc7e61bde60d7ee22efa245e0`.
It matches the parsed cohort in each release publication.

## Output identities

Each publication contained 16,027 files plus its publication manifest.
For each file in sorted path order, the independent check hashed the
relative path, a zero byte, the file bytes and a zero byte. It excluded
only `publication-manifest.json`. All five recomputed digests matched
their manifests.

| Profile | Documentation | Storybook | Builds | Output SHA-256 |
| --- | --- | --- | ---: | --- |
| Release | `/docs/` | `/design-system/` | 3 | `06a0f3a59bca23c08106c447c945459b6ef9132f4fed4b1bd30ae1332e14d157` |
| Release | `/wotex/docs/` | `/wotex/design-system/` | 1 | `b5dd9ba321fe5ca76b90c89146bc025132b5da810e89089e6142f76f59ce3a76` |
| Rolling | `/docs/` | `/design-system/` | 1 | `3db3fec3c0338d37d78a7c6121fed8b82c9a055f96664c8f07d6871d33bf6474` |

The release cohort digest was `sha256:8a30c47e1f6bbdd1cd81f6642e43a30c8e6a1b2a34a605939457d7ab1268e72a`.
The rolling profile recorded `sha256:93f6d8476d24756f00b1a54c4e461c1d1e26c541697250e78c78fd6c2213b91f`.
The root rolling build resolved the same routes and Pagefind file
digests as the root release. Its profile and publication identities
remain separate.

The three root release directories matched byte for byte, including
the manifests, the hosted site file, Pagefind and Storybook.
A fresh extraction of the first combined archive matched the source
directory byte for byte. The archive's SHA-256 was
`a5dec19a1bf9ac175293cb0dee97b4b81898fb5f463e5823ac1b2738bebb16c1`.
The comparison covers the extracted payload. It makes no claim about
timestamps or compression in a newly produced tarball.

## What was checked

- For each output, verify the 9,519 documentation manifest entries by
  size and SHA-256. Match all 6,409 search assets against their hosted
  and static entries. Compare the token, stylesheet, component registry
  and fixture digests with the Workbench design contract and the
  Storybook build containing 73 stories.
- Serve the extracted archive and the four other builds on loopback.
  Each of 2,977 unique routes returned HTTP 200 without a redirect and
  matched its local file exactly. Also fetch the Storybook entry,
  index and iframe, documentation home, Pagefind loader, search records
  and two Streams pages.
- Compare both release paths by page id. Check each local content digest
  attribute, decode the search contract and account for the repository
  prefix in links. All 2,977 pages agreed.
- Run `test/e2e/documentation_publication_test.exs` explicitly in
  Chromium against each served artifact. All 15 cases passed. At 320
  and 1,280 CSS pixels, the tests compared all source entry points and
  selected reference pages. The root tests used hosted and static
  readers. The repository subpath used the static reader. Search loaded
  the local index on demand and the session count stayed unchanged.

The [qualification plan](../plans/unified-documentation.md) retains
separate requirements for a fresh Workbench release without Git, visual
review, assistive technology and deployment. The checks here made no
remote change. They establish neither publication on Pages nor WCAG
certification.
