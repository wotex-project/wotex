---
spec:
  id: WMB.11
  title: "Independent register codec reference programs"
  status: accepted
  version: 1.2.1
  owner: wotex-modbus
  updated: 2026-12-20
---

# WMB.11 Independent register codec reference programs

Two separately written C++17 and Rust reference programs implement WMB.09
through WRT.06 `process-codec@1.0.0`. They do not link a WoTEx decoder, open a
device, load consumer code or authorize an operation. Their protocol uses stdin and stdout.
The optional R04 build adds a private startup acknowledgement. They are engineering reference executables;
passing their tests does not qualify a WMB.10 native enforcement driver.

## R01 — Source and build ownership

Each reference owns its parser, configuration verification, register projection
and canonical output. Shared inputs are the accepted contract/schema documents
and independently authored vectors. C++ uses the vendored nlohmann/json 3.11.3
header, SHA-256
`9bea4c8066ef4a1c206b2be5a36302f8926f7fdc6087af5d20b417d0cf103ea6`,
with its compatible MIT notice. Its first-party SHA-256 implementation follows
[FIPS 180-4, August 2015](https://nvlpubs.nist.gov/nistpubs/FIPS/NIST.FIPS.180-4.pdf)
and is checked against independent known answers; no certification claim.
Rust pins serde 1.0.228, serde_json 1.0.157, base64 0.22.1 and sha2 0.10.9.
Cargo.lock records its complete dependency cohort and archive checksums.
Cargo retrieves dependency sources and upstream notices into its external
cache; this repository does not vendor them. No WoTEx native admission derives
from those source pins.

Reference sources and test orchestration live under `test/native/` and
`test/support/`. Package-owned native descriptors distinguish the reference
profiles from the existing software peer. Builds record exact source, contract
and dependency identities, compiler/target and executable digest in a disposable
absolute workspace. No executable is committed or shipped in the normal package
archive. Tests add no default launcher or dependency-load side effect.

## R02 — Child exchange

The child accepts one hello, then sequential decode frames and stop.
Configuration must match the five-field WMB.09 grammar and its canonical
SHA-256 before ready. Contract id/hash must match the build's embedded contract.
Identity fields obey WRT.04/06 bounds and are echoed exactly. Decode budget is
`1..decode_ms`; seq begins at one and increases without wrap. Stop exits
successfully without a reply, including during startup. EOF exits without
inventing a result.

Read input in bounded chunks. Full frames including LF are at most 131,072
bytes; incomplete bytes leave space for LF. Process fragmented/coalesced input
in order without unbounded read-ahead. Apply WRT.06 JSON/node, flat-object, input
and Base64 expansion bounds. Reject duplicate keys, extra fields, BOM, raw
CR/LF, invalid Unicode, trailing bytes, floats/exponents, noncanonical Base64,
unsupported versions and direction/state substitutions. Protocol/configuration
failure exits nonzero without foreign text, downgrade, retry or BEAM fallback.

A valid decode frame produces exactly one canonical result or WMB.09 refusal
with unchanged seq/request id. Output is an inert decimal node, never a float.
The consumer host owns the original local deadline and actual memory,
privilege, immutable deployment and descendant enforcement.

## R03 — Reference evidence and qualification

Tests send real stdin bytes to compiled programs and validate raw canonical
output with public Runtime Wire and fixed expected vectors. Cover all widths/
orders, signed extrema, negative zero, scale normalization, refusals, repeated/
cross-instance output, Unicode request ids, frame cuts, coalescing, parser/field/
hash/version/counter faults and maximum/one-over bounds. SHA-256 checks include
empty input, abc and multi-block payloads. Errors/stderr expose no canaries.

Capture complete exchanges at the Host and scripted driver boundary. Exercise
two generations with different register orders, UTF-8 request ids, successful
decodes and deterministic refusals. Check literal results through the public
codec API. Observe the Host exit and resource release before launching either
reference. Send the original bytes, including hello, budgets, ids, sequence
numbers, framing and stop, to each program one write at a time and again as a
single stream. Compare all response bytes including LF. Stop must exit with
status zero and no further output.

The exchange receipt binds the request and response stream digests, counts,
languages and replay modes to the exact build receipt. Include the capture
harness, Host source and Runtime module identities in the build inputs.
A scripted driver uses synthetic enforcement decisions. Never use these
decisions to authorize a native process.

Repeat the same eight playbacks with the exact installed exchange from
[the consumer-owned Host](WMB.10-process-codec-owner.md). Run the isolated
Hex consumer to completion before launching a reference for its bytes.
Require all three installed module inventories to match the corresponding
application module names. Check the original request and response bytes
without normalizing the remaining budget. A different Host run may supply
a different budget. Never substitute the checkout exchange.

Keep this receipt separate from the checkout receipt. Record
`wotex.register-codec-installed-exchange@1` with its reference build
digest, candidate archive digests and member counts, consumer lock digest,
installed module hashes, stream digests, counts, languages and modes. The
receipt must contain neither the captured payloads nor local paths.

Supported native reference targets mean functional executable cells, not a
production enforcement profile. Record executed cells separately. Linux loader
closure, clean offline artifact adoption, escaped-descendant custody, memory/
privilege limits, consumer costs and physical devices remain separate programme
gates. Neither test presence nor a source build promotes those claims.

## R04 — Offline Linux reference assembly

Version 1.1.0 corrects the serde_json version in R01 to match Cargo.lock.
Stage the Rust executable as `register-rust` alongside `register-cpp`.
The previous build-directory path is private to Cargo. Recompute the build
and payload identities. No wire field or library dependency changes.

The `register-codec-reference` descriptor additionally defines an explicit
`linux-aarch64` assembly. Run from the repository root in an isolated
Ubuntu 24.04 build environment with GCC 13, Rust 1.97.1 and the locked
Cargo archives already available. Use the pinned image and matching
read-only system tools in `test/interop/register/linux.json`. The tooling
checks the installed compiler, linker, headers and runtime library inputs
before either language build. The image identity is an operator input.
The assembly does not fetch a missing toolchain or update the lock.

```sh
mix run --no-start packages/wotex-modbus/test/interop/register/assemble.exs \
  --revision "$REVISION" --cargo-home "$CARGO_HOME" --workspace "$WORK"
```

With `--qualify` before `--revision`, compile and run
`test/interop/native/register_faults.c` outside the payload. Use the same
exchange loop as the static custodian and a controlled local peer. Verify
one watch per descriptor and 4,096 consecutive complete exchanges after
the initial one. Observe bytes queued in a pipe smaller than a full frame
before interrupting the owner and, separately, killing the reader. Exercise
a silent peer, saturated output, diagnostics, a competing request, bytes
after a reply and an unterminated full frame. In every case require
retirement and reaping of the exact child. The harness has no authority
to launch a decoder or qualify a deployment.

Supply the full repository commit of the input snapshot. The workspace
must be a new absolute directory. Use a fresh Cargo home seeded from
the locked archives, match each checksum and reject a changed vendored
header. Compile offline. Version 1.2.0 adds the static
`register-custodian` and links the same startup restrictions into
both independent programs for R04 only. Include their exact first-party
sources in the build. The new payload requires a new approval.
The [custody check](WMB.10-process-codec-owner.md) owns the private
handoff. R03 keeps its standalone stdio programs.

Install all three static programs, package and
dependency notices, component versions, source digests and build record
in the declared payload. Keep compiler intermediates out of that payload.

Compute the canonical build identity from the admitted descriptor and
the actual source inputs. Verify the archive with the native artifact
verifier. Check the ELF closure against an empty system tree and require
all three exact AArch64 executables with no interpreter or shared dependencies.
Any mismatched input, missing notice, verification failure or unresolved
edge must prevent acceptance. Run twice in different fresh workspaces and
compare the payloads. Pass `--qualify` before `--revision` to do this,
admit the archive twice to an isolated local cache and reject a changed
executable, a different build identity and a missing notice inventory.

An adopter must independently select the exact
transport digest, review the advisory results and verify the deployment
before execution. Neither a reference build nor the ordinary R03 replay
supplies a WMB.10 execution grant.
