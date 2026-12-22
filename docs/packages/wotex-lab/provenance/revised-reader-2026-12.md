# Checking the revised documentation reader in both profiles

On 2026-12-22, commit `71853847a38c25f497d9742556c2356ccdba605e`
built four local publications from `packages/wotex-lab/hosts/workbench`.
It contains the [reader](../specs/WLB.12-unified-documentation.md)
changes through version 0.13.11. The generation id was this commit, with
a fixed generation time of `2026-12-22T13:25:55Z`.

The release cohort digest was
`sha256:8a30c47e1f6bbdd1cd81f6642e43a30c8e6a1b2a34a605939457d7ab1268e72a`.
It selects the 21 packages and family documentation at
`e79127c791297b19d8e453a22868ac71e2fbfc2f`. The rolling cohort digest was
`sha256:74b8e8c398c37acf5b909a76af562768a865b7496af8dd225fa150df87ed9ab4`.
It resolved those sources at the build commit. Both include `wotex-dot`
at `e7780928f5e1a77507d1ea09b1b66ca8b03fe65f`.

| Profile | Base path | Pages | Output digest (SHA-256) |
| --- | --- | ---: | --- |
| Release | `/docs/` | 2,977 | `88bd8e8d394c0c9265096f906408c5fd14d8ee43fc97f5bd5eef183468251bd5` |
| Release | `/wotex/docs/` | 2,977 | `958a3b8457cab85eebc8343ce8145a80d28aa7a49b2aae2bf9bb894adfdb5fa8` |
| Rolling | `/docs/` | 3,069 | `5f0a935b27456458227ecc240c51ffa7f7b01de3a4a9b6286d33a70f06ca475c` |
| Rolling | `/wotex/docs/` | 3,069 | `bb8254d2213883bbdd518ae6058867b1e844ce458dbb6d6096abf1b39d2603d0` |

The checks used Elixir 1.20.2, OTP 29.0.4, Playwright 1.66.1, Chromium
headless shell 161.0.8219.4, Firefox 162.0.1 and WebKit 27.2 on
macOS 27.2.1 arm64.

## Every route at both widths

`test/e2e/documentation_publication_test.exs` opened every route of each
publication in Chromium at 320 and 1,280 CSS pixels. At `/docs/`, it
compared the hosted and static readers. At `/wotex/docs/`, it checked the
static reader alone. `test/e2e/documentation_height_test.exs` compared
the full document height in Firefox across all three mounts in Light,
Dark and Contrast.

| Profile | Batches per set | Route sets | Height sets | Failed runs |
| --- | ---: | ---: | ---: | ---: |
| Release | 47 | 2 | 3 | 0 |
| Rolling | 48 | 2 | 3 | 0 |

All 475 batches passed on their first run. The ten
`documentation_coverage` checks then confirmed that each set was
complete. The three `documentation_publication` tests passed on each
publication, and again on a copy extracted from a fresh tar archive.

## Findings

Two problems came to light before these runs. Both fixes are in the
build commit.

- Chromium drew the rounded corners of the same static page differently
  on separate loads. Of 195 repeated loads, 39 differed by one RGB level
  at a corner. Version 0.13.10 allows that difference only inside the
  corners of boxes with matching geometry and colors.
- An eight-column table in a Streams evidence page scrolled sideways at
  320 pixels without accepting keyboard focus. The accessibility check
  failed on both mounts of an earlier rolling build. It was the only one of
  306 pages with tables to overflow at that width. Version 0.13.11 gives
  a scrolling table a tab stop. The new regression test fails without the
  change and passes in all three engines.

## Installed Workbench and browser suite

The archive check built a Workbench release from 64 admitted archives
with Git unavailable. It served the root release publication and passed all
24 assertions, including the browser journeys. The pinned hosted manifest
digest was
`3852ac821e8c52c8e11ba85034759171aa7288df8b335d5fef9cbe1c6e698c65`
and the archive SHA-256 was
`f8fdd84dfd295bb417623874906c80ab14f499cc487b6789ebae080683e3cb10`.

```sh
MIX_ENV=test mix pkg wotex-lab run --no-start \
  bin/check_workbench_archive.exs --documentation-root <root-release> \
  --hosted-digest sha256:<hosted-manifest-digest> --browser \
  --output <new-directory>
```

The full Workbench browser suite passed 178 tests in each engine,
including all 43 reader cases. It excluded 15 cases. Eleven belong to the
separate archive, publication, Grafana and GreptimeDB checks. The other
four exercise the simulated Modbus room and need a container daemon.
They passed separately in each engine at commit
`ee79e48173d7a62c40b6d6781065bdcad642eb1d`, which changes only benchmark
reports in the Lab package.

These are local browser and artifact checks. Visual approval, manual
assistive-technology testing, WCAG certification and hosted adoption
remain separate.
