# Analysis and concrete execution on six bounded scopes

On 2026-12-19, `packages/wotex-routines` at
`4577488c2877b4d47b9c8d1793c605899a37cf2b` passed the
[analysis cases](../specs/WRO.04-analysis-correspondence.md#entry-compatibility-and-acceptance)
on macOS arm64 with Elixir 1.18.4 / OTP 27.3.4.18 and Elixir
1.20.2 / OTP 29.0.4. The package tree was
`35f4d731da61ce109de68201fc500702808aa47d`. Both runs used the same
source trees for the core, Continuum and Routines. The following
counts are per toolchain. The focused and isolated reruns overlap
the 443 passing package tests.

## What the tests established

| Case | Executed checks | Observation |
| --- | --- | --- |
| WRO04-T1 | `model_test.exs`, projection suites, `analysis_test.exs` and the installed model consumer | The six enumerations preserved the selected inputs. Unsupported constructs refused. A completed search with no counterexample, a truncated search or a timeout supplied no positive admission. |
| WRO04-T2 | The 185-test selection below, the independent AST, calendar and decision suites, and isolated changes | Direct and retained results agreed with the respective references. The installed model consumer kept a changed model's abstract counterexample distinct from a concrete violation. |
| WRO04-T3 | `analysis_result_test.exs`, `analysis_completion_test.exs`, the trace suites and encoded installed results | Rechecking compared the exact current binding, queries, effective limits and complete bounded counts. Changed sources, compiler, behaviour, mapping, runtime, clock, policy or budget refused reuse. |
| WRO04-T4 | 13 installed cases including the identity check, using ExMaude 0.5.0 and Maude 3.5.1 | A single-slot supervisor refused overload while ordinary proposal processing continued. Each search phase exercised worker and caller loss. The checks observed the exact worker, Port and interpreter exit before replacement. Both output cutoffs and the shared deadline held. |

The paths from the [proposal](proposal-trace-2026-12.md),
[receipt](receipt-trace-2026-12.md), [delay](delay-model-2026-12.md),
[satisfaction](satisfaction-model-2026-12.md),
[condition](conditional-paths-2026-12.md) and
[parallel](parallel-paths-2026-12.md) checks ran on this tree. Those
earlier records explain how each independent example was constructed.
The current runs exercised both Boolean inputs or all four ordered
pairs and the [completion check](completion-check-2026-12.md).
The parallel case compares complete decisions for its two writers.
The other five scopes retain their own membership and time restrictions.

The [precedence and time checks](../specs/WRO.04-analysis-correspondence.md#consumer-precedence-and-temporal-guards)
compared 1,296 pairs and 20 five-Program selections. The independent
all-pairs result went through the public decision verifier for both
Time grammars, on fresh and retained work. The separate temporal suite
changed half-open endpoints, cursors, retained coordinates, civil
dates and ambiguous local times. With the pinned ExBooking archive,
ten occurrence and eleven civil cases passed. The separate host
consumer passed 15 cases.

## Deliberate changes

All 193 single changes across these fourteen suites caused assertion
failures. Each unmodified baseline passed before any changed VM ran.
The final column counts failing tests, including repeated failures
across distinct changes. No compilation or harness failure counted.

| Suite | Original tests | Changes detected | Failing tests |
| --- | ---: | ---: | ---: |
| Temporal guards | 28 | 22 | 33 |
| Precedence | 7 | 22 | 68 |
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

The transition and decision checks caught another 73 changes across
the following independent runs. With forward calls disabled during verification, the 114 direct
tests covered 1,233 points, 72 Edge checks and one aggregate refusal.
The 72 decision cases exercised 70 collections and seven arbitration
relations. Two independently extracted consumers then passed 20
source and 11 journal composition cases.

| Suite | Passing baseline | Changes detected | Tests per change | Failing tests |
| --- | ---: | ---: | ---: | ---: |
| Direct transitions | 114 | 6 | 13 | 7 |
| Verification time | 10 | 8 | 10 | 24 |
| Verification bounds | 8 | 7 | 8 | 14 |
| Continuation, source | 5 | 5 | 4 | 9 |
| Decision, source | 41 | 13 | 40 | 64 |
| Decision time, source | 59 | 8 | 25 | 51 |
| Continuation, journal | 5 | 5 | 4 | 9 |
| Decision, journal | 41 | 13 | 40 | 64 |
| Decision time, journal | 59 | 8 | 25 | 52 |

The installed continuation suites each ran a further four unmodified
cases before replacing individual behaviours. The installed time
baselines include the earlier decision checks. These checks cover
the supplied contributor set. Only the consumer can establish that
its real inputs are complete.

## Installed inputs

Each analysis consumer verified 372 modules. The 395 installation
files and module inventory agreed before and after the cases on each
toolchain. The checks compared the same three archive digests and
member counts across the model and composition runs.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` | 128 | `b6a13af2774f87355edff93bf94ad310e9a9a8bc94e089c918d78d490f475ef5` |
| Analysis consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| ExBooking 0.3.1 | 41 | `f65b4a67305db0d333276d9fa6411bddcdedeea2294c262c20be1cfaa18ffca7` |
| Occurrence consumer lock | 1 | `f44917bcc0549d81dd5b68dc44dcbd075d21a663940cb5b2a3c65eda18ba5c92` |
| Host and decision consumer lock | 1 | `3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| Installation on Elixir 1.18.4 and OTP 27.3.4.18 | 395 | `6f1f722c6e054c420ee3c32651ac4ff55d25845175d94320a8c24f6cf164782b` |
| Installation on Elixir 1.20.2 and OTP 29.0.4 | 395 | `84161e9a4a6d8808fefb2e5cdf7ab6845a588a63c41f82a84cf69572ccbde8a7` |

The interpreter checks establish retirement of the observed processes.
The consumer still owns operating system containment, installation
custody and final admission. These runs do not establish hard process,
memory or file limits on descendants, wider models, production clock
quality, real equipment behaviour or physical effects.

## Reproduction
Use an isolated build for each toolchain and set `MAUDE` to the inspected
executable's absolute path. Set `BOOKING` to the verified ExBooking
0.3.1 archive. Run these commands in Bash from the repository
root with dependencies cached.

```bash
set -e
export HEX_OFFLINE=1 MIX_ENV=test EX_MAUDE_BUILD_CNODE=0
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines test \
  test/wotex/routines/{precedence,temporal,calendar_adapter,civil_adapter}_test.exs \
  test/wotex/routines/{parallel_model,parallel_cuts,parallel_trace,parallel_paths}_test.exs \
  test/wotex/routines/{condition_trace,delay_trace,proposal_trace,satisfaction_trace}_test.exs \
  test/wotex/routines/{model,condition_model,receipt_model,satisfaction_model}_test.exs \
  test/wotex/routines/{delay_model,analysis,analysis_completion,analysis_result}_test.exs \
  test/wotex/routines/{pending_collection,arbitration,decision,witness}_test.exs \
  --warnings-as-errors --seed 0 --trace
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
mix pkg wotex-routines run --no-start bin/check_archive.exs \
  --occurrence-archive "$BOOKING" \
  --occurrence-sha256 f65b4a67305db0d333276d9fa6411bddcdedeea2294c262c20be1cfaa18ffca7 \
  --civil-consumer --host-consumer
for suite in temporal precedence parallel-trace parallel condition-trace condition proposal-trace \
             completion satisfaction satisfaction-trace receipt delay delay-trace
do
  mix pkg wotex-routines run --no-start bin/check_correspondence.exs "--$suite"
done
mix pkg wotex-routines run --no-start bin/check_correspondence.exs
mix pkg wotex-routines run --no-start --no-compile \
    bin/check_transition_corpus.exs
mix pkg wotex-routines run --no-start --no-compile \
    bin/check_decision_corpus.exs
for fault in receipt_relation tree_motion point_basis proposal_set edge_fields old_step_expiry
do
  mix pkg wotex-routines run --no-start --no-compile \
    bin/check_transition_corpus.exs --mutant "$fault"
done
for fault in negative_members freshness_inclusive expiry_exclusive fractional_floor prior_history \
             utc_high_endpoint elapsed_generation clamp_cuts
do
  mix pkg wotex-routines run --no-start --no-compile \
    bin/check_decision_corpus.exs --time-mutant "$fault"
done
for fault in argument_envelope certificate_output encoded_bytes depth_selection node_selection \
             string_selection collection_selection
do
  mix pkg wotex-routines run --no-start --no-compile \
    bin/check_decision_corpus.exs --bounds-mutant "$fault"
done
mix pkg wotex-routines run --no-start bin/check_archive.exs \
  --composition-consumers --continuation-consumers \
  --decision-consumers --decision-time-consumers
```
