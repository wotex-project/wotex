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

The source is `27ccd297c6deb481848939dc70ceceb7be210bf0` at
`packages/wotex-modbus`. The two archive sets were built on Linux and
macOS. Both sets were installed and executed on Linux AArch64, kernel
6.8.0-147-generic, Ubuntu 24.04, Elixir 1.20.2 and OTP 29.0.4.
Each package tree below identifies the checkout used to run the check.
The separate SHA-256 columns identify the exact inputs to installation.

| Source | Git tree | Linux archive | macOS archive |
|---|---|---|---|
| `packages/wotex` | `d4d9836ac4f949aa98b040bb7547f3d46060233c` | `baf76ef1aec86ce4968bc55939375a74cc6e8a17ff5453bec9aab22b1aa7a9c8` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `packages/wotex-runtime` | `383e054c449aff415af49c111b1d16cab8787a6f` | `6486f3873fec9bb7cf945e7eafa50648391b9e6bd2e3eb753fc293bbc2780766` | `bbfb52c32add7b1be7e55e205e05f14a5be85cd68cd3e6f72ad95ea49de85443` |
| `packages/wotex-modbus` | `e4a566a22c6725613177ef1ba0b958ae7521f338` | `55ec8f80973db59d2e781bcd8a22659ec01b07c39a7d292981526cbbc14f9ace` | `c959468a0b03fb30c99a209227c7730c455c51ff254956569eb75728fdd54bc6` |

The owner implements [WMB.10](../specs/WMB.10-process-codec-owner.md)
1.3.1 with the [WMB.09](../specs/WMB.09-register-codec.md) 1.0.0
projection and the [WMB.11](../specs/WMB.11-independent-register-codecs.md)
1.2.1 references. The binding is `process-codec@1.0.0` for
`wotex.codec@1.0.0`, using WRT.04 and WRT.05 1.2.0 and WRT.06 1.5.0.
The configuration schema for `wotex.modbus.register-decimal@1.0.0`
has SHA-256 `4031c2bd3cb047835ded7c72e17f1be48f622e0f8f79bebcb564266358d6b430`.

| Object | SHA-256 |
|---|---|
| Workload and configuration matrix | `dbcd2b92c2bb5b3aca296e81823b337261cb4ac8735b68e1f38a0069adf06802` |
| C++ descriptor | `37863460dcbb67467a45468800f039b69db4aad16375304734de92a2fed420c7` |
| Rust descriptor | `d35ed0603e0824094cd3c7e70162ea7318082f4e0bcf43dd142965016caa1899` |
| Build | `f5623b06d48c482e63219502d6c111050634716c679ccde68669c625ee23f2ee` |
| Payload | `fec59b5c83e310b5a4a0afa23941cfa884737289f33909cecfb1357b80066852` |
| Payload manifest | `42ea4476d5fb3dc1439f6d4d75ddb7165f6d402c040c43258231438a8551e562` |
| Transport | `a16e2e8328ab735827c88294f03bf9a921ed8b51371a7f935d33a833216c2c60` |
| Closure | `d4dc312b918b9ff3618dd399d9fb8ad40d91982bf084291446649ea65207e693` |
| Assembly | `ed77b28b952eb382783cb073230ed35dcfded465c11ad4e53355856f07a15ca0` |
| Deployment | `ff87c715710452e288d84f65eb706588e981e448274ccce3e9e0f19fdcce2c69` |

Each decision used scope `isolated-register-check`, local pin revision
`local.1`, policy revision `isolated.1`, enforcement
`isolated.register.linux.aarch64.1`, zero permission grants and an
exclusive cutoff of `1797819127885` Unix milliseconds.

| SHA-256 | Linux archives | macOS archives |
|---|---|---|
| Decision | `96eedba0298ceb0937d04424b0b0ee1814780f1f02128d8852a21c8b6a6fbfbc` | `747849a8f6c5db3a09eb806cd38d8c86eab6ebbf6d725595e0635f59ce56c268` |
| Consumer lock | `f59fe54d2df90ee4179da994ebc3347d412752ee13011de99ed38bb1dc2e2db2` | `a1ea7958d0bddfc66c9a84ee24dbd929be149c23af41edf1d5b94162a7ebf698` |
| Installed module inventory | `a0aa837b75f411c0a9f46a94256483cd6e068189bff586b662969b2b8ae547d0` | `383a6f26279e4fa96633507c9773d45553a7bafbbed25000ada4d276ae254da6` |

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
The corrected implementation lost none in 500,000 exchanges. The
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
cleanup. The custodian and decoder address-space ceilings were 16 and
48 MiB. All eight deployment mutations, four environment changes,
ambient launch attempts and five malformed input selections were
refused. These limits apply only to the pinned reference binaries.

All 11 live checks passed for each set in two clean extractions
and a third repeat using a prepared dependency tree. They covered two independent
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
Shared VM high-water marks were 138,178,560 bytes for the Linux set and
141,479,936 bytes for the macOS set.

| Archives | Implementation | Startup (ns) | Decode (ns) | Calls/s | Native bytes |
|---|---|---:|---:|---:|---:|
| Linux | Scalar | 375 / 916 / 11,959 | 125 / 625 / 32,542 | 2,978,980 | 0 |
| Linux | BEAM | 387,210 / 463,752 / 4,243,226 | 651,711 / 849,170 / 10,866,752 | 1,524 | 0 |
| Linux | C++ | 5,150,187 / 7,168,279 / 9,729,956 | 964,754 / 1,172,296 / 2,029,134 | 1,047 | 1,363,968 |
| Linux | Rust | 5,132,938 / 6,144,484 / 14,903,353 | 944,545 / 1,125,755 / 1,968,591 | 1,068 | 1,413,120 |
| macOS | Scalar | 125 / 208 / 542 | 83 / 167 / 19,458 | 8,043,701 | 0 |
| macOS | BEAM | 376,252 / 440,794 / 985,755 | 647,252 / 790,878 / 1,758,133 | 1,575 | 0 |
| macOS | C++ | 4,955,812 / 6,699,861 / 10,192,375 | 938,338 / 1,165,338 / 2,105,133 | 1,068 | 1,363,968 |
| macOS | Rust | 5,174,605 / 8,836,370 / 12,223,468 | 963,795 / 1,414,964 / 2,923,262 | 1,008 | 1,413,120 |

OSV batch queries on 2026-12-20 returned no matches for the 22 locked
crates or the `nlohmann/json` 3.11.3 name and version query. The Ubuntu
24.04 source queries returned six matches for `glibc` 2.39-0ubuntu8.13,
five for `gcc-13` 13.3.0-6ubuntu2~24.04.2 and eleven for `binutils`
2.42-4ubuntu2.12. These counts do not determine applicability to the
static binaries. The decisions allow only this isolated software check.
Release remains blocked pending review. There were no exceptions.
