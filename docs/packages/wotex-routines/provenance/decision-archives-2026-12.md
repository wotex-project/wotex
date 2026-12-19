# Installed decisions after conditional path validation

On 2026-12-18 two independent consumers checked the extracted archives
from `packages/wotex-routines` at commit
`7492a410abbec06df1f76a86a050c830dfb6fec9`. The command ran on Elixir 1.20.2
and Erlang/OTP 29.0.4.

Commit `654afd3653d3ed1a47dfe49f2aca1ee0071bda50` contains the same
Git tree as the tested revision.

```sh
mix pkg wotex-routines run --no-start bin/check_archive.exs --decision-consumers --decision-time-consumers
```

The [source and journal profile](../decisions/verified-decision-archive-profile.md)
defines the resource and time cases. Each baseline includes the passive-load
and public-query case. The time baselines repeat the resource cases.
All four baselines passed without exclusions or skips. Each mutated verifier
ran in a fresh VM and failed at an assertion. There were no harness errors.

| Consumer and suite | Baseline cases | Faults detected | Cases per fault | Failed assertions |
| --- | ---: | ---: | ---: | ---: |
| `source` | 41 | 13 | 40 | 64 |
| `journal` | 41 | 13 | 40 | 64 |
| `source/time` | 59 | 8 | 25 | 51 |
| `journal/time` | 59 | 8 | 25 | 52 |

The resource checks cover the five JSON bounds and complete decisions.
The additional time cases cover negative members, inclusive freshness,
exclusive expiry, fractional floors, retained history, uncertainty,
elapsed generation and integer-domain cuts. The [path regression](../specs/verified-decision-v1.md#exact-conditional-paths)
has its own native tests. The archive result covers the selected decision
matrix. It establishes no production journal transaction, physical effect or
general bound on verifier work.

## Reproduction inputs

The three package archives were common to both consumers. Each extracted
project resolved the same dependency lock. File paths are relative to the
Routines package at the commit above.

| Input | SHA-256 |
| --- | --- |
| `wotex_routines` archive | `50015ed4ac27aa3f47eb792c7130a78077efd9c9d2c4953a865cfb54cf95b369` |
| `wotex` archive | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` archive | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| Consumer lock | `3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb` |
| `bin/check_archive.exs` | `9d8e367ab9486e5badb1e8647613e4483904669f189ace7a9f01e65b18296c94` |
| `bin/decision_consumers.exs` | `41cfbede69f1bd57ce4b34eebd780161afe79e2885283faf4521edab6edeb80f` |
| `test/support/archive/decision_identity_consumer.exs` | `b54caf87379412ddaa2c4e02c93ef6f627bdfed5315985318f839d5147305248` |
| `test/support/archive/decision_inputs.exs` | `290d1492e7ab82e599badbe44d764e629f2bf021fa1b2ee68b0c4fe2a3629109` |
| `test/support/archive/decision_journal_bounds_consumer.exs` | `b15a29e0f718476f1f79e3d5f88d41b0fc4df26994f7cecdb1a64900681fba02` |
| `test/support/archive/decision_journal_consumer.exs` | `6ea2c462acc390bcaec1c1838d89bcea5754d2908f01c59a7d155e782c1a2cb2` |
| `test/support/archive/decision_journal_oracle.exs` | `132d1caa08b8a35037e1fb881e5026fab8ed03aa23775165fd818113bb5a5f70` |
| `test/support/archive/decision_journal_time_consumer.exs` | `626c5c8f286ec99fa4740132efded27ec811f0e04b4eea7c2ec9f356e48cc5dd` |
| `test/support/archive/decision_mutation_consumer.exs` | `ed1c256161872e26d429e9c7252d3ab4ef10fa12cb047abd0f565e716cf15dd3` |
| `test/support/archive/decision_source_bounds_consumer.exs` | `229957b03655cd93e80ab899f6aac09dead1c615cd296837b0c49197d1b192aa` |
| `test/support/archive/decision_source_consumer.exs` | `cba46bf172b55b586e0427991f297d211943a8182f0fb79031cd0177266d3fb8` |
| `test/support/archive/decision_source_oracle.exs` | `2a40fe283bcf1cea0d6b13fc63123254ec9af565bb768cb1350e2972ed339e3e` |
| `test/support/archive/decision_source_time_consumer.exs` | `fa959bcf6c34bbe7d8322f40674864ae968d4bc1cc461c341cb362c63a7534e5` |
