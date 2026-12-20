# Admission and installed execution

The [optional admission contract](../specs/WRT.04-implementation-admission.md)
passed the local value checks and the installed consumer checks below. A
consumer still supplies a trusted verifier, permissions and a deployment.
Loading a descriptor alone starts nothing.

## Inputs

The Runtime consumer used `packages/wotex-runtime` at commit
`938b498ecf6f94ae1c3384c31a74f9a5a2f2d857`, Git tree `7159dfefc1d2c218378c782b1a9fe5d95f701a24`.
Its core library was `packages/wotex` at the same commit, Git tree
`d4d9836ac4f949aa98b040bb7547f3d46060233c`. Both packages declare version 0.1.0.
The two pairs below are local Hex candidates built at
`5cf113e5faa871e9af33fffe29698bb135b86304`. For each tarball we
checked the SHA-256, the inner Hex checksum, member types and uniqueness,
and compared every unpacked file with its Git blob at the consumer commit.

| Builder | Runtime SHA-256 | Core SHA-256 |
| --- | --- | --- |
| Linux | `6486f3873fec9bb7cf945e7eafa50648391b9e6bd2e3eb753fc293bbc2780766` | `baf76ef1aec86ce4968bc55939375a74cc6e8a17ff5453bec9aab22b1aa7a9c8` |
| macOS | `bbfb52c32add7b1be7e55e205e05f14a5be85cd68cd3e6f72ad95ea49de85443` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |

Both builders shipped the same 51 Runtime files and 29 Core files. The
[inventory method](installed-execution-2026-12.md#archive-replay) gave
`78aefbc0bdd711dd883490551988c2ce1853b8a1298ed569cfb03087de220831`
for Runtime and
`9e94ed60a6449b6444df4f7499b44f40b3103a68ab4c5e6a44b5b104db617d91`
for Core. The consumer lock in all nine installations had SHA-256
`ed41f04d85c5ab5aeaf124bb2223d5880b0b95650a745cb6f6b7b94ad40f0845`.
It resolved Decimal 3.2.1, ExJsonSchema 0.11.5, Jason 1.4.5 and Telemetry 1.4.3.

## Replay

Run each pair from `packages/wotex-runtime` in a fresh directory with
an offline Hex cache. Provide absolute paths and both digests from the
same row. For the reference check, use the Core archive from the host's
own builder. Each run checked the installed source inventory, helper
digests and application boundaries.

```sh
env -u WOTEX_PATH_DEPS -u WOTEX_CORE_ARCHIVE HEX_OFFLINE=1 \
  elixir bin/check_package.exs \
  --archive "$RUNTIME" --sha256 "$RUNTIME_SHA256" \
  --core-archive "$CORE" --core-sha256 "$CORE_SHA256"

env -u WOTEX_PATH_DEPS HEX_OFFLINE=1 WOTEX_CORE_ARCHIVE="$CORE" \
  elixir bin/check_reference_consumer.exs
```

All counts are passes with zero exclusions. Each 26-case suite comprised
nine admission and update cases, twelve lifecycle cases, three codec
cases and two dispatch and framing checks. The five reference cases
used the installed public interface for requests and subscriptions.

| Host | Elixir / OTP / Hex | Linux pair | macOS pair | Reference |
| --- | --- | ---: | ---: | ---: |
| Darwin 27.2.0 arm64 | 1.18.4 / 27.3.4.18 / 2.5.1 | 26 | 26 | 5 |
| Darwin 27.2.0 arm64 | 1.20.2 / 29.0.4 / 2.5.1 | 26 | 26 | 5 |
| Linux 6.8.0-147-generic AArch64 | 1.20.2 / 29.0.4 / 2.8.0 | 26 | 26 | 5 |

## Admission

Run the following selection from the repository root. All 32 cases
passed on each of the three toolchains.

```sh
mix pkg wotex-runtime test --warnings-as-errors \
  test/wotex/runtime/implementation_admission_test.exs \
  test/wotex/runtime/implementation_boundary_test.exs \
  test/wotex/runtime/implementation_encoding_test.exs \
  test/wotex/runtime/admission_consistency_test.exs \
  test/wotex/runtime/admission_limits_test.exs \
  test/wotex/runtime/admission_passivity_test.exs
```

- **A01–A03.** An isolated call trace saw the explicit Telemetry control
  and no process spawn or instrumented discovery, environment, file, port
  or Telemetry call during admission. Unrecognized hints were inert inside
  the extension map and refused at the top level. Tests covered closed
  fields, SemVer, Unicode, duplicate keys, 4,096 canonical encodings,
  forged structures and separate descriptor, registration and policy limits.
- **A04.** The installed consumer compared zero, one and two registrations
  and rejected a stale decision before starting a task. It verified the
  configured two signatures, scope, time, high-water mark and revocation
  before publishing the decision. Sixteen competing receipts at each of
  four versions yielded one winner per version. A separate race advanced
  to the highest accepted version. An abandoned writer left a visible claim.
- **A05.** The tests checked the tighter grant and registration ceiling,
  including exact values, zero and one over. A configuration callback that
  raised a marker returned a bounded error. Neither the inspected plan
  nor serialized admission errors revealed the marker.

The [Modbus deployment](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-modbus/provenance/installed-register-2026-12.md)
checked two immutable native decoders on Linux AArch64, including actual
access as the decoder user. The [BlueZ deployment](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-ble/provenance/provisioned-bluez-2026-12.md)
exercised both local pins and signed replacements against a private
service. Each binding checked the deployed bytes and retained custody
through startup. Neither test decision authorizes distribution. Other
targets, production roots, clocks, durable rollback storage and advisory
disposition need their own evidence.
