# Installed BEAM bridge and endpoint recovery

On 2026-12-19, six consumer cases passed in each of nine installations
of `packages/wotex-matter` at commit
`30ae3afeba9237220a764759d348c77f3073a8c8`. They exercise the BEAM part
of [the bridge server contract](../specs/WMA.09-exposed-bridge-server.md)
using synthetic requests and explicit clocks.

## Packages and archives

Each builder ran `mix hex.build` with `WOTEX_PATH_DEPS` unset against
a fresh export of that commit. The two sets of Hex archives had different
outer bytes. The regular files in each pair matched the Git tree by path,
mode and content.

| Package directory | Git tree | Files | Loaded modules |
| --- | --- | ---: | ---: |
| `packages/wotex` | `87820b5d1a3e1632efb78c76cbe980d902654c40` | 29 | 18 |
| `packages/wotex-runtime` | `5e2c85d90aa34ff0ac05e25b19a630c2768bfea1` | 51 | 49 |
| `packages/wotex-matter` | `be8f592fc6a5e92be073d670dbf16c26dae97855` | 303 | 62 |

| Package | macOS ARM64 archive SHA-256 | Linux ARM64 archive SHA-256 |
| --- | --- | --- |
| `wotex` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` | `6144d541b9545180ac57e3fd32dc0c67574ebf95a9fc3684a0c4d859ccba46f3` |
| `wotex-runtime` | `38bdd8090487b7d4cf0fb6570f1f7d0ea0f43ff508c1998747aaa3b557f82947` | `46d2dc738924c17ebb5f5ed98f859e066f12e83f66ac5f8dc94d9d8de95cf56e` |
| `wotex-matter` | `1846407d1721359e049ccf5eaacb3e8dd73cd524980a67f387b40168c2a82cea` | `263066e14065de03c6ed3f70aa2a65b7b32f70c2a511135730872146ecebb0c6` |

## Tested installations

Each row used a fresh build, the three pinned macOS archives together and
the three pinned Linux archives together. The last three columns count
consumer cases passed in separate temporary Mix projects.

| Host | Elixir | Erlang/OTP | Fresh | macOS archives | Linux archives |
| --- | --- | --- | ---: | ---: | ---: |
| macOS ARM64 | 1.18.4 | 27.3.4.18 | 6 | 6 | 6 |
| macOS ARM64 | 1.20.2 | 29.0.4 | 6 | 6 | 6 |
| Linux ARM64 | 1.20.5 | 28.5.0.10 | 6 | 6 | 6 |

On each row, `mix test --warnings-as-errors` passed 389 cases and excluded
43. All three cases in `bin/archive_members_test.exs` passed with
`--no-start`. They exercised incorrect pins, wrong package identity, damaged
outer members and checksums, and missing, duplicate, altered or additional
inner files. The offline Linux guest included Git 2.47.3 and procps-ng
4.0.4 for the package's process tests.

The fresh installation ran `mix run --no-start bin/check_archive.exs` in
the package test environment. For each pinned installation the same command
took the following arguments, with absolute archive paths and the hashes
from a single builder.

```sh
--archive "$matter" --sha256 "$matter_sha" \
  --runtime-archive "$runtime" --runtime-sha256 "$runtime_sha" \
  --core-archive "$core" --core-sha256 "$core_sha"
```

All nine consumer locks had SHA-256
`f0d057b664755329c58f06df3df46c4c178b314c40e1d3fba677ec1d17de6219`.
`bin/installed/test_helper.exs` checked the compiled module paths and
source paths against the temporary project and the three extractions.
All three libraries remained passive before and after the cases.

## What the consumer observed

- After removing the light at endpoint 3, a saved snapshot restored the
  sensor at 4. Adding the light again allocated 5 and exhausted the selected
  range. Missing and overlapping records stopped restoration.
- A light Action, a sensor Property read and a light Property write passed
  through policy, input mapping, handler and result mapping in order.
  A denied fabric and a removed endpoint could not reach those handlers.
- Sixteen staged results held their slots until collection. A separate
  generation still made progress. Expiry retired a blocked worker, left the
  mutation outcome unknown and prevented replay.
- Approval receipts and replies were bound to the selected endpoint and
  generation.

These checks cover the public BEAM boundary. They establish neither
snapshot freshness nor a physical effect. The native store, installed SDK
executable, independent controllers, platform distribution and certification
need separate evidence under the [delivery plan](../plans/exposed-bridge-delivery.md).
