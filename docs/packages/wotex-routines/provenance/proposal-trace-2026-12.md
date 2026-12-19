# Checking a proposal before handoff

On 2026-12-19, `packages/wotex-routines` at
`3cc99165d4405bbd363a5379a574d636a219b155` ran the
[proposal path checks](../specs/WRO.04-analysis-correspondence.md#proposal-trace-correspondence)
on macOS arm64. Each toolchain passed 401 package tests, a focused rerun
of 88 of them and all 11 extracted consumer cases.

## What was compared

The three-state model has five labelled edges. The following event
sequences each cover a different last edge from the initial state.

| Sequence | Last phase | Proposals over the whole sequence |
| --- | --- | ---: |
| Manual | Proposed | 1 |
| Manual, manual | Proposed | 1 |
| Manual, cancel | Cancelled | 1 |
| Manual, cancel, manual | Cancelled | 1 |
| Manual, cancel, cancel | Cancelled | 1 |

The package tests compared each path with direct Witness replay for
each Boolean input, both Time grammars and both claims, giving 40
comparisons per toolchain. Each run checked the installed binding and
completion threshold. A separate test changed and removed each of
the thirteen descriptor fields in turn. It also checked a duplicate
proposal, an extra field and an unsupported program. The longest
accepted path had 256 steps. Extending it by one step failed.

The extracted consumer ran the bounded proposal searches through
ExMaude 0.5.0 and Maude 3.5.1. The runner enumerated states to depth
two. The request allowed three events so concrete replay could include
each repeated event after cancellation. For both Boolean inputs and both
claims, the five concrete replays matched the complete direct results.
All 20 comparisons per installation also checked the Thing, installed
basis and exact input. Moving every elapsed sample by one millisecond
and recomputing the witness digest caused 20 refusals.

## Deliberate changes

Each suite passed unmodified, then executed each change in a separate
VM. Every change caused an assertion failure on each toolchain. The last
column counts failed tests across the changes in that row.

| Suite | Original tests | Changes detected | Failing tests |
| --- | ---: | ---: | ---: |
| Proposal paths | 7 | 13 | 31 |
| Receipt paths | 8 | 8 | 24 |
| Satisfaction paths | 7 | 10 | 13 |
| Delay paths | 7 | 10 | 30 |
| Completion | 7 | 19 | 22 |

The proposal cases caught changed state transitions, a second emission,
a lost count check, changed target, mapping, literal or identity, and
relaxed checks on the frozen inputs, request subjects, witness digest
and path length.

## Installed inputs

Each consumer checked the archive contents, 367 modules and installation
files before and after the cases.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` | 119 | `3e890f78d3b2f82f68208976b7abada464f807272034545e58a7cce990263edb` |
| Consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| Installation on Elixir 1.18.4 and OTP 27.3.4.18 | 390 | `b7ae29b19f33adaf4964b04fbc3132203182b25a4cd9f74c27db9be2df59d994` |
| Installation on Elixir 1.20.2 and OTP 29.0.4 | 390 | `d52114b92a4009b6c1c7ba4ec751609efbf0ed2528dfac14a485b74a6d1ed047` |

## Reproduction

Use an isolated build for each toolchain and set `MAUDE` to the inspected
executable's absolute path. Run these commands in Bash from the repository
root with dependencies cached.

```bash
set -e
export HEX_OFFLINE=1 MIX_ENV=test EX_MAUDE_BUILD_CNODE=0
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines test \
  test/wotex/routines/{proposal_trace,model,receipt_model,satisfaction_model}_test.exs \
  test/wotex/routines/{satisfaction_trace,delay_model,delay_trace,witness}_test.exs \
  test/wotex/routines/{analysis,analysis_completion,analysis_result,input_execution}_test.exs \
  --warnings-as-errors --seed 0 --trace
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
for suite in proposal-trace receipt satisfaction-trace delay-trace completion
do
  mix pkg wotex-routines run --no-start bin/check_correspondence.exs "--$suite"
done
```

The tests cover one manual original, a frozen snapshot and the selected
Boolean Property write. They establish no admission, device effect,
composed behavior, historical authenticity or operating system containment.
