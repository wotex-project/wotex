# Replaying changing observations

On 2026-12-19, `packages/wotex-routines` at
`3dc60bedca59dc6bad1d351eaf69cbe9550a73b1` ran the
[conditional path checks](../specs/WRO.04-analysis-correspondence.md#conditional-path-correspondence)
on macOS arm64. On each toolchain, 415 package tests, a focused rerun
of 150 and 12 extracted consumer cases passed.

## What was compared

The model has eight states and 44 labelled edges. The tests reached
each edge from the initial state by a shortest prefix and compared the
full labelled replay with direct Witness replay. Each toolchain made
1,584 comparisons across the two Boolean literals, two Time grammars,
three comparison operators and three claims.

A true reading after a block proposed the write once. Later false and
unknown readings blocked the run without losing that proposal. Replacing
a false observation with an absent one still blocked the run but failed
the labelled comparison. Recomputing the Witness digest could not hide
that change. Other cases included exclusive expiry, an incorrect source
epoch, lost continuity, stale quality, a future receipt and a changed
snapshot under a reused id. A 256-step path kept its one proposal.
The next step and each one-unit budget reduction refused.

Each extracted consumer used ExMaude 0.5.0 and Maude 3.5.1 to check the
state set and fixed input. For each of the six operator and literal
pairs, it compared all three claims on this path.

| Step | Event | Observation | New proposals |
| ---: | --- | --- | ---: |
| 1 | Manual | Unknown | 0 |
| 2 | Resume | False | 0 |
| 3 | Resume | True | 1 |
| 4 | Manual | Unknown | 0 |
| 5 | Resume | True | 0 |
| 6 | Cancel | Unused | 0 |
| 7 | Resume | Unused | 0 |

All 18 comparisons per installation matched direct replay. Removing
the second observation and rebinding the Witness caused 18 refusals.

## Deliberate changes

Each suite passed unmodified and ran each change in a separate VM.
All 115 changes caused assertion failures on each toolchain. The last
column counts failed tests across the changes in that row.

| Suite | Original tests | Changes detected | Failing tests |
| --- | ---: | ---: | ---: |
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

The first local clock mutation survived a case that advanced every
frame together. The changed start time already caused a refusal.
Moving only the final observation by one millisecond isolated the
missing clock check. The table reports the rerun after adding that case.

## Installed inputs

Each consumer checked the archive contents, 369 modules and installation
files before and after the cases.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` | 123 | `c68f8c2770a07a20d11a9fc95550e7fd8c12610c48f6f651d8750fbc1e78726d` |
| Consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| Installation on Elixir 1.18.4 and OTP 27.3.4.18 | 392 | `41632aa8dfa8c8c729f916e3ec41de53c274fc8a439b8e4ecbc9e30739d9cc7f` |
| Installation on Elixir 1.20.2 and OTP 29.0.4 | 392 | `96c527cb3357db9c704e9c1df2d11d1d36eede21ba2a6ecf835a0c89df193ddd` |

## Reproduction

Use an isolated build for each toolchain and set `MAUDE` to the inspected
executable's absolute path. Run these commands in Bash from the repository
root with dependencies cached.

```bash
set -e
export HEX_OFFLINE=1 MIX_ENV=test EX_MAUDE_BUILD_CNODE=0
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines test \
  test/wotex/routines/{condition_trace,condition_model,model,receipt_model}_test.exs \
  test/wotex/routines/{satisfaction_model,delay_model,proposal_trace,delay_trace}_test.exs \
  test/wotex/routines/{satisfaction_trace,witness,analysis,analysis_completion}_test.exs \
  test/wotex/routines/{analysis_result,input_execution,transition,evaluation}_test.exs \
  test/wotex/routines/{satisfaction,time_basis}_test.exs \
  --warnings-as-errors --seed 0 --trace
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
for suite in condition-trace condition proposal-trace completion satisfaction \
             satisfaction-trace receipt delay delay-trace
do
  mix pkg wotex-routines run --no-start bin/check_correspondence.exs "--$suite"
done
mix pkg wotex-routines run --no-start bin/check_correspondence.exs
```

The `condition-prefix@1` projection assumes one manual original, one
comparison, one write and a fixed Time. It does not qualify the source
history or grant authority. The installed runs establish no physical
effect or operating system containment.
