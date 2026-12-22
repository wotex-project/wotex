# Test lanes

What the package gate checks, and how to test against an independent BACnet device in
Docker.

## Package gate

The full gate also checks the first-party C and C++ code: clang-format on the
changed lines, clang-tidy and the native tests, built in a cached workspace
outside the repository; see [Native code](https://github.com/wotex-project/wotex/blob/main/docs/guides/development.md#native-code).

The full gate is the same as `WOTEX_PATH_DEPS=1 mix check --no-retry` inside
`packages/wotex-bacnet`. It compiles with warnings as errors, checks the lock
and unused dependencies, formatting, `mix deps.audit` and `mix hex.audit`,
Credo, Doctor, `mix docs --warnings-as-errors` (in the `docs` environment),
tests with the coverage floor (`mix coveralls`), Dialyzer and
`git diff --check`, then runs `bin/check_archive.exs` and
`bin/check_application_free.exs`. The archive check builds the exact `wotex`,
`wotex_runtime` and `wotex_bacnet` archives from `packages/` without path
dependencies and exercises an isolated reference consumer against them; the
second check proves that the package defines no Application callback.

The ordinary test run needs a POSIX C11 compiler (`cc`): the software-fixture
command guardian in `test/interop/native/` is compiled and exercised by
`test/software/command_test.exs`. Tests tagged `interop`, `software`,
`hardware` or `peer_shutdown` are excluded; they need the independent peer and
fail if selected without it.

## Software peer lane

The independent BACnet C-stack peer is an explicit lane, outside the gate and
the archive evidence. Pass a disposable absolute directory outside
`packages/wotex-bacnet`:

```console
mix pkg wotex-bacnet wotex.software.build --workspace /absolute/disposable/dir
mix pkg wotex-bacnet wotex.software.run --workspace /absolute/disposable/dir
```

The build needs Docker, `cc` (or `$CC`), `curl` and network access. It
verifies the locked BACstack Hex archive and the pinned C-stack source archive
from `priv/fixtures/software-sources-v1.json`, builds normal and ASan/UBSan
peers in a Linux image from `test/interop/cstack/Dockerfile.software` and
writes a verified manifest into the workspace. The run needs Docker and that
built workspace; it runs the shared and terminal-shutdown suites against both
peers in owned containers and records cleanup receipts. The fully qualified
task names are `wotex.bacnet.software.build` and `wotex.bacnet.software.run`;
`test/interop/build_software.sh` and `run_software.sh` are thin delegates.
No production native build exists for this BEAM client.
