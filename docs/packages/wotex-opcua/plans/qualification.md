# OPC UA qualification runbook

The repository implementation is complete. This runbook records how to refresh
environment-dependent evidence without reopening source specifications or
mistaking a local checkout for a published artifact.

## Cohorts

Qualify the explicit software runner on the minimum and current Elixir/OTP
versions from `tooling/packages.yaml`. Record the exact runtime patch versions,
operating system, CPU architecture, compiler, CMake, Cargo and curl versions.
The native build supports Linux x86_64/aarch64 and macOS arm64; a receipt applies
only to the cohort that produced it.

Linux qualification runs both ordinary CTest and the ASan/UBSan/LeakSanitizer
tree. macOS runs the supported ASan/UBSan subset and must not claim
LeakSanitizer. A missing platform receipt is an evidence gap for that platform,
not an unimplemented source behavior.

## Build

From clean committed source, create a new absolute workspace and exact core and
Runtime archives from the same commit:

```console
mix pkg wotex hex.build --output /absolute/wotex-0.1.0.tar
mix pkg wotex-runtime hex.build --output /absolute/wotex_runtime-0.1.0.tar
mix pkg wotex-opcua wotex.software.build --workspace /absolute/new-workspace
```

The build must verify the pinned open62541, OpenSSL and yyjson sources, apply the
digest-checked SDK patches, compile the C helper and same-stack peer, build the
independent Rust peer from its exact lock offline after the allowed fetch, and
write `software-build.json`.

### OpenSSL release constraint

The [source contract](../specs/WOP.07-native-executable.md) pins OpenSSL
3.5.10 and rejects prerelease headers. [CVE-2026-72896](https://osv.dev/vulnerability/CVE-2026-72896)
affects the pinned source. A passing Method, Event or installed consumer
test cannot clear this audit. The [upstream advisory](https://openssl-library.org/news/secadv/20261229.txt)
recommends 3.5.11 and schedules the release for 26 January 2027.

When a fixed release is available, verify its tag, commit and archive
digest. Update the source manifest, both artifact descriptors, source
directory, CMake and C version checks, their tests and the specification
pins together. Rebuild in a fresh workspace and repeat all nine checks
below. Keep the existing audit policy and preserve earlier receipts with
their original inputs.

## Run

```console
mix pkg wotex-opcua wotex.software.run \
  --workspace /absolute/new-workspace \
  --core-archive /absolute/wotex-0.1.0.tar \
  --runtime-archive /absolute/wotex_runtime-0.1.0.tar
```

The run must pass the interop and software suites, native and sanitizer CTest,
Mix and Hex audits, the hash-locked pip audit, Cargo audit under the documented
loopback-only exception, the native OSV source audit, lifecycle stress and the
exact-archive consumer. Required peer, tool or audit absence is a failed cohort,
not a skipped pass.

Record the source commit; all three archive digests; corpus, adapter, peer and
lock digests; `software-build.json`, `software-run.json`, native audit and
archive-consumer digests; commands and exit statuses; operation counts; peer
resource counters; local process cleanup; and sanitizer results. Store
machine-local logs outside tracked source. Add only durable, reviewed receipt
summaries to executable evidence.

### Method and Event checks

The software run copies `test/interop/interaction_peer_test.exs` into
the independent archive project. Confirm that all three interaction
cases ran against the Rust server using the installed native client and
guardian. Keep the interaction test digest with the archive report.
For the ordered Event case, verify the independent Method counter as
well as the two reported Events. Input 101 exceeds the Action limit
of 100 and must leave the count unchanged. Subtracting 3 from 12
must increment it once. The result 9 exceeds the Action output limit
of 8, so the caller receives an error. Verify that both server resource
counts return to zero.
A successful baseline archive case alone does not establish this result.
The [Rust fixture notes](https://github.com/wotex-project/wotex/blob/main/packages/wotex-opcua/test/interop/rust_peer/README.md)
describe the Event-specific changes in the pinned test server. Keep the
same-stack C result separate from the independent peer observation.

## Published artifacts and devices

Registry publication, repository visibility, hosted-artifact adoption,
certification and physical server validation are separate maintainer actions.
Never change repository visibility, publish, tag or claim those results from
this runbook. An immutable released-artifact adoption test may consume an
already published version, but it cannot perform publication itself.
