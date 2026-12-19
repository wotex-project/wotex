# Matching observations and unsent writes

On 2026-12-19, the [matching Fact model](../specs/WRO.04-analysis-correspondence.md#unsent-satisfaction-projection)
and [path replay](../specs/WRO.04-analysis-correspondence.md#satisfaction-trace-correspondence)
ran from `packages/wotex-routines` on macOS arm64. Each result in the
first two tables applies to both Elixir 1.18.4 with Erlang/OTP 27.3.4.18
and Elixir 1.20.2 with Erlang/OTP 29.0.4. No cases were skipped or
excluded in these runs.

| Change | Repository revision | Package tests | Focused tests | Installed cases | Checked modules |
| --- | --- | ---: | ---: | ---: | ---: |
| Model | `a1c94a0069951230b932f7add936e0b567aa7eec` | 380 | 70 | 11 | 366 |
| Paths | `387f434b3dc627afeba6aa5ec88092b98dc28153` | 387 | 77 | 11 | 366 |

## Observations and spend

An observation that already matches the requested Boolean can satisfy
the step before handoff. The tests compared all 45 labelled edges from
14 states against the public Kernel under both literals and both Time
grammars. That gave 180 concrete comparisons at each revision on each
toolchain. The independent graph also checked the expansion of all 34
schematic rules. The two terminal outcomes distinguish a proposal with
no spend from a reservation with one retained charge. Neither outcome
contains a handoff or a reported result.

The second revision replayed each labelled prefix against four claims
under the same literals and Time grammars, for 720 comparisons per
toolchain. A duplicate retained the original spend and unchanged step.
The exact 256-step path succeeded. The next step was refused. Rehashing
a substituted Fact, clock, reference or receipt could not qualify it for
the original path. Even a manual prefix without a satisfaction receipt
required the matching observation.

The installed consumer ran ExMaude 0.5.0 with Maude 3.5.1 and compared
the state set and source Boolean at both revisions. At the second it
also replayed both unsent outcomes, each with a duplicate, under both
literals and all four claims. Each result matched `Witness.replay/4`
and reproduced no violation. Removing the Fact and recomputing the
digest gave `unsupported_model_scope`.

## Deliberate changes

The first revision ran the model suite. The second repeated it and ran
the other three suites. Every change ran in isolation after its original
suite passed. Only assertion failures counted as detections.

| Suite | Baseline tests | Changes detected | Failing tests across changes |
| --- | ---: | ---: | ---: |
| Satisfaction model | 4 | 10 | 11 |
| Satisfaction paths | 7 | 10 | 13 |
| Receipt paths | 8 | 8 | 24 |
| Delay paths | 7 | 10 | 30 |

The model checks caught changes to handoff, matching, reservation,
spend, stopping and duplicate handling. The path checks caught changes
to Fact presence, value, freshness, source, replay, clock, snapshot,
duplicate handling, receipt stage and model scope.

## Installed inputs

Before and after the cases, the consumer checked the installed modules,
archive contents and complete installation digest.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` at Model | 116 | `298eccc7bff49d75b45af1279b9445b9d22cb7fb4b9ce03a1a13ec418d366c98` |
| `wotex_routines` at Paths | 117 | `e0b2bc2554fa311ec91aac7bdf31d4704e2ef8f2aee923bdd582616bd524d834` |
| Consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |

| Revision | Elixir | Installation files | Installation SHA-256 |
| --- | --- | ---: | --- |
| Model | 1.18.4 | 389 | `a39ecf35a4f10b441ae75b22970de2481bec9dcfe1e928baf5054c4b7ce4f9e2` |
| Model | 1.20.2 | 389 | `75eebd35034807aed6375724989dfea583ec757abea55294dd52d38e99f015be` |
| Paths | 1.18.4 | 389 | `af5913e853af1ad5e84d8eaf963f1f7027bdb59fed98efe253596c11c9daf32b` |
| Paths | 1.20.2 | 389 | `50abedb79abf6fc7f29b36c56b5de18dba9c50dc270dea1dd6c5e6894fb26706` |

## Reproduction

Use an isolated build for each toolchain with the dependencies cached.
At each revision run the following from the repository root with
`MAUDE` set to the absolute path of the inspected executable.

```sh
export HEX_OFFLINE=1 MIX_ENV=test EX_MAUDE_BUILD_CNODE=0
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
mix pkg wotex-routines run --no-start bin/check_correspondence.exs --satisfaction
```

The focused suite used `satisfaction_model`, `satisfaction`, `receipt_model`,
`delay_trace`, `analysis`, `model`, `witness` and `input_execution_schema`
under `test/wotex/routines/` with the `_test.exs` suffix. The second
revision added `satisfaction_trace_test.exs` and ran the correspondence
script separately with `--satisfaction-trace`, `--receipt` and `--delay-trace`.

These checks assume the named frozen input. They establish no device
effect, consumer admission, operating-system containment or safety
outside the declared graph.
