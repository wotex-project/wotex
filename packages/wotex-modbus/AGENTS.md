# Wotex Modbus package guidance

Wotex Modbus (`packages/wotex-modbus`, Hex `wotex_modbus`) owns Modbus TCP
values, the codec and bounded protocol operations for functions 1, 2, 3, 4, 5,
6, 15 and 16 over an owned BEAM socket, Form mapping, the Runtime Transport and
a neutral compatibility adapter. Wotex core owns W3C Web of Things values and
Wotex Runtime owns interaction mechanics; consumers own policy, credentials,
supervision, connection configuration and canonical Property truth.
Repository-wide rules are in the root `AGENTS.md`.

## Invariants

- No database, Repo, migration, Ash, Phoenix, Ecto, Oban, global registry,
  application callback, framework integration or automatic network activity.
- Loading the dependency starts no process and performs no runtime filesystem
  access. Stateful transports start only through explicit calls or child
  specifications.
- Pure values never consult application environment, clocks or random sources.
  Transport time, identifiers, deadlines and ports have explicit ownership.
- Protocol execution is BEAM/OTP TCP; the libmodbus C peer is only an
  independent software peer under `test/interop/`. Build and test
  orchestration uses Mix/ExUnit. No Python runtime or target orchestration
  dependency is part of this contract.
- Never fetch remote JSON-LD contexts. Preserve unknown Form extensions.
- TD 1.1 is the baseline. Label binding drafts as drafts; a mapped Form proves
  neither authorization nor a physical effect.
- Errors are structured, input and allocation limits explicit, security modes
  fail closed, and write requests are never silently retried.

## Where things are

- `lib/wotex/modbus.ex`: the `Wotex.Modbus` facade: connect/disconnect,
  per-function and float helpers, `request/2`, compatibility callbacks and
  `profile/0`.
- `lib/wotex/modbus/{address,command,value}.ex`: validated register/coil
  ranges, function requests and exact-width scalar conversion.
- `lib/wotex/modbus/codec.ex`: MBAP/PDU encoding and function-specific
  response validation.
- `lib/wotex/modbus/register_codec.ex`: the optional inert packed-decimal
  projection; `register_codec/{host,driver}.ex`: the explicitly started
  process-codec owner and consumer custody/execution port. No default launcher.
- `lib/wotex/modbus/{connection,session}.ex`: the owned TCP socket with
  bounded admission (64 requests, one active exchange) and deadline-bounded,
  correlated exchanges.
- `lib/wotex/modbus/mapping.ex`: Form mapping through the draft Modbus
  profile; `transport.ex`: the Runtime Transport.
- `lib/wotex/modbus/error.ex`: structured errors, effect and Runtime classes.
- `lib/mix/tasks/`: the explicit software-peer tasks; `bin/`: the
  candidate-archive and application-free checks run by the gate.
- Specifications: `docs/packages/wotex-modbus/specs/` (WMB.01–WMB.11;
  `catalogue.yaml` owns status). Plans and evidence:
  `docs/packages/wotex-modbus/plans/` and `provenance/`.
- Fixtures: `priv/fixtures/` (the contract corpus and the integration corpus).
- Test support: `test/support/` (loopback peer, contract and Runtime fixtures,
  Runtime credentials and transport, session trace);
  `test/support/software/` (software-lane runner, manifests and command
  guardian bindings); `test/interop/` (libmodbus peer, Dockerfiles and the
  POSIX command guardian).

## Working on this package

| Tier | Command |
| --- | --- |
| 0 | `mix pkg wotex-modbus test test/wotex/modbus/<file>_test.exs`, or `mix impact Wotex.Modbus.Module fun --run` |
| 1 | `mix check.fast --package wotex-modbus` |
| 2 | `mix check` (full gate here) |

Native code (`test/interop/native/`, `test/interop/libmodbus/server.c`): `mix
native.lint --package wotex-modbus` checks clang-format on the changed lines
(`--fix` formats them). The full gate adds `native_lint` (clang-tidy; the
fixture server against the pinned libmodbus headers of
`wotex.modbus.software.build`, which needs Docker) and `native_test` (the
sanitized guardian check).

The full gate alone is `mix pkg wotex-modbus check --no-retry` (equivalently
`WOTEX_PATH_DEPS=1 mix check --no-retry` inside `packages/wotex-modbus`); it
adds dependency audits, Doctor, docs, the coverage floor, Dialyzer, the
candidate-archive consumer through a temporary signed Hex registry and the
application-free check. Run `mix dialyzer.pkg wotex-modbus` in tier 1 when a
typespec, a callback or an inferred return type changed. The ordinary test run
needs `cc`.

Tests by area, under `test/wotex/modbus/` unless noted:

- Codec, MBAP framing and function limits: `codec_test.exs`,
  `boundary_test.exs` (contract corpus), `stream_fault_test.exs`.
- Scalar conversion: `value_test.exs`.
- Optional register codecs: `register_codec_test.exs` and
  `register_process_host_test.exs`; scripted drivers prove owner behavior,
  not native enforcement or independent-language qualification.
- Form mapping: `mapping_test.exs`.
- Connection, helpers and compatibility callbacks: `connection_test.exs`,
  `compatibility_test.exs`, `contract_test.exs`.
- Admission, deadlines and owner cleanup: `lifecycle_test.exs`.
- Runtime integration and error classes: `runtime_integration_test.exs`.
- Telemetry metadata: `telemetry_test.exs`.
- Locked Decimal parser boundary: `dependency_security_test.exs`.
- Software-lane tasks and command guardian: `test/software/`.
- Package contents or `mix.exs` `package`: the full gate (archive check).

Lab consumes `wotex-modbus` in its test-only simulator profile. Modbus uses only
the public APIs of `wotex` and `wotex-runtime`. Consumers call its public API,
so list callers with `mix refs Wotex.Modbus.Module fun` and the tests to run with
`mix impact Wotex.Modbus.Module fun` before changing a public function.

Explicit-only lanes, never part of a bounded change:

- The libmodbus software peer. It needs Docker, `cc`, `curl`, network access
  and a disposable absolute workspace outside the package; run it once per
  supported toolchain:

  ```console
  mix pkg wotex-modbus wotex.software.build --workspace /absolute/disposable/dir
  mix pkg wotex-modbus wotex.software.run --workspace /absolute/disposable/dir
  ```

  The `interop` and `software` tests run only inside that lane.
- The command guardian's Linux ASan/UBSan check, from `packages/wotex-modbus`:
  `docker build --tag wotex-modbus-guardian test/interop/native` then
  `docker run --rm wotex-modbus-guardian`.

There is no production native build. The independent C++/Rust register codec
reference has a standalone stdio replay and separate opt-in Linux checks.
The [offline assembly](../../docs/packages/wotex-modbus/specs/WMB.11-independent-register-codecs.md)
and [custody check](../../docs/packages/wotex-modbus/specs/WMB.10-process-codec-owner.md)
require a disposable Linux AArch64 environment, pinned inputs and private
read-only deployment. Neither installs a default driver.

The standalone replay runs on the supported reference toolchains.
It requires `c++`, the pinned Rust toolchain and the exact Cargo.lock sources.
Prepare its cache and run from the root with a disposable absolute workspace:

```console
cargo fetch --locked --manifest-path packages/wotex-modbus/test/native/register_codec_rust/Cargo.toml
WOTEX_REGISTER_CODECS_WORKSPACE=/absolute/disposable/dir \
  mix pkg wotex-modbus test --only register_reference test/wotex/modbus/register_native_codec_test.exs
```

The ordinary suite excludes `register_reference`; the full native gate runs
it and checks its first-party C++ and Rust. Build receipts record exact source,
dependency, compiler and executable inputs. The normal archive excludes the
reference source/build tree. Apply the shared
`.agents/skills/spec-delivery/SKILL.md` for public behavior and standards
claims and `.agents/skills/archive-validation/SKILL.md` for compatibility
claims.
