# Two pending writes to one Property

On 2026-12-19, `packages/wotex-routines` at
`9f157f17a792ba76e229d05826461190f09f4285` ran the
[parallel model](../specs/WRO.04-analysis-correspondence.md#parallel-pending-projection)
and [path checks](../specs/WRO.04-analysis-correspondence.md#parallel-pending-path-correspondence)
on macOS arm64. Each toolchain passed 433 package tests, a focused rerun
of 150 and 13 cases in an extracted consumer.

## Model and concrete decisions

The independent outcome table supplied the expected edges. For each
ordered input pair and both Time grammars, the tests compared all
concrete cuts with the public Kernel and Collection@2. Each cut also
went through arbitration and the independent decision verifier.

| Inputs | Ordinary decision | States | Labelled edges | Cuts across both clocks |
| --- | --- | ---: | ---: | ---: |
| false, false | Coalesced | 25 | 217 | 434 |
| false, true | Conflict | 25 | 209 | 418 |
| true, false | Conflict | 25 | 209 | 418 |
| true, true | Coalesced | 25 | 217 | 434 |

That gave 1,704 comparisons per toolchain. On each installation,
ExMaude 0.5.0 and Maude 3.5.1 enumerated the complete state set and
checked the ordered input pair for every row. The consumer rechecked
each completion after a JSON round trip and rejected substituted
counts, bindings, policies and budgets.

## Paths

Each toolchain compared labelled replay with direct Witness replay on
426 shortest paths ending in the 217 equal-input and 209 opposing-input
edges. These checks used false/false with Time@1 and true/false with
Time@2. Seven policy choices on one concrete resume produced the same
Witness and seven distinct labelled and arbitration digests. A history
of 256 steps spent twice, once on each branch. The verifier rejected step 257 and
each one-unit reduction of a tight budget.

The nine-step case covered every pair, both clocks and all three claims
in the package. The installed consumer repeated the 12 combinations of
input and claim with its own Time@1 frames. It checked the direct
Witness, the nine decisions and these cumulative charges.

| Step | Event | Left | Right |
| ---: | --- | ---: | ---: |
| 1 | Manual | 0 | 0 |
| 2 | Prefer right | 0 | 0 |
| 3 | Hold right | 0 | 1 |
| 4 | Prefer right | 0 | 1 |
| 5 | Repeat hold right | 0 | 1 |
| 6 | Prefer left | 0 | 1 |
| 7 | Hold left | 1 | 1 |
| 8 | Cancel | 1 | 1 |
| 9 | Resume | 1 | 1 |

Replacing the repeated receipt at step five and recomputing the
Witness digest caused refusal in all 12 installed cases on each
toolchain. The selected contributors are candidates for the consumer.
The checks grant no admission and establish no physical effect or
operating system containment.

## Deliberate changes

Each suite passed unmodified and ran each change in a separate VM.
All 149 changes caused assertion failures on each toolchain. The last
column counts failed tests across the changes in that row.

| Suite | Original tests | Changes detected | Failing tests |
| --- | ---: | ---: | ---: |
| Parallel paths | 8 | 18 | 36 |
| Parallel model | 7 | 16 | 24 |
| Conditional paths | 8 | 15 | 36 |
| Condition model | 6 | 14 | 16 |
| Proposal paths | 7 | 13 | 31 |
| Completion | 7 | 19 | 22 |
| Satisfaction model | 4 | 10 | 11 |
| Satisfaction paths | 7 | 10 | 13 |
| Receipt paths | 8 | 8 | 24 |
| Delay model | 2 | 10 | 10 |
| Delay paths | 7 | 10 | 30 |
| Kernel | 17 | 6 | 21 |

Removing the receipt path check initially went undetected. Substituting
the other valid branch still caused a later state check to fail. The
test now also passes an out-of-range path and requires the label error
before receipt decoding. The table reports the rerun with this case.

## Installed inputs

Each consumer checked the archive contents, 372 modules and installation
files before and after the cases.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` | 128 | `b6a13af2774f87355edff93bf94ad310e9a9a8bc94e089c918d78d490f475ef5` |
| Consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| Installation on Elixir 1.18.4 and OTP 27.3.4.18 | 395 | `8c823346687dbcffae4dc95f3496c20b1e10c519cabf14bd59a4f97ad2e88c98` |
| Installation on Elixir 1.20.2 and OTP 29.0.4 | 395 | `d3ad70a468c562825b0973c75fa3508d99b54f8325d541fe3ea76759143a76fa` |

## Reproduction

Use an isolated build for each toolchain and set `MAUDE` to the inspected
executable's absolute path. Run these commands in Bash from the repository
root with dependencies cached.

```bash
set -e
export HEX_OFFLINE=1 MIX_ENV=test EX_MAUDE_BUILD_CNODE=0
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines test \
  test/wotex/routines/{parallel_model,parallel_cuts,parallel_trace,parallel_paths}_test.exs \
  test/wotex/routines/{condition_trace,delay_trace,proposal_trace,satisfaction_trace}_test.exs \
  test/wotex/routines/{model,condition_model,receipt_model,satisfaction_model}_test.exs \
  test/wotex/routines/{delay_model,analysis,analysis_completion,analysis_result}_test.exs \
  test/wotex/routines/{pending_collection,arbitration,decision,witness}_test.exs \
  --warnings-as-errors --seed 0 --trace
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
for suite in parallel-trace parallel condition-trace condition proposal-trace \
             completion satisfaction satisfaction-trace receipt delay delay-trace
do
  mix pkg wotex-routines run --no-start bin/check_correspondence.exs "--$suite"
done
mix pkg wotex-routines run --no-start bin/check_correspondence.exs
```
