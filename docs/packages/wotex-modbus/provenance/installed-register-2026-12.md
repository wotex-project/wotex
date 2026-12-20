# Installed register decoders on Linux AArch64

On 2026-12-20 two independent native decoders and the trusted BEAM
decoder agreed on 1,792 calls per implementation in each of two
installed consumers. Changing the decoder kept the host, dependency
lock and installed modules intact. A scalar integer conversion lost
the packed-decimal validity check. The trusted BEAM path had lower
median startup and decode time than either native path on this runner.

This is an isolated engineering result. There is no independent
consumer cost threshold, production selection or distribution approval.

## Inputs

The source is `748d946923e8b0d81799ccc9983e585b1a211bef` at
`packages/wotex-modbus`. The two archive sets were built on Linux and
macOS. Both sets were installed and executed on Linux AArch64, kernel
6.8.0-147-generic, Ubuntu 24.04, Elixir 1.20.2 and OTP 29.0.4.
Each package tree below identifies the checkout used to run the check.
The separate SHA-256 columns identify the exact inputs to installation.

| Source | Git tree | Linux archive | macOS archive |
|---|---|---|---|
| `packages/wotex` | `d4d9836ac4f949aa98b040bb7547f3d46060233c` | `baf76ef1aec86ce4968bc55939375a74cc6e8a17ff5453bec9aab22b1aa7a9c8` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `packages/wotex-runtime` | `383e054c449aff415af49c111b1d16cab8787a6f` | `6486f3873fec9bb7cf945e7eafa50648391b9e6bd2e3eb753fc293bbc2780766` | `bbfb52c32add7b1be7e55e205e05f14a5be85cd68cd3e6f72ad95ea49de85443` |
| `packages/wotex-modbus` | `4d03fec5f995d47191d6d3b1ef4343f0b3ae9eb8` | `6bd53ef3dfd1d516453010a3ed44d3c64736f0abf3e5a2110edf9685f795d4f2` | `7825f0fa04cd4e2684ce7ac8d9a4e2245133d8c080b7e0908d3990c1ce2e4847` |

The owner implements [WMB.10](../specs/WMB.10-process-codec-owner.md)
1.3.2 with the [WMB.09](../specs/WMB.09-register-codec.md) 1.0.0
projection and the [WMB.11](../specs/WMB.11-independent-register-codecs.md)
1.2.1 references. The binding is `process-codec@1.0.0` for
`wotex.codec@1.0.0`, using WRT.04 and WRT.05 1.2.0 and WRT.06 1.5.0.
The configuration schema for `wotex.modbus.register-decimal@1.0.0`
has SHA-256 `4031c2bd3cb047835ded7c72e17f1be48f622e0f8f79bebcb564266358d6b430`.

| Object | SHA-256 |
|---|---|
| Workload and configuration matrix | `dbcd2b92c2bb5b3aca296e81823b337261cb4ac8735b68e1f38a0069adf06802` |
| C++ descriptor | `15d789fcc4f8393bf4ee0135e243b056c899fecba25389da5932bb015b51e23d` |
| Rust descriptor | `ad4a284b31aeeb9bf785fdbec689277b2420bf25941125d8e2ed2b8132b4e13e` |
| Build | `f8535f31c211661bbdf8931a45cd4a51e9ac17feb8140163b02e5887bde21120` |
| Payload | `4379c9468520d970f38e156f680ffd4cfae21169057f61cd41a10990f15cbd99` |
| Payload manifest | `2d0ecec13f7c4bbbee2e3c9d3cd40942e6cb1827e6fb0c3bab82d50ae5b9d483` |
| Transport | `d2bd0f15ea28a54b4ec3db39a02dde7d95107e03ca352d3308ad67a06d849407` |
| Closure | `fb75270ea50b565e355b05cb874da8d82b967b7323dc719b6e4697b6ee70f54b` |
| Assembly | `a885671fb7024b1c64c330fb6a48bc224aa96f554e64b0a5b4323d8342b1be25` |
| Deployment | `ea24bfcefe7bfbad263736e704c2070ad919d76e563122a9869a858dc629b59c` |

Each decision used scope `isolated-register-check`, local pin revision
`local.1`, policy revision `isolated.1`, enforcement
`isolated.register.linux.aarch64.1`, zero permission grants and an
exclusive cutoff of `1797819127885` Unix milliseconds.

| SHA-256 | Linux archives | macOS archives |
|---|---|---|
| Decision | `563d9b9f9bed9d817592166be91c2c61390c622c5188afaef16688486b378f01` | `78817143ad9c2f0c489fd83e18c26be2ac897e1116508f1280edef51869cbbdf` |
| Consumer lock | `1b68108fc175e0a7d49638bcd648cdbd6d5772d375355a82a4e955b24bcb271d` | `09e41240beae30648fd7f71879614f3fbd716e55a2be912472415f0b48708857` |
| Installed module inventory | `7504da19319a19ee902c2c54c7b961138d5bfe64792bcaa5b2587e701a81ec52` | `a7c51b0970834e12da76deab28de3f974212a3761eddd356ce65693c6a7e8f2d` |

## Check procedure

The [assembly inputs](../../../../packages/wotex-modbus/test/interop/register/linux.json)
pin the build image, compiler inputs and system components. With a
private offline Cargo cache and an empty disposable workspace, run the
following from the repository root. The command variables denote the
revision, build identity and assembly digest above and the paths
supplied by the operator.

```sh
mix run --no-start packages/wotex-modbus/test/interop/register/assemble.exs \
  --qualify --revision "$REVISION" --cargo-home "$CARGO_HOME" --workspace "$WORK"
set -- --package wotex-modbus --profile register-codec-reference \
  --target linux-aarch64 --revision "$REVISION" --artifact "$WORK/register.tar"
mix wotex.native.verify "$@" --json
mix wotex.native.adopt "$@" --cache "$WORK/cache" --json
mix wotex.native.adopt "$@" --cache "$WORK/cache" --json
mix wotex.native.closure --cache "$WORK/cache" --rootfs "$WORK/empty-system" \
  --target linux-aarch64 --artifact "wotex-modbus/register-codec-reference/$BUILD" --json
```

Two assemblies were byte-identical. Cache adoption and reuse agreed.
The closure of the two decoders and their custodian required no
external loader or shared objects. Qualification exercised 4,096
exchanges and the separate fault cases, including partial writes,
input contention, trailing output, expiry and child or owner loss.
A previous build could watch the same pipe twice during a single
poll. A local stress probe lost 375 replies in 500,000 exchanges.
The corrected implementation at `27ccd297c6deb481848939dc70ceceb7be210bf0`
lost none in 500,000 exchanges. The
[retained fault program](../../../../packages/wotex-modbus/test/interop/native/register_faults.c)
also checks uniqueness of every active descriptor.

The deployed copy and its parent filesystem were read-only, owned by
root. Each consumer ran as UID and GID 65532, with a private temporary
directory, three schedulers, no capabilities, no new privileges and
no external network. The package check used its isolated local registry.
Run the custody check against the deployed bytes, then run the archive
check once per independently pinned set in a clean source extraction.

```sh
elixir packages/wotex-modbus/test/interop/register/check_custody.exs \
  --assembly-sha256 "$ASSEMBLY_SHA256"
MIX_ENV=test mix pkg wotex-modbus run --no-start bin/check_archive.exs \
  --linux-register "$DECISION" "$DECISION_SHA256" \
  --candidates "$DIRECTORY" "$CORE_SHA256" "$RUNTIME_SHA256" "$MODBUS_SHA256"
```

Five custody runs passed for both decoders. Each run checked
the fixed launch sequence, framing, process limits and observed
cleanup. Before and after each run the decoder user could create a
private scratch file. That user could neither create a file in any of
four deployment directories nor open any of nine deployed files for
append. The custodian and decoder address-space ceilings were 16 and
48 MiB. All eight deployment mutations, four incorrect user and group
identities, an ambient launch and five malformed input selections were
refused. These limits apply only to the pinned reference binaries.

All 11 live checks passed for each set in each of three clean extractions.
The tables report the first extraction. The cases covered two independent
owners, caller and process loss, revoked and late results, a refused
replacement with continued service, a ready generation switch and
restart after confirmed cleanup. They verified the original lock and
88 installed modules spanning all three archives. No binding fallback,
host recompilation or dependency change occurred during replacement.

## Results

The [workload](../../../../packages/wotex-modbus/test/interop/installed_register/workload.json)
combines widths one through four, two byte orders, two word orders,
two sign conventions and four scales. Each of the 128 configurations
runs seven cases twice at concurrency one. Each decoder returned 960
exact decimals, 512 invalid inputs, 256 unsupported formats and 64
unsupported values. The scalar control returned 1,152 integers,
including 192 invalid decimal nibbles, 192 invalid values and 448
unsupported types.

Times are p50 / p95 / maximum in nanoseconds for the first clean run.
Throughput divides calls by accumulated decode time and excludes setup.
Native memory adds separately observed resident high-water marks
for the custodian and decoder. They can occur at different times.
Shared VM high-water marks were 143,224,832 bytes for the Linux set and
138,448,896 bytes for the macOS set.

| Archives | Implementation | Startup (ns) | Decode (ns) | Calls/s | Native bytes |
|---|---|---:|---:|---:|---:|
| Linux | Scalar | 125 / 250 / 750 | 83 / 167 / 17,375 | 7,739,082 | 0 |
| Linux | BEAM | 421,841 / 570,801 / 1,082,852 | 666,803 / 815,972 / 1,313,105 | 1,538 | 0 |
| Linux | C++ | 5,678,136 / 8,568,059 / 13,139,343 | 969,767 / 1,339,314 / 3,104,843 | 1,006 | 1,363,968 |
| Linux | Rust | 6,321,021 / 7,428,456 / 8,030,466 | 996,934 / 1,226,437 / 1,730,070 | 1,001 | 1,413,120 |
| macOS | Scalar | 167 / 334 / 667 | 84 / 250 / 23,542 | 6,072,764 | 0 |
| macOS | BEAM | 395,215 / 472,049 / 1,163,227 | 662,261 / 796,513 / 1,171,477 | 1,555 | 0 |
| macOS | C++ | 5,798,262 / 7,414,205 / 11,309,476 | 972,807 / 1,205,894 / 1,792,904 | 1,026 | 1,363,968 |
| macOS | Rust | 6,251,685 / 7,175,075 / 7,767,419 | 984,849 / 1,217,311 / 1,567,984 | 1,014 | 1,413,120 |

OSV batch queries on 2026-12-20 returned no matches for the 22 locked
crates or the `nlohmann/json` 3.11.3 name and version query. The Ubuntu
24.04 source queries returned six matches for `glibc` 2.39-0ubuntu8.13,
five for `gcc-13` 13.3.0-6ubuntu2~24.04.2 and eleven for `binutils`
2.42-4ubuntu2.12. These counts do not determine applicability to the
static binaries. The decisions allow only this isolated software check.
Release remains blocked pending review. There were no exceptions.
