# Wotex Streams package guidance

Wotex Streams (`packages/wotex-streams`, Hex `wotex_streams`) owns closed stream values and explicitly supervised delivery. Consumers own routes, guards, leases, credentials and any processing.
It depends on no sibling package.
Repository-wide rules are in the root `AGENTS.md`.

## Invariants

- Loading the package starts no process and performs no runtime filesystem
  access; there is no application callback. Long-lived work is returned to
  the consumer as caller-configured child specifications.
- No database, Repo, migration, Ash, Phoenix, Ecto, Oban, global registry,
  framework integration or automatic network activity.

- Preserve exact epochs, original identities, and finite budgets. Reject unknown profiles
  before custody resolution. Never infer decoding, rendering or clock trust from delivery.

## Where things are

- `lib/wotex/streams.ex`: the entry point, `Wotex.Streams`.
- `bin/check_archive.exs`: archive contents check;
  `bin/check_application_free.exs`: no application callback;
  `bin/check_boundary.exs`: consumer-neutral source scan (all in the full
  gate).
- Specifications: `docs/packages/wotex-streams/specs/` (`catalogue.yaml` owns
  status). Completion plan:
  `docs/packages/wotex-streams/plans/wotex-streams-completion.md`.

## Working on this package

| Tier | Command |
| --- | --- |
| 0 | `mix pkg wotex-streams test test/wotex/streams_test.exs`, or `mix impact Wotex.Streams version --run` |
| 1 | `mix check.fast --package wotex-streams` |
| 2 | `mix check` (full gate here, fast gate in dependents) |

The full gate alone is `mix pkg wotex-streams check --no-retry` (equivalently
`WOTEX_PATH_DEPS=1 mix check --no-retry` inside `packages/wotex-streams`); it
adds dependency audits, Doctor, docs, the 95% coverage floor, Dialyzer, the
boundary scan, the archive check and the application-free check. Run
`mix dialyzer.pkg wotex-streams` in tier 1 when a typespec or inferred return
type changed.

Before changing a public function, list its callers with
`mix refs Wotex.Streams fun` and the tests to run with
`mix impact Wotex.Streams fun`. This package has no native build. The
[optional camera comparison](bin/support/camera.md) uses Docker with
two pinned images. Run it explicitly after preparing the images. Ordinary
checks use a private TLS peer and need no container runtime.
