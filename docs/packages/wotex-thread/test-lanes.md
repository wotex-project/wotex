# Builds and test lanes

How to build the native Thread host, what the package gate checks, and which tests need
Linux or a radio.

## Package gate

The full gate also checks the first-party C and C++ code: clang-format on the
changed lines, clang-tidy and the native tests, built in a cached workspace
outside the repository; see [Native code](https://github.com/wotex-project/wotex/blob/main/docs/guides/development.md#native-code).
On a host that is not Linux, the OpenThread SDK suite runs in the Linux
container of the native checks when Docker is available.

The full gate is the same as `WOTEX_PATH_DEPS=1 mix check --no-retry` inside
`packages/wotex-thread`. It compiles with warnings as errors, checks the lock
and unused dependencies, formatting, `mix deps.audit` and `mix hex.audit`,
Credo, Doctor, `mix docs --warnings-as-errors` (in the `docs` environment),
tests with the coverage floor (`mix coveralls`), Dialyzer and
`git diff --check`, then runs `bin/check_archive.exs` and
`bin/check_application_free.exs`. The archive check builds the exact `wotex`,
`wotex_runtime` and `wotex_thread` archives from `packages/` without path
dependencies and exercises an isolated reference consumer against them; the
second check proves that the package defines no Application callback.

The ordinary test run excludes the `interop`, `software` and `hardware` tags.
It needs a C compiler at `/usr/bin/cc`, which compiles the build guardian, and
`escript` from the Erlang installation for the injected SDK bridge peer. It
builds no SDK and needs no external network or device.

## Native build and software lanes

The native host and its software fixtures run only when invoked explicitly,
never for a bounded change. Each task takes exactly one `--workspace` argument:
an absolute, non-symlink directory that is empty, or that holds a completed
manifest which is verified and reused without rebuilding. Use a disposable
directory outside `packages/wotex-thread`.

```console
mix pkg wotex-thread wotex.native.build --workspace /absolute/disposable/native
mix pkg wotex-thread wotex.software.build --workspace /absolute/disposable/software
mix pkg wotex-thread wotex.software.run --workspace /absolute/disposable/software
```

The root `mix wotex.native.build --package wotex-thread --workspace /absolute/disposable/native`
dispatches the same native build; inside the package the short aliases
`mix wotex.native.build`, `mix wotex.software.build` and
`mix wotex.software.run` name `wotex.thread.native.build`,
`wotex.thread.software.build` and `wotex.thread.software.run`.

- The native build requires Linux and `cmake`, `ninja`, `cc`, `c++` and
  `readelf` on `PATH`. It downloads the pinned OpenThread, Mbed TLS, Mbed TLS
  framework and nlohmann/json sources from
  `priv/openthread/dependencies.json` over HTTPS, verifies their SHA-256
  digests, applies the reviewed SDK fixes and writes `native-manifest.json`.
  `--sanitizers` adds AddressSanitizer and UndefinedBehaviorSanitizer
  instrumentation.
- The software build requires the same Linux toolchain and the checked-in
  `test/native` sources. It builds a normal and a sanitizer host, the pinned
  simulation RCP, the POSIX daemon, the native test executables and the pinned
  OpenThread CoAP application peer. The manifest fixes separate node IDs for
  the leader, joiner, daemon, sleepy sensor and light, plus the daemon socket
  and application resources.
- The software run requires Linux, `mix` on `PATH` and a completed software
  workspace; it never builds. The real POSIX SDK also requires `/dev/net/tun`
  and permission to create its configured interfaces. Run the fixtures in an
  isolated network namespace or VM with explicit network administration
  privileges. CI supplies a private network namespace for the software run;
  the library does not acquire privileges. The application fixture routes
  peer destinations through the leader's TUN with its unicast source and
  serves CoAP in each peer's internal Thread UDP stack. It runs the sanitizer
  native tests, then the full
  suite with `--include interop --include software --exclude hardware` against
  the normal host and the software, native-contract and OpenThread-network
  tests against the sanitizer host, with `WOTEX_REQUIRE_SOFTWARE=1`. The network
  cases form and commission real simulated peers, distinguish pending Dataset
  acceptance from activation, read the borrowed daemon through `ConsumedThing`,
  and exercise the sensor/light resources through the Wotex CoAP package. It writes
  `software-run/result.json`; a run directory is terminal, so another run
  needs a fresh software workspace.

These source lanes do not become execution evidence until run successfully on
the required Linux targets. They do not establish physical-radio
interoperability. Archive isolation runs independently in both configured BEAM
lanes, while Linux, sanitizer and radio results belong to the
[qualification runbook](plans/qualification.md).
The `hardware` test
needs an existing `ot-daemon` socket:
`WOTEX_THREAD_DAEMON_SOCKET=/run/openthread-wpan0.sock mix pkg wotex-thread test test/interop/daemon_device_test.exs --include hardware`.

The live native source advisory release check queries OSV, NVD and GitHub and
is described in the
[security policy](security.md):
`mix pkg wotex-thread run --no-start bin/check_native_advisories.exs`.
