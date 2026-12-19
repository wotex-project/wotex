# Checking retained searches against current inputs

On 2026-12-19, `packages/wotex-routines` at
`52756f24aa5ec21a6953143c69045398e7ead580` ran the
[completed search checks](../specs/WRO.04-analysis-correspondence.md#checking-a-completed-search)
on macOS arm64. Each toolchain passed 394 package tests and a focused
rerun of 58 of them. All 11 cases in each extracted consumer passed.
Neither run skipped or excluded a case.

## Results

The package tests exercised all four queries under both Boolean literals
and both Time grammars. A valid binding could accompany a timeout or
undercount. The new comparison required the exact completion and graph
counts. Changed selections, including a different compiler, mapping or
installed behaviour, required current evidence. The checks compared
limits at the boundary and one below it, even after recomputing the
affected digests.

The installed consumer checked ten selections through ExMaude 0.5.0 and
Maude 3.5.1 per toolchain. Each supplied a native result and a separate copy
decoded from JSON. The consumer obtained the Program, scope and request
independently of the retained copy.

| Query | Selections per toolchain | States | Labelled edges |
| --- | ---: | ---: | ---: |
| `proposal-prefix@1` | 2 | 3 | 5 |
| `receipt-prefix@1` | 2 | 12 | 37 |
| `satisfaction-prefix@1` | 2 | 14 | 45 |
| `delay-prefix@1` | 4 | 20 | 68 |

The delay cases used both literals for each pair of pause and budget
values, 2 and 4 or 100 and 1000. Each of the ten results passed again
after the consumer checked the following refusals.

- Removing one state or one transition preserved binding equality but
  failed the completion comparison.
- Replacing any one of the eleven request subjects failed validation
  against the current inputs.
- Changing the clock generation, executable digest or total budget
  and rebuilding its subject left the saved result stale.

## Deliberate changes

Each suite first passed in its original form. Each change then ran in
a separate VM. All 73 changes on each toolchain caused test assertion
failures. The final column counts failing tests across the changes
within a suite.

| Suite | Original tests | Changes detected | Failing tests |
| --- | ---: | ---: | ---: |
| Completion | 7 | 19 | 22 |
| Satisfaction model | 4 | 10 | 11 |
| Satisfaction paths | 7 | 10 | 13 |
| Receipt paths | 8 | 8 | 24 |
| Delay model | 2 | 10 | 10 |
| Delay paths | 7 | 10 | 30 |
| Kernel | 17 | 6 | 21 |

The completion suite detected each omitted subject, each relaxed bound
on states, transitions, depth, model bytes or output bytes, both relaxed
graph counts and acceptance of an incomplete execution.

## Installed inputs

Each consumer checked the archives, 366 installed modules and installation
files before and after the cases.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` | 117 | `2839b30e6f696fbe987e55ed0ba7c439014176cc597ffecc3e4b8e6ed977964d` |
| Consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| Installation on Elixir 1.18.4 and OTP 27.3.4.18 | 389 | `7b4726e605ef97dba123319209b3f985862fe170aa3d57748ea3e37fac294e2b` |
| Installation on Elixir 1.20.2 and OTP 29.0.4 | 389 | `c45fae604490e05d6b7d41fc9932de244d3c001df32924da6b5e99423e5d27fc` |

## Reproduction

Use an isolated build for each toolchain with cached dependencies.
From the repository root, set `MAUDE` to the absolute path of the
inspected executable and run the following in Bash.

```bash
set -e
export HEX_OFFLINE=1 MIX_ENV=test EX_MAUDE_BUILD_CNODE=0
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines test \
  test/wotex/routines/{analysis_completion,analysis,analysis_result,model,receipt_model}_test.exs \
  test/wotex/routines/{satisfaction_model,delay_model,delay_trace,satisfaction_trace}_test.exs \
  --warnings-as-errors --seed 0 --trace
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
for suite in completion satisfaction satisfaction-trace receipt delay delay-trace
do
  mix pkg wotex-routines run --no-start bin/check_correspondence.exs "--$suite"
done
mix pkg wotex-routines run --no-start bin/check_correspondence.exs
```

The check compares data against regenerated inputs. It cannot establish
who created a retained record, prove that a search ran, reproduce timing,
grant admission or establish a physical effect.
