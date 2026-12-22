# Workbench, reader and design checks in December 2026

The checks below concern `packages/wotex-lab`. The two revisions
separate changes to navigation from the earlier publication and
archive checks. The [qualification runbook](../plans/qualification.md)
describes the independent deployment and device checks.

## Reader navigation

Commit `9923eb9396bbf9e21f26099e028bf8e8b6850d3c` includes the
[reader](../specs/WLB.12-unified-documentation.md) changes through
version 0.13.9. The Workbench checks used Elixir 1.20.2, OTP 29.0.4,
Playwright 1.66.1, Chromium 161.0.8219.4, Firefox 162.0.1 and WebKit
27.2 on macOS arm64.

From the repository root, build and check the frontend with
`pnpm --dir packages/wotex-lab/hosts/workbench run check`.
For each engine, set `WOTEX_LAB_E2E_BROWSER` to `chromium`, `firefox`
or `webkit` and run the following command.

```sh
WOTEX_LAB_E2E=1 WOTEX_LAB_DOCUMENTATION=1 \
  mix pkg wotex-lab cmd --cd hosts/workbench mix test \
  test/e2e/documentation_test.exs --warnings-as-errors --seed 23
```

All 42 tests passed in each engine. The checks covered the hosted
and static readers. With scripts disabled or either reader module
missing, there was one native disclosure, no inactive search button
and a keyboard path to the API and package catalogues. With scripting
enabled, the tests followed the selected section across 839 and 840
CSS pixels, returned to the focused appearance control and verified
that moving to the brand link cancelled the earlier return target.

The original rapid-resize sequence lost focus in WebKit. The browser
could focus a compact control between two layout changes while the
media query retained its wide state. The fix checks the rendered
controls. All three focus cases also passed 11 consecutive repetitions
on both mounts in each engine.

In a separate isolated Linux environment, Firefox ESR 153.9.0 and
Orca 48.1 exposed focus through AT-SPI. The check inspected Orca's
speech output. It did not measure audio. During development, Orca
sometimes returned to the trigger after announcing the first drawer
link. Six fresh sessions with the corrected handler exercised Enter
and Space, the first link, Tab to API, widening to the matching link
and narrowing to the closed menu. The reader created no experiment
sessions. These observations cover one software configuration.

## Workbench browser tests

The same commit passed the full Workbench browser suite in Chromium,
Firefox and WebKit. Each engine passed 181 tests on its first run.
The 42 reader cases above are part of that count. Each run excluded
11 cases for the separate Workbench archive, documentation batches,
coverage and publication, Grafana and GreptimeDB checks.

After the frontend check, build Storybook once with
`pnpm --dir packages/wotex-lab/hosts/workbench run storybook:build`.
With the same browser selection as above, run the following command
for each engine.

```sh
WOTEX_LAB_E2E=1 WOTEX_LAB_DOCUMENTATION=1 WOTEX_LAB_SIMULATORS=1 \
  mix pkg wotex-lab cmd --cd hosts/workbench mix test \
  test/e2e --warnings-as-errors --seed 23
```

## Earlier publication and archive

Commit `e39fd44cb6f461ae7c5a85df963a06420741b625` used DocShell
1.0.0, Phoenix Assets 2.0.1 and Pagefind 1.5.2. The release corpus
selected 21 packages and the family documentation at
`e79127c791297b19d8e453a22868ac71e2fbfc2f`. The rolling build resolved those
sources at the implementation revision. Both included `wotex-dot`
at `e7780928f5e1a77507d1ea09b1b66ca8b03fe65f`. The checks compared the 23 source identities
for each profile against Git.

| Profile | Base path | Pages | Output digest (SHA-256) |
| --- | --- | ---: | --- |
| Release | `/docs/` | 2,977 | `46043d8e2686e61cb26e85d3689fdb7822743465e38fdfe43b880e9c0f3e5659` |
| Release | `/wotex/docs/` | 2,977 | `c491ca76a42b6ddfd0dee4d7074c07af5eacbda7880e5b58ddd920d40821e514` |
| Rolling | `/docs/` | 3,068 | `deced16c5d6b5ace314e81a627ca7196395b9ec18acdf6656919f201bf3cb10a` |
| Rolling | `/wotex/docs/` | 3,068 | `bd4ce2d6afd82ff5c269cd7018438ba31e1b85771f0b132427f6ee6042d20ff6` |

Two independent root release builds matched byte for byte. All five
fresh archive extractions, including the repeat, passed the three
loopback tests from `test/e2e/documentation_publication_test.exs`
with `--include documentation_publication`. This included the local
Storybook site. The disposable Workbench archive check used
`bin/check_workbench_archive.exs` with `--documentation-root`,
`--hosted-digest` and `--browser`. All 24 checks passed. The archive
SHA-256 was `61d5130dffed2ae4d18d04720d20a4e1bb51f228cfb6e26817ea87f3af93695d`.

The complete Workbench browser suite at that revision passed 176
cases per engine with 11 explicitly excluded. Firefox needed a
repeat after a Storybook frame timeout. WebKit needed one after a
page creation timeout. Independent repeats passed without changing
the timeouts. Neither those archive bytes nor those browser counts
cover subsequent reader changes. The
[revised reader checks](revised-reader-2026-12.md) repeat both publication
profiles, the installed check and all route and height batches with
the new navigation. Keep the historical WLB.11 and WLB.12 manifests
bound to their original inputs.

## Design and accessibility boundaries

During implementation, separate keyboard and Orca checks exercised
room start and end, Thing reads, search, experiment and Run recovery,
decision cancellation, pin updates and metric queries. The checks
included an unavailable Modbus peer and a timed-out query followed by
an explicit retry. The high-zoom reader check used Firefox at 400%
with a 320 by 225 CSS pixel viewport. These development observations
supplement the browser tests. They do not establish WCAG certification.

The [design contract](../plans/brand-and-lab-design.md) names the
original editable files. Two earlier pairs of exports were available.
Within each of FigCraft 0.18.1 and 0.20.0, 331 Lab and 47 brand
renders matched across the two imports and a saved copy. The two
renderer versions produced different pixels. The recovery kept four
omitted briefs as editable text, checked 138 blocks and restored a
local component library with 208 consumer placements in three modes.
All 624 consumer renders matched after restoring the recovered pair.

The private comparison fixture pairs 155 Workbench and 29 reader
frames with browser captures from several development revisions.
These pairs include differences in layout, content and native controls.
They support review only. They do not establish pixel equality with this checkout.
Desktop playback reached the sample room, inspection, a history query,
pinning, pause and resume. Removal gave no visible confirmation and
the preview stopped responding. The remaining original Play checks
and the comparison against the private handoff are still required.
