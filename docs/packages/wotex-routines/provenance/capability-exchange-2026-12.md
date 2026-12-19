# Capability exchange and effect evidence

Version 0.1.0, 2026-12-19. Source commit `367063bb712e6e73b1d25e73f5d8950cebb38545`,
`packages/wotex-routines` at tree `3ba27b8dfb59345da54e0df620b65243c28bbaec`.
The Routines, core and Continuum package trees were unchanged across the
checks. The selected scope is the closed v1 basis in
[WRO.01](../specs/WRO.01-capability-behaviour.md).

Commit `e1f95ff5971ccb4a91778c88f22f35aa34406a82` contains the same
Git tree as the tested revision.

## Results

The checks ran on macOS 27.2.1 arm64 with Elixir 1.20.2 / OTP 29.0.4 and
Elixir 1.18.4 / OTP 27.3.4.18. Each package suite passed 350 cases. The
current-toolchain full package gate passed all 15 checks at 95.5% coverage.
Each toolchain passed 20 source cases and 11 journal cases in separate
extracted consumers, including the 17 and 8 cases preceding the shared
procedure. The counts include composition tests outside the four rows below.

| Case | Executed inputs and observed result |
| --- | --- |
| WRO01-T1 | `test/wotex/routines/basis_test.exs`, `schema_test.exs` and `test/support/archive/basis_exchange_consumer.exs` reconstructed a sensor Property, Event, writable Property, slow Action and media Action. They checked operation, value, completion and effect roles and rejected missing security, lifecycle, evidence, timing, dependency or effect fields. |
| WRO01-T2 | The same consumer refused missing, changed and cyclic contracts. For 4 qualities × 3 replay classes × 3 continuity states × 2 epoch/sequence pairs, it checked all 72 round trips through Continuum. These preserved a pre-epoch instant, null receipt UTC, quality, value, units and source identity. The native suite also refused lossy fractions and year overflow. |
| WRO01-T3 | The independent conversion and derivation cases preserved the invalid sentinel and distinguished an epoch reset from a sequence advance. A derived expiry beyond a contributor, overflow, inexact rounding and voltage conversion to battery fraction refused. The exact affine conversion passed. |
| WRO01-T4 | `test/support/archive/journal_consumer.exs` retained the same charged original after an uncertain absolute write, cancellation and later evidence. A protocol response alone did not advance a reported-match sequence. Different Properties sharing an actuator conflicted before a one-group cut. Independent resources permitted selection. |

## Reproduction

Run in separate build trees on the two toolchains. Run the package gate on
the current toolchain.

```sh
mix pkg wotex-routines test --warnings-as-errors
mix pkg wotex-routines run --no-start bin/check_archive.exs --composition-consumers --host-consumer --continuation-consumers
mix pkg wotex-routines check --no-retry
```

| Input | SHA-256 |
| --- | --- |
| wotex | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| wotex-continuum | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| wotex-routines | `b907e220c273912602f1f9af0f35f2180a48153d386f3bb0f8325aa337503e52` |
| Consumer locks | `3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb` |
| `priv/vectors/wro-01.json` | `ccdb1037baf90790a9f691aa9216a92abd41ad27c6561faedc65042ae3c7881f` |
| `test/support/archive/basis_exchange_consumer.exs` | `86c5347efca4696572e270b0f75296f10b2a2a2aaf67bee635f8186b4e9b139a` |
| `test/support/archive/journal_consumer.exs` | `5e7a694f46465c1d0f2d1d6ea0d24bfb05ca0d14c61bbd62d0c0cb535628fce3` |

The exchange uses supplied contracts and caller-selected limits. These cases
establish value and accounting behavior. Installed clock trust, the consumer's
report qualification, authorization and any physical effect need independent
evidence.
