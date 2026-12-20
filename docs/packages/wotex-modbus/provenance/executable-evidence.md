# Modbus executable evidence

The [installed register comparison](installed-register-2026-12.md) records
the live C++ and Rust checks on Linux AArch64. It covers decoder custody,
replacement and the cost of the same workload on four paths. The TCP
transport and replay checks below have separate source identities.

The [TCP cohort receipt](software-tcp-v1.json) binds source commit
`0c32a64b2c3a6f6813cd0d7976d5359b7585c8d3` to actual independent libmodbus responses,
standalone/Runtime fixture assertions, malformed boundaries and software stress.
Every recorded subject file hash matches that commit. Dependency identities are
source digests; the execution uses explicit path dependencies, not registry or
independent artifact installation.

| Lane | Executed result | Native peer |
| --- | --- | --- |
| Elixir 1.18.4 / OTP 27.3.4.15 | 137 passing checks: 4 properties, 133 tests | pinned libmodbus 3.1.12, Linux ASan/UBSan/leak checks |
| Elixir 1.20.2 / OTP 29.0.4 | 137 passing checks: 4 properties, 133 tests | same pinned peer and native checks |

The suite asserts all eight functions, readback and remote exceptions; 1,000
sequential operations; 100 open/close cycles; 32 concurrent callers; and ten
cycles each of timeout, peer close and malformed response. Final owned sockets,
contexts, mappings and containers are zero. A separate malformed peer exercises
invalid frames; the independent C peer is not presented as an injected simulator.

That cohort executed the Python version of `test/interop/run_software.sh`
and ExUnit. The current shell entry point executes the Mix task. The native protocol peer is C; the
production client is BEAM TCP. These results do not validate the
[WMB.07 Mix tasks](../specs/WMB.07-native-build-and-software-evidence.md).

## Requirement evidence

| Contract | Concrete asserting sources |
| --- | --- |
| S01 / D01–D04 | `boundary_test.exs`, `value_test.exs`, `connection_test.exs`, `compatibility_test.exs` |
| S02 / V03–V05 | `codec_test.exs`, `stream_fault_test.exs` |
| S03 / C03 | `lifecycle_test.exs`, `connection_test.exs` |
| S04 / I01–I06 | `compatibility_test.exs`, `runtime_integration_test.exs`, `mapping_test.exs` |
| C09 / V11–V12 | `test/interop/modbus_test.exs`, `test/software/lifecycle_stress_test.exs` |

Unqualified filenames above are under `test/wotex/modbus/`. The receipt contains
exact source and fixture hashes. The tests compare actual public API/peer
outcomes with expected projections; a fixture ID alone is not acceptance.

## Package and ongoing validation

The developer gate is `WOTEX_PATH_DEPS=1 mix check --no-retry`, covering
warnings-as-errors compilation, formatting and behavioral tests. Static checks,
coverage, docs and the candidate-archive consumer run as explicit release lanes.
That gate description and the receipts and gate results recorded here predate
the full standard gate that `mix check` now runs, as described in
[WMB.08](../specs/WMB.08-release-candidate-dossier.md).
`bin/check_archive.exs` builds exact core, Runtime and Modbus archives, installs
them through an isolated signed Hex registry alongside the exact locked public
dependencies, verifies an all-Hex lock and archive digests, and executes direct
and Runtime protocol behavior without checkout BEAMs. Each execution prints the
three archive digests and consumer-lock digest; those values remain bound to that
run rather than being silently adopted by this document.
At P07 commit `e016cac24b7891e732e97e25bc219b010137e678`, the complete
latest-toolchain gate passed 160 checks (1 doctest, 4 properties, 155 tests),
excluded the 13 explicit software/hardware cases and reported 95.3% coverage.
Its archive consumer passed on both required toolchains with identical archive
and lock digests. Relevant source changes require fresh software and archive
evidence; a prior result cannot validate new code, package contents or tools.

The eight-function client, standalone and Runtime contracts are implemented.
WMB.07 Mix orchestration has committed-source task results on both toolchains at
its checked-in receipt revision. Separately retained P07 results cover the later
hard whole-VM opening interruption assertion on both toolchains at `e016cac`.
This evidence supplies neither a
published or publicly available release, stable API decision, external consumer
adoption, hardware result nor certification.

## Native command ownership

`test/software/command_test.exs` asserts real process-group cleanup on timeout,
owner death, TERM, output overflow and successful root exit, plus suspended
consumer output bounds and preservation of a separate owned group. The native
`test/interop/native/check.c` suite supplies eight standalone cases; the current
source passes macOS native and Linux ASan/UBSan execution. The lease cohort `56ac074` passed the complete
latest-toolchain gate with 145 checks. These first-party command fixtures are
not a protocol peer.

The Mix tasks use `test/support/software/` and assert source/manifests, real
reuse, failed commands, bounded output, readiness failure, active owner death,
opening owner death, hard whole-VM opening interruption and explicit failed cleanup in
`test/software/fixture_tasks_test.exs`. The software formatter records actual
test-finished names, requirement IDs and outcomes. Full P06 acceptance requires
committed-source task results on both supported toolchains. An unavailable daemon
still requires an explicit failed/unverified cleanup result; it cannot be
reported as successful removal or inferred from another passing case.

## Mix orchestration cohort

The [Mix software receipt](software-mix-v1.json) binds commit `ab69680` and its
exact tree/file hashes to actual Mix task runs on both supported toolchains.
Each lane executes 169 checks including native command/lease ownership,
independent libmodbus functions, 1,000 sequential requests, 100 connection
cycles, 32 concurrent callers, malformed peers and nested failure/cleanup
controls. Both test and peer processes exit zero; final native socket, context,
mapping and owned-container counters are zero. The receipt retains exact
per-case outcomes, fault log/result digests and dependency source digests.
Source cohorts remain explicit: a receipt does not automatically validate a
later source or wrapper change. Generic Python orchestration is absent from the
current task workflow. The checked-in receipt predates the hard whole-VM opening
assertion. P07 reran the task at
`e016cac24b7891e732e97e25bc219b010137e678` with source identity
`f77b3a13752483b708225a76cfb70be21ffd17674c43d2e6da26e89640ad8fff`.
Both Elixir 1.18.4/OTP 27.3.4.15 and Elixir 1.20.2/OTP 29.0.4 passed all 173
recorded cases, peer/test exits, zero-resource cleanup and exact-container
removal. The externally retained result SHA-256 values are respectively
`409a3e26e5abe4dbdfea86ec9749be06144e7cedbe75f65ba959399b7ad6590f`
and `1dd1d24aa480e2e5bb86335b9a2ca8b7af417a490d5e3f113ca3daaac6d5dd8f`.
Later verification changes require a fresh result identity. Unavailable-daemon
cleanup remains an intentional failed/unverified result rather than a passing
zero-resource claim.

## Register codec replay on 2026-12-19

At `9b70370e6e5b1ea529992e3467918e929fc3b9c9`, the native reference suite
for `packages/wotex-modbus` passed all seven tests in
`test/wotex/modbus/register_native_codec_test.exs` during
`mix check --base HEAD^`. The run used Elixir 1.20.2, OTP 29.0.4,
macOS 27.2.1 on `aarch64-apple-darwin`, Apple clang version 21.0.0 (clang-2100.4.1.1)
and rustc 1.97.1 (8bab26f4f 2026-07-14).

Commit `14f51f26118b8a77bff951ca2daeac267ca3933d` contains the same
Git tree as the tested revision.

For the [independent exchange case](../specs/WMB.11-independent-register-codecs.md),
the public codec caller observed the expected decimal values and refusals.
The capture checked the Host exit and release of its scripted driver before
replay. Each compiled reference processed both generations once frame by
frame and once as one stream. Across eight child processes, 48 input frames
produced 40 byte-identical replies. Each stop produced no further output
and a zero exit status.

| Generation | Input frames | Replies | Input stream SHA-256 | Reply stream SHA-256 |
| --- | ---: | ---: | --- | --- |
| 3 | 7 | 6 | `c30615348b306b1c5f263321c584e1ef6744ae5b4dd86addad173b4c60dcf4c0` | `94a4ed1696cb98be23a7a54514a64ddaa34564ba51d639bff3a2b01bcdb75475` |
| 4 | 5 | 4 | `646d147f9719563ebfb10c3b5c17165993a8c4d2839f0454b8eaae01677bb1e6` | `dc9b158e69c7ed945ce273e9f9b4e09aa7c01352ff043d8226ec1430bb85c4dd` |

| Recorded item | SHA-256 |
| --- | --- |
| C++ executable | `23a2e10f8a66a6afc7a5dfb6ec6c623e2afccf2a69c7ec20ffa207c94112ff57` |
| Rust executable | `c4b85b78c3d69d732f498c5d069120432dd670b1c72a77b917c3a6e61c5c9e1a` |
| `reference-build.json` | `1440a9f37c97b612a474b38fbb93df931ef0f2a7921e5bf4a8eb1e5224e01a18` |
| `reference-exchanges.json` | `b1b4045ec8ddf20e494f5ffe402aec464c8fd86608cfead4cfce3e7f4efff523` |

The exchange receipt identifies the build receipt by digest. Independent
checks matched its ten native source inputs and sixteen host and test inputs
to the commit, plus six Runtime BEAM files and both executables to the
tested build. These identities apply to this run. Each replay captures
the budgets actually written by the Host.

The package gate separately installed core, Runtime and Modbus through an
isolated local Hex registry. The replay used the repository build. Neither
check qualifies a production driver, immutable deployment, resource limits,
descendant cleanup, physical equipment or consumer workload costs.

## Installed Host replay on 2026-12-19

At `a879c6e14230bc5d1c6f0f60a20576bd90d209f9`, the [installed Host check](../specs/WMB.10-process-codec-owner.md)
for `packages/wotex-modbus` captured both generations in a fresh Hex
consumer. The Host and the scripted driver stopped before the consumer
exited. The checkout and installed captures ran separately. Both produced
the exact stream lengths and digests in the table above, including the
remaining budgets and LF framing. A future capture must use its own bytes.

The macOS 27.2.1 runs used Elixir 1.18.4 with OTP 27.3.4.18 and Elixir
1.20.2 with OTP 29.0.4. Each passed 208 ordinary cases with 21 tagged
cases excluded, 45 focused cases in
`test/wotex/modbus/{archive_inputs,register_codec,register_process_host}_test.exs`
and one installed exchange in `bin/check_archive.exs --emit-exchange`.
All three archive identities, the consumer lock, the module inventories
and both request and response streams matched across toolchains.

| Archive | Files | Modules | SHA-256 |
| --- | ---: | ---: | --- |
| `wotex` | 29 | 18 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_runtime` | 51 | 49 | `38bdd8090487b7d4cf0fb6570f1f7d0ea0f43ff508c1998747aaa3b557f82947` |
| `wotex_modbus` | 28 | 18 | `b6b76f20ae575759a800920d8a7b08ab08f4271b63f573942b3067776c3b9698` |

The current toolchain also passed all eight native reference tests in
`test/wotex/modbus/register_native_codec_test.exs` during
`mix check --base HEAD^`. The target was `aarch64-apple-darwin`,
with Apple clang version 21.0.0 (clang-2100.4.1.1) and rustc 1.97.1 (8bab26f4f 2026-07-14).
The executable digests matched the earlier table. Each capture supplied
eight playbacks across the two languages, two generations and two input
patterns. All 16 processes returned exactly 80 replies to 96 input frames
in total and exited successfully after stop.

| Recorded item | SHA-256 |
| --- | --- |
| Installed consumer lock | `acdfe45922d2119ad83985703a2d31307522e55158a7a4923719b58fd5f6bc46` |
| `reference-build.json` | `02b6c18d7e905edbcb2bc3a0cfbe3f3491a05625d7b3119a91cde6ec9ab64c8d` |
| `reference-exchanges.json` | `36584f92109712bc0b63d7c804452b822b64ea611c6c84de9ce9d8eff04e263a` |
| `reference-installed-exchanges.json` | `bf3057d117f0ed87bfa4f00fc74e2e37ebbbe736b6fea7fb3068ab8a564743e1` |

Both exchange records identify the same build receipt. Separate checks
matched all ten native source files and twenty Host and test files against
the commit, then compared both executable files and six Runtime modules
with their recorded hashes. The installed record additionally identifies
85 compiled modules checked in the fresh consumer. No scripted admission
authorized an executable. Production custody, resource enforcement, loader
closure, device behavior and consumer costs remain unqualified.

## Startup and installed controls on 2026-12-19

At `fafcb6368face2e121e000688d2b07558f262366`, the
[installed Host check](../specs/WMB.10-process-codec-owner.md) in
`packages/wotex-modbus` ran on the three toolchains below. Each ran
`mix test --seed 0 --warnings-as-errors` and repeated
`test/wotex/modbus/{archive_inputs,register_codec,register_process_host}_test.exs`
with the same options. The ordinary count includes one doctest,
four properties and 218 examples. The 21 excluded tests cover other
profiles. The Linux container had no external network.

| ARM64 system | Elixir | OTP | Ordinary | Focused | Installed consumers |
| --- | --- | --- | ---: | ---: | ---: |
| macOS | 1.18.4 | 27.3.4.18 | 223 | 60 | 3 |
| macOS | 1.20.2 | 29.0.4 | 223 | 60 | 3 |
| Linux | 1.20.5 | 28.5.0.10 | 223 | 60 | 3 |

Each row used `mix run --no-start bin/check_archive.exs --emit-exchange`
once with fresh builds, then with `--candidates` for the macOS and Linux
sets separately. All nine installations used private Hex registries.
All 109 ordinary files matched the commit in name, mode and bytes.
All ten metadata fields per package matched after sorting the file list.
Member orders differed between platforms. Each set kept its own archive
and consumer lock digests.

| Input | macOS SHA-256 | Linux SHA-256 |
| --- | --- | --- |
| `wotex` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` | `6144d541b9545180ac57e3fd32dc0c67574ebf95a9fc3684a0c4d859ccba46f3` |
| `wotex_runtime` | `9dcd516de1721a01fc66dd6cbb6715385deb72753353b53953282fc0c9e3f1db` | `2cca0e4ab1144e77037f45e154d7ea6dcfdc90b66de6019161bd9404572d8de8` |
| `wotex_modbus` | `2bc874c5d64ee5b423f38a6f4e5cd28f97a0ded4b3f4c3385edec326950825fb` | `ce320053dff50d1633af74c0630442de292eb1dc73416de3c341bc315c051c6e` |
| Consumer lock | `a3bb47b76a250be81e4c6ebf8b3fe3959b23543b1f59c8095207b8f230715cfa` | `57cf1c201d10aed49e287e232bf9a54a41f471cdc82c3523355c6eaca2788f3f` |

The consumer checked 18 core, 49 Runtime and 19 Modbus modules in each
installation. Advancing the clock to the startup ceiling during admission
left the driver unclaimed. After a successful replacement and decode, a
paused Host retained one readiness call and one stop. The other 126 callers
received `overloaded` before resume. The driver observed one stop and one
local release. Separate source tests held the first clock callback or
admission past the elapsed cutoff, tested a shorter Context deadline and
checked clock reversals before claim and before hello.

Each installed capture contained seven writes and six replies for
generation three and five writes and four replies for generation four.
All four byte streams matched the digests in the register codec replay
table above. The full macOS package gate also passed all eight native
reference tests, including the sequential and coalesced replays of the
checkout and installed captures through both C++ and Rust. The build
receipt covered ten native sources, 21 Host and test inputs including the
new control module, six Runtime modules and both executables.

| Record | SHA-256 |
| --- | --- |
| `reference-build.json` | `45b72becf25e7447b6617ab323cbec0413149439f93924fd6d60eda4dfea3293` |
| `reference-exchanges.json` | `5b875ce3de1b6afb559179364f4fbfe36e598a9ba10a5f1610284eda97416f82` |
| `reference-installed-exchanges.json` | `f0df31138a6acc83261925e6a0165d5078ba62a4643bd9139f130926b595d341` |

The scripted driver did not launch these reference executables. The
consumer supplied synthetic admissions. Production deployment, native
custody, resource enforcement and real device behavior remain unqualified.
