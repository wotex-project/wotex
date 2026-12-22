# Checking Wotex Directory

This page describes the complete check, the archive check and the release evidence. For
daily work, the commands in the
[package README](../../../packages/wotex-directory/README.md#development) are enough.

The full gate is the same as `WOTEX_PATH_DEPS=1 mix check --no-retry` inside
`packages/wotex-directory`, and runs in the `test` environment. It compiles
with warnings as errors, checks the lock and unused dependencies, formatting,
`mix deps.audit` and `mix hex.audit`, strict Credo, Doctor,
`mix docs --warnings-as-errors` (in `MIX_ENV=docs`), tests with the coverage
floor (`mix coveralls`), Dialyzer, the consumer-neutral source scan
(`elixir bin/check_boundary.exs`), the package archive
(`bin/check_archive.exs`), the application-free check
(`bin/check_application_free.exs`) and `git diff --check`.

The external release-evidence manifest uses an explicit runner:

```console
mix pkg wotex-directory run --no-start bin/check_release_evidence.exs
```

The runner resolves the locked dependency cohort and executes the same
checks, writing `release-evidence.json` only after every command
succeeds. The archive check builds one Directory archive outside the
repository, compiles an isolated consumer from that archive and an exact core
archive, and runs the repository, interleaving and independent reference-port
suites against two test consumers. It prints both archive SHA-256 digests and
the consumer lock cohort. This establishes archive-only interoperability for
those configured consumers, not production adapter compatibility or
certification.

`mix pkg wotex-directory package` (inside the package,
`WOTEX_PATH_DEPS=1 mix package`) runs that archive check on its own. The explicit
development switch selects the core source only for building its archive; it
is cleared before both archive construction and consumer execution. To supply
an existing core archive instead, set `WOTEX_CORE_ARCHIVE` to its absolute
path. Set `WOTEX_DIRECTORY_ARCHIVE` as well to repeat the complete archive
verification against an existing Directory artifact without rebuilding it.
No sibling package directory or previously compiled module is a fallback.
Generated consumer files are temporary. The printed artifact directory retains
the archives and consumer lock outside the repository.

The explicit release runner writes an external `release-evidence.json`
manifest after all checks succeed. It binds source and dependency inputs,
runtime, commands, the exact archives, consumer lock and test outcome. The
[claim and compatibility matrix](plans/claim-compatibility-matrix.md)
defines its schema and the reviewed 0.1.0 compatibility baseline. A dirty-tree
run is qualified explicitly; neither a manifest nor a passing gate establishes
a stable API.

The [repository port evidence contract](plans/repository-port-evidence.md)
defines the reusable adapter suite, its fixture interface, and the exact
callback, authorization, isolation, pagination, expiry, and contention evidence.
The adapters under `test/support/` are test consumers and are not packaged
production storage implementations.
