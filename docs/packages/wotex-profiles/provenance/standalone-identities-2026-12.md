# Standalone profile identities and optional consumers

Version 0.1.0, 2026-12-19. Source commit `35cf09fd270a5a3f28d42132f12083e220b698e4`,
`packages/wotex-profiles` and the independent consumers in `packages/wotex-routines`.

Commit `e8ae53f6764fa56edb055c228c3df1bd9c9440e7` contains the same
Git tree as the tested revision.

On macOS arm64, Elixir 1.18.4 with OTP 27.3.4.18 and Elixir 1.20.2 with
OTP 29.0.4 produced the same archives, locks and outcomes. Before the fix,
an installed register reader without Routines could fail on OTP 27 when
computing an identity because `:crypto.hash/2` was unavailable. Profiles now
declares `:crypto` directly. No application callback or change to the digest
inputs was needed.

## Reproduction and observations

Run from the repository root on each toolchain with separate build trees.

```sh
mix pkg wotex-profiles test --warnings-as-errors
mix pkg wotex-profiles run --no-start bin/check_archive.exs
mix pkg wotex-routines run --no-start bin/check_archive.exs --profile-consumers --measurement-consumers
```

- The Profiles suite passed 81 tests on each toolchain. The current-toolchain
  package gate measured 95.7% coverage.
- Each industrial and research reader passed five tests. Each compiled extracted
  dependencies in their production environment, then used a separate VM for
  `mix test --no-compile --no-start --warnings-as-errors`. The checks located
  the installed beam and extracted source, checked the OTP application list and
  verified that Routines and ExCoveralls were unavailable. The reader computed
  raw and semantic identities, checked exact units, interpreted two channels
  and exercised the authoring CLI.
- The separate register consumer used a local TCP peer and interpreted counts
  and pascals with Routines absent. The pressure consumer retained the measurement
  even when a routine could not represent it. Each passed one test.
- Each industrial and research routine consumer passed five tests for scalar
  qualification, execution and edge history. The consumer without Profiles
  passed one test. Each isolated change to profile identity produced one
  assertion failure per family. Each changed signed rounding rule produced two.
  These were expected failures in the altered copies.

## Exact inputs

| Extracted archive | SHA-256 |
| --- | --- |
| wotex | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| wotex-runtime | `70b8d64576bce7f1b994161047d1c59dcb6e4f608e545233895ed7f5c987af9a` |
| wotex-profiles | `a93fa34caa6781973e8742244799a56b2aee3f8fe3e248c145b5feb54f9ec7cd` |
| wotex-continuum | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| wotex-routines | `b907e220c273912602f1f9af0f35f2180a48153d386f3bb0f8325aa337503e52` |
| wotex-modbus | `de9b0aaed44d9e6c718719495aada370d65e6a1d34f15a056ddba57edccfbeab` |

The Profiles checkout lock had SHA-256
`81fa7d37e96cb010eda091caa565cae1bf78f9a0f657d6a98027ef8eb97399fc`.
Consumers with Profiles resolved lock
`ed41f04d85c5ab5aeaf124bb2223d5880b0b95650a745cb6f6b7b94ad40f0845`.
The routine consumer without Profiles resolved lock
`3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb`.

The local peer and supplied profile data establish software behavior only.
Device correspondence, capture authenticity, admission and physical outcomes
remain consumer responsibilities.
