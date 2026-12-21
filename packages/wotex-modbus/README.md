# Wotex Modbus

**Consumer-neutral Modbus interactions for W3C Web of Things consumers.**

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_modbus.svg)](https://hex.pm/packages/wotex_modbus)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_modbus)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_modbus.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-modbus/LICENSE)

[Installation](#installation) ·
[Implemented profile](#implemented-profile) ·
[Quick start](#quick-start) ·
[Wotex contract](#wotex-contract) ·
[Development](#development) ·
[Software contract](#software-implementation-contract)

---

## Installation

Wotex Modbus 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).
Add it to your dependencies; Hex resolves `wotex` and
`wotex_runtime` from the package's own requirements:

```elixir
def deps do
  [
    {:wotex_modbus, "~> 0.1"}
  ]
end
```

## Implemented profile

Classic Modbus TCP functions 1, 2, 3, 4, 5, 6, 15 and 16; strict MBAP/response
validation; integer/float register conversion; explicit socket ownership;
WoT Forms and Runtime requests; neutral compatibility callbacks.

`Wotex.Modbus.profile/0` supplies the native TCP Runtime profile. Admission is
bounded to 64 requests per connection, with one active exchange and a deadline
that includes queue time. An unsent rejected request has no write effect;
a transmitted write with an uncertain outcome reports `effect: :unknown` and
cannot be classified as retryable.

## Quick start

```elixir
{:ok, session} = Wotex.Modbus.connect(host: "127.0.0.1", port: 1502, unit_id: 1)
try do
  Wotex.Modbus.read_holding_registers(session, 0, 2)
after
  Wotex.Modbus.disconnect(session)
end
```

No RTU/serial, Modbus Security, built-in polling or physical certification is
claimed. See [protocol contract](../../docs/packages/wotex-modbus/specs/WMB.02-protocol.md),
[Form profile](../../docs/packages/wotex-modbus/specs/WMB.03-form-profile.md) and
[independent interoperability](test/interop/README.md).

## Wotex contract

Values, validation and Form mapping belong here. The consumer owns credentials,
policy, supervision and the interpretation of protocol acknowledgements.
Loading the package does not start a transport. No simulator is selected implicitly.

Each connection is linked to its caller and serializes requests over one
numeric Internet Protocol endpoint. The library validates Modbus Application
Protocol headers, transaction correlation, Unit Identifiers, function-specific
limits, and response shapes. It does not silently retry writes; a transport
failure can therefore leave the physical effect unknown to the caller.

## Development

Run commands from the repository root; the
[contributing guide](https://github.com/wotex-project/wotex/blob/main/CONTRIBUTING.md)
describes the workflow and validation tiers.

```console
mix pkg wotex-modbus test test/wotex/modbus/codec_test.exs  # one test file
mix check.fast --package wotex-modbus                       # compile, format, Credo, tests
mix pkg wotex-modbus check --no-retry                       # full gate
mix native.lint --package wotex-modbus                      # clang-format on changed C/C++ lines
mix native.test --package wotex-modbus                      # native tests
```

The full gate also checks the first-party C and C++ code: clang-format on the
changed lines, clang-tidy and the native tests, built in a cached workspace
outside the repository; see [Native code](https://github.com/wotex-project/wotex/blob/main/docs/guides/development.md#native-code).

The full gate is the same as `WOTEX_PATH_DEPS=1 mix check --no-retry` inside
`packages/wotex-modbus`. It compiles with warnings as errors, checks the lock
and unused dependencies, formatting, `mix deps.audit` and `mix hex.audit`,
Credo, Doctor, `mix docs --warnings-as-errors` (in the `docs` environment),
tests with the coverage floor (`mix coveralls`), Dialyzer and
`git diff --check`, then runs `bin/check_archive.exs` and
`bin/check_application_free.exs`. The archive check builds the exact `wotex`,
`wotex_runtime` and `wotex_modbus` candidate archives from `packages/` without
path dependencies, serves them with the locked public dependencies from an
OS-temporary signed Hex registry, installs them into an isolated consumer that
must lock only Hex entries, and exercises direct and Runtime Modbus exchanges
against consumer-owned loopback peers. It prints the three archive digests and
the consumer-lock digest; it does not publish anything. The second check proves
that the package defines no Application callback.

The ordinary test run needs a POSIX C11 compiler (`cc`): the software-fixture
command guardian in `test/interop/native/` is compiled and exercised by
`test/software/command_test.exs`. Tests tagged `interop`, `software` or
`hardware` are excluded; they need the independent peer and fail if selected
without it. See the [delivery contract](../../docs/packages/wotex-modbus/plans/wotex-modbus-completion.md).

### Software peer lane

The independent libmodbus peer is an explicit lane, outside the gate. Pass a
disposable absolute directory outside `packages/wotex-modbus`, and run the lane
once per supported toolchain:

```console
mix pkg wotex-modbus wotex.software.build --workspace /absolute/disposable/dir
mix pkg wotex-modbus wotex.software.run --workspace /absolute/disposable/dir
```

The build needs Docker, `cc` (or `$CC`), `curl` and network access. It
compiles the command guardian with the host compiler, downloads the pinned
libmodbus 3.1.12 archive and verifies its SHA-256, builds an ASan/UBSan
libmodbus peer in a pinned Linux image from `test/interop/libmodbus/Dockerfile`
and writes a verified `peer-manifest.json`. The workspace must be empty or hold
a matching manifest. The run needs Docker and that built workspace: it starts
the peer in an owned read-only container on a loopback port, runs
`mix test --include interop --include software --exclude hardware` against it
and writes `result.json` with outcomes and cleanup results under a new
`run-*` directory in the workspace. The fully qualified task names are
`wotex.modbus.software.build` and `wotex.modbus.software.run`;
`test/interop/build_software.sh` and `run_software.sh` are thin delegates.
There is no production native build: protocol execution is BEAM TCP.

The command guardian also has a Linux ASan/UBSan lane. From
`packages/wotex-modbus`, with Docker:

```console
docker build --tag wotex-modbus-guardian test/interop/native
docker run --rm wotex-modbus-guardian
```

## Software implementation contract

`Wotex.Modbus.RegisterCodec` is an optional pure packed-decimal projection.
Its `decode/3` accepts exact register bytes, `{"format":"packed-bcd-v1"}`
metadata and explicit width, byte order, word order, sign and decimal scale.
It returns an inert Runtime decimal node without floating conversion or I/O.
`contract/0` and `configuration_schema/0` expose embedded identities for the
shipped immutable documents. Supply `validate_configuration/2` to a Runtime
Plan and register the trusted decoder explicitly with `Wotex.Runtime.Codec.Beam`.
Ordinary scalar Form mappings need no implementation admission. This application
representation is not a Modbus-standard format or canonical Property truth.

The [register codec contract](../../docs/packages/wotex-modbus/specs/WMB.09-register-codec.md)
defines its exact grammar and refusals.

`Wotex.Modbus.RegisterCodec.Host` owns optional process-codec exchanges. Supply
an admitted process Plan, startup Context, local owner, current-input/clock
callbacks and an already-started consumer driver implementing
`Wotex.Modbus.RegisterCodec.Driver`. Start the Host under consumer supervision,
wait with `Host.await_ready/1`, and pass `{Host, pid}` to Runtime codec execution.
The Host checks the exact handshake and original deadline and waits for
bounded cleanup after a terminal fault or explicit stop. It rejects malformed
Calls, input and metadata locally before mailbox submission. One active decode
reserves the data slot before mailbox submission. A concurrent decode
returns `overloaded` even while the owner is paused. The elapsed request
limit includes waiting for the owner to accept the call.

Readiness and stop each have a separate slot. An overlapping call to
`Host.await_ready/1` or `Host.stop/1` returns `overloaded` if another call
of that kind is outstanding. Once notified, the Host still drains if the stop
caller exits. If the caller exits before notifying it, the next stop caller
signals that reservation and gets `overloaded`. Use the exact Host pid
for both controls.

Startup includes the initial clock and policy callbacks. Return promptly
from both. A callback that runs past the startup limit prevents the
Host from claiming the driver. A readiness call still in the mailbox
when startup fails reports `codec_unavailable`.

The Host checks that both handshake frames fit before opening. It
keeps the tighter time limit at driver claim and hello, including while
the driver is silent. A decode line that exceeds the admitted frame limit
returns `invalid_input` before Base64 expansion and keeps the same sequence.

For a successful reply, the Host checks that the decimal reconstructs
the original register bytes under the configured width, scale, sign and
ordering. A different value or type retires the generation with a
`protocol_fault`. A deterministic decoder refusal leaves the Host ready.

The supplied clock and the local elapsed limit must both allow the
response when the Host accepts it. Stop dispatch consumes cleanup time.
Keep the resource unavailable if release cannot be confirmed.
The Host starts no replacement and provides no default native launcher.
The driver must prove the exact immutable deployment, target closure,
resource enforcement and descendant custody. Scripted tests cover the
[process owner contract](../../docs/packages/wotex-modbus/specs/WMB.10-process-codec-owner.md)
with a controlled driver.

Two separately written C++ and Rust programs exercise the same contract through
real stdin/stdout exchanges. Their reference lane checks canonical output,
configuration hashes, all register widths/orders, sign/scale limits, framing and
malformed-input refusal. It also replays complete exchanges from a retired
scripted Host through each program and compares the exact response bytes.
The stream digests refer to the corresponding build receipt, which records
the sources, Runtime modules, dependencies, compilers and executables.
These programs are test assets outside the ordinary package archive.

The [installed Linux AArch64 checks](../../docs/packages/wotex-modbus/provenance/installed-register-2026-12.md)
verified loader closure, resource limits, cleanup and replacement for the
two pinned decoders. Each matched the trusted BEAM decoder on 1,792 calls
per installed consumer. The consumer still selects the decoder explicitly.
A new deployment needs its own checks and approval. See the
[independent codec specification](../../docs/packages/wotex-modbus/specs/WMB.11-independent-register-codecs.md)
for the reference inputs.

The [ordered implementation sequence](../../docs/packages/wotex-modbus/plans/software-implementation.md)
and [specifications](https://github.com/wotex-project/wotex/tree/main/docs/packages/wotex-modbus/specs) define the software profile's
behavior, limits, failure transitions, acceptance scenarios and concrete fixtures.
Executable tests cover the contract corpus, real Runtime interactions, strict
stream correlation, bounded admission, and owner cleanup. The software fixture
builds a pinned libmodbus peer and records commands, hashes, failures, cleanup,
and the active toolchain. It requires Docker and runs once per selected toolchain
through the [software peer lane](#software-peer-lane).

Required software peers are separate from physical-device tests. A specification
or catalogue status alone is not execution evidence.

The [standalone client contract](../../docs/packages/wotex-modbus/specs/WMB.05-standalone-client-and-preservation.md)
defines native workflows and feature-preservation obligations. Its concrete
fixture corpus contains specified cases; execution results remain in provenance.

The [specification catalogue](../../docs/packages/wotex-modbus/specs/catalogue.yaml) distinguishes implemented
profiles from planned contracts. The [Wotex integration contract](../../docs/packages/wotex-modbus/specs/WMB.06-wotex-integration.md)
defines explicit Runtime profiles, route/value/error boundaries and real
ConsumedThing acceptance tests. Re-run the checked-in software harness for the
source revision under review; earlier results do not validate later changes.

## Native build and software orchestration

[WMB.07](../../docs/packages/wotex-modbus/specs/WMB.07-native-build-and-software-evidence.md) defines
the explicit `mix wotex.software.build --workspace ABS` and
`mix wotex.software.run --workspace ABS` interfaces (package aliases; from the
repository root run them through `mix pkg wotex-modbus`, as in Development).
Protocol execution remains
BEAM TCP with a C libmodbus test peer.
The Mix tasks build and verify manifests, run the independent peer and record
actual ExUnit outcomes and cleanup results. Full task acceptance requires fresh
results on both supported toolchains. A native owner-liveness guardian covers the
whole Docker create/start interval, including whole-VM loss, while exact CID and
random-label checks constrain cleanup to the owned peer. Shell compatibility
entry points execute the Mix tasks; no Python build/test orchestrator is required.

## License

Wotex Modbus is released under Apache-2.0. See
[LICENSE](https://github.com/wotex-project/wotex/blob/main/packages/wotex-modbus/LICENSE) and
[NOTICE](https://github.com/wotex-project/wotex/blob/main/packages/wotex-modbus/NOTICE).
