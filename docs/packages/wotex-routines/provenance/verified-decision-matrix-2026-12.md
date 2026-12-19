# Verified decisions across native and extracted consumers

Version 0.1.0, 2026-12-19. Source commit `73a8327a098b38cf577851f1c9a728dcf6aa9f65`,
`packages/wotex-routines` at tree `e04bf40f8cc1bbb968370aae0b812c4202ec67d2`.
The core, Continuum and Routines trees matched that commit before and after
the runs. Each toolchain used its own build tree on macOS 27.2.1 arm64.
The counts below are **per toolchain**. Elixir 1.20.2 / OTP 29.0.4 and Elixir
1.18.4 / OTP 27.3.4.18 agreed on all counts and installed identities.

Commit `e84d28ed5f46e02ea4f8e9db6fde02aab15045aa` contains the same
Git tree as the tested revision.

The [verified decision contract](../specs/verified-decision-v1.md) concerns
the complete **supplied** membership. The tests do not discover omitted host
definitions, establish trusted time or grant authority to act.

## Requirements and executed checks

The native filenames below are in `test/wotex/routines/`. The installed
consumers and their independent oracles are in `test/support/archive/`.
Counts from guarded runs overlap the package suite.

| Case | Executed check and observation |
| --- | --- |
| VD-T1 | `bin/check_transition_corpus.exs` enforced the event, outcome, Time, Run and Edge distributions. Its 114 cases covered 1,233 points, 72 Edge checks and one aggregate refusal. `decision_test.exs` checked Collection@2 and rejected Collection@1 at the decision boundary. |
| VD-T2 | `decision_field_test.exs` recomputed both enclosing digests after 1,931 scalar or empty-container changes in six point families. It also checked 12 alternate receipt histories and four false/unknown branch exchanges. `run_path_test.exs` checked unchosen branches and numeric path identity. The two public checks refused changed relations while the originals passed. |
| VD-T3 | The direct and complete runners disabled eight and nine forward calls respectively after preparation. Their guards refused direct invocation. The independent verification cases still passed. |
| VD-T4 | `receipt_deadline_test.exs`, `satisfaction_test.exs`, `continuation_test.exs` and `transition_test.exs` checked late receipts, original spend, expiry before fresh satisfaction, duplicates after Fact removal, retained branches, invocation gates and partial parallel failure. Both Run formats and absent Run were observed. |
| VD-T5 | `decision_time_matrix_test.exs` and both installed time suites compared adjacent points at the receipt, freshness, source, expiry, occurrence, debounce, cooldown, delay, wait, invocation and retained deadlines. All nine literal partitions survived repeated and reordered cuts. The tests included zero debounce, signed fractions, 65-bit intermediates and integer domain edges. |
| VD-T6 | `decision_test.exs` and the two main archive suites checked negative members before batching. A member producing no proposal changed eligibility at the cut. Reusing the old decision then failed. |
| VD-T7 | Both Time grammars covered relevant UTC presence, loss and replacement, uncertain low/high endpoints and full generation checks. Irrelevant UTC loss or replacement preserved elapsed-only reuse. Both consumer families caught the altered high endpoint and elapsed generation. |
| VD-T8 | `decision_test.exs`, `pending_collection_test.exs` and `decision_work_test.exs` preserved all 1,024 contributors before a 16-group cutoff, including reserved originals. A 1,023 limit, a rehashed omission and a conflict in the final member each changed or refused the complete result as specified. |
| VD-T9 | `decision_test.exs` compared independent current input, policy, selected batch, every disposition and the full result. Changed non-time input, cell narrowing or widening and rehashed claims refused. All six refusal vectors matched the first failing stage and structural path under each Time grammar. The all-pairs reference covered 162 policy and batch combinations. |
| VD-T10 | `decision_bounds_test.exs` and both installed bounds suites checked exact and one-under limits for encoded bytes, depth, nodes, UTF-8 bytes and container widths. They included repeated copies and certificate output. `decision_work_test.exs` measured fresh and retained public calls separately from preparation. |
| VD-T11 | `decision_journal_consumer.exs` and `host_consumer.exs` retained the inert start through delayed publication and required a fresh complete cut. The disk-backed host checked aborted writes, lost workers and handoff uncertainty. Cancelled or unknown originals never gained a refund or second send. |
| VD-T12 | `decision_source_oracle.exs` derived expected results from source declarations and events. `decision_journal_oracle.exs` used its own revision, receipt and charge history. Each ran in a separate extracted consumer. `decision_identity_consumer.exs` and the application-free package check covered origin and passive load. |
| VD-T13 | Both installed consumers caught expiry before receipt, false edge, refunded spend, negative-member omission, widened cell and pre-cutoff omission through assertions. The resource and time faults are counted separately below. |
| VD-T14 | `model_test.exs`, `decision_schema_test.exs` and the installed consumers rejected wider frozen Model requests and forged authority. Legacy Source, Run and Collection@1 cases and the package boundary check passed. |

The guarded direct points included 1,133 Run@1, 87 Run@2 and 13 absent runs.
There were 1,168 Time@1 and 65 Time@2 points, with 66 Edge@1 and six Edge@2
proofs. The complete runner used 70 collections and seven arbitration
relations. Its 72 tests comprised 18 public cases, four path cases, two
traversal cases, four field cases, ten time cases, eight bounds cases and
26 existing pending or clock cases.

### Work at the selected bound

With 1, 16 and 64 members the public checks agreed with the independent
all-pairs result. At 64 members each point regenerated programs 128 times,
visited 1,344 transition and 1,344 pending nodes, classified all 1,024
contributors and used 576 override and group comparisons. Both selected
16 groups. The fresh and retained points visited 1,344 and 2,688 cell
steps and submitted 1,472 and 2,944 cuts respectively. The
[traversal contract](../specs/verified-decision-v1.md#public-decision-traversal)
defines which calls are counted. The measurement covers this program
family, excluding JSON traversal, peak memory, scheduling and storage.

## Baselines and expected assertion failures

Every baseline below passed. Each isolated change produced an assertion
failure. No compilation, loading or harness error counted as a catch. The
time baselines include the earlier resource cases.

| Suite | Passing baseline | Isolated changes | Tests per change | Asserting failures in total |
| --- | ---: | ---: | ---: | ---: |
| Native source correspondence | 17 | 6 | 17 | 21 |
| Native direct transition | 114 | 6 | 13 | 7 |
| Native time | 10 | 8 | 10 | 24 |
| Native bounds | 8 | 7 | 8 | 14 |
| Installed continuation, source | 5 | 5 | 4 | 9 |
| Installed continuation, journal | 5 | 5 | 4 | 9 |
| Installed decisions, source | 41 | 13 | 40 | 64 |
| Installed decisions, journal | 41 | 13 | 40 | 64 |
| Installed time, source | 59 | 8 | 25 | 51 |
| Installed time, journal | 59 | 8 | 25 | 52 |

The [archive profile](../decisions/verified-decision-archive-profile.md)
defines the six semantic, seven resource and eight time changes per family.
Each family tested 300 exact and one-under resource pairs. Both installed
runs removed their disposable decision workspaces. The [single-owner host
profile](host-transactions-2026-12.md) passed 15 cases with its own store.
The complete package suite passed 352 cases on each toolchain. The current
toolchain passed all 15 owning checks at 95.5% package coverage.

## Bounded source and execution

| Case | Executed check and observation |
| --- | --- |
| WRO02-T1 | `source_test.exs` and `compiler_test.exs` checked deterministic expansion, full binding, recursive and missing versions, a narrowed limit, unsupported forms and changed IR with refreshed digests. |
| WRO02-T2 | `truth_test.exs`, `edge_test.exs`, `correspondence_test.exs` and the installed raw and journal traces checked three-valued predicates, initial and replacement baselines, retained samples, hysteresis, debounce, cooldown and clock changes. |
| WRO02-T3 | `arbitration_test.exs`, `pending_collection_test.exs` and the host guard races checked complete membership, equivalent originals and conflicts beyond a cutoff. Changed input or an older revision refused the commit. |
| WRO02-T4 | `kernel_test.exs`, `satisfaction_test.exs` and the journal cases retained individual receipts, unknown results and charges through partial parallel failure, deadline and cancellation after handoff. Queue or protocol acceptance could not complete a reported-match sequence. |
| WRO02-T5 | `procedure_source_consumer.exs` and `procedure_journal_consumer.exs` used the same `composition_procedure.json` in separate projects. Each checked the scalar values 2,399, 2,400, 2,401 and 2,500 on a rising Event. Only the last two yielded the slow Action with input 650,000. The public point and the journal's complete cut agreed on the charged original and the required report. |

The combined composition runs passed 20 source and 11 journal cases per
toolchain. The [capability checks](capability-exchange-2026-12.md) describe
the same two projects and their separate basis and receipt observations.
The journal and source implementations share declarations. Each derives
its own expected behavior.

## Reproduction

Use independent build trees for the current and minimum toolchains. Compile
the test environment before the guarded runs. Both toolchains used all five
archive switches in one invocation.

```sh
mix pkg wotex-routines test --warnings-as-errors
MIX_ENV=test mix pkg wotex-routines run --no-start --no-compile bin/check_correspondence.exs
MIX_ENV=test mix pkg wotex-routines run --no-start --no-compile bin/check_transition_corpus.exs
MIX_ENV=test mix pkg wotex-routines run --no-start --no-compile bin/check_decision_corpus.exs
for fault in receipt_relation tree_motion point_basis proposal_set edge_fields old_step_expiry; do
  MIX_ENV=test mix pkg wotex-routines run --no-start --no-compile bin/check_transition_corpus.exs --mutant "$fault"
done
for fault in negative_members freshness_inclusive expiry_exclusive fractional_floor prior_history utc_high_endpoint elapsed_generation clamp_cuts; do
  MIX_ENV=test mix pkg wotex-routines run --no-start --no-compile bin/check_decision_corpus.exs --time-mutant "$fault"
done
for fault in argument_envelope certificate_output encoded_bytes depth_selection node_selection string_selection collection_selection; do
  MIX_ENV=test mix pkg wotex-routines run --no-start --no-compile bin/check_decision_corpus.exs --bounds-mutant "$fault"
done
mix pkg wotex-routines run --no-start bin/check_archive.exs --composition-consumers --host-consumer --continuation-consumers --decision-consumers --decision-time-consumers
```

The current toolchain also ran `mix pkg wotex-routines check --no-retry`.
The extracted compiler basis is the `sha256:` prefix followed by the
Routines archive digest. The installed decision profile permits 65,536
source bytes, depth 32, 64 expanded and 64 predicate nodes, invocation
depth 4, parallel width 4, 16 effects and 16 waits, 64 active definitions
and runs, 1,024 pending entries and 86,400,000 ms. The explicit JSON limits
are 67,108,864 encoded bytes, depth 64, 2,000,000 nodes, width 8,192,
65,536 bytes per string and integer magnitude 9,223,372,036,854,775,807.
Individual boundary cases narrow those selections.

| Artifact or input under `packages/wotex-routines/` | SHA-256 |
| --- | --- |
| wotex archive | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| wotex-continuum archive | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| wotex-routines archive | `7942fa018b135a87a570a64030eb96da7bc77d8707e5a40c67d3a99847514893` |
| Extracted consumer locks | `3445d0c0f7bf6dc2d8a760b7ccbe1c33ecbff1da501325ec212e91f620362ebb` |
| `mix.lock` | `f1b4cbefa208d63a808bf822215a04a237895bf87c792b690fee1a398c31ae8e` |
| `bin/check_archive.exs` | `0a54344f28de0ca66975973e125c6e715f7408a20fedee56cf7f7889b55d326f` |
| `bin/decision_consumers.exs` | `41a97b05d2329609cd3032897693946486236915256f433480cb5aeead241a0f` |
| `bin/check_correspondence.exs` | `bc53fcf44b9c4792012dbb064cc4669a09e528652530276e76f6682dc5e88f00` |
| `bin/check_transition_corpus.exs` | `be033a36996b3a0c221738da9242e9d7ab2f6365501bdb1266e4b740e905e19c` |
| `bin/check_decision_corpus.exs` | `a2b574d94fd32e6f858bc343316d7a4c47e8925c62d191f5c53af7b490e7c703` |
| `lib/wotex/routines/decision_axis.ex` | `13d807d330313196a6e4730e84bb1922907ea16203b65b0d91c62a17ceb5bcde` |
| `lib/wotex/routines/decision_cell.ex` | `afb305ecfe4a911845bbeb4b628ed20a4a0db7f1d0434ba675d1ee0fac994b65` |
| `priv/vectors/wro-01.json` | `ccdb1037baf90790a9f691aa9216a92abd41ad27c6561faedc65042ae3c7881f` |
| `priv/vectors/wro-02-verified-decision.json` | `b3135ec3e966a6942878fcab25ce8d8393eb791b105a0cde3895b48672ee09fb` |
| `priv/schemas/wro-02-verified-decision.schema.json` | `99f8be3a48bf4e0ef78d73a2e20b2c470b966a9f1c0979b68b69681565ce817c` |
| `test/support/archive/composition_procedure.json` | `a5313eff3c544fda14dcbb7a915a707eeb8c9369345bb43bf99fae3ae6abcb98` |
| `test/support/archive/procedure_source_consumer.exs` | `f6988929a7789cabeee4ac07efd872b235e32e4e48a5571e17daf431389585bc` |
| `test/support/archive/procedure_journal_consumer.exs` | `d62005b29a8f6f16d670a5cd51081156079793d1bfe3c11e54de1c8955e59b78` |
| `test/support/archive/decision_inputs.exs` | `290d1492e7ab82e599badbe44d764e629f2bf021fa1b2ee68b0c4fe2a3629109` |
| `test/support/archive/decision_source_oracle.exs` | `2a40fe283bcf1cea0d6b13fc63123254ec9af565bb768cb1350e2972ed339e3e` |
| `test/support/archive/decision_journal_oracle.exs` | `132d1caa08b8a35037e1fb881e5026fab8ed03aa23775165fd818113bb5a5f70` |
| `test/support/archive/decision_identity_consumer.exs` | `b54caf87379412ddaa2c4e02c93ef6f627bdfed5315985318f839d5147305248` |
| `test/support/archive/decision_journal_bounds_consumer.exs` | `b15a29e0f718476f1f79e3d5f88d41b0fc4df26994f7cecdb1a64900681fba02` |
| `test/support/archive/decision_journal_consumer.exs` | `6ea2c462acc390bcaec1c1838d89bcea5754d2908f01c59a7d155e782c1a2cb2` |
| `test/support/archive/decision_journal_time_consumer.exs` | `626c5c8f286ec99fa4740132efded27ec811f0e04b4eea7c2ec9f356e48cc5dd` |
| `test/support/archive/decision_mutation_consumer.exs` | `ed1c256161872e26d429e9c7252d3ab4ef10fa12cb047abd0f565e716cf15dd3` |
| `test/support/archive/decision_source_bounds_consumer.exs` | `229957b03655cd93e80ab899f6aac09dead1c615cd296837b0c49197d1b192aa` |
| `test/support/archive/decision_source_consumer.exs` | `cba46bf172b55b586e0427991f297d211943a8182f0fb79031cd0177266d3fb8` |
| `test/support/archive/decision_source_time_consumer.exs` | `fa959bcf6c34bbe7d8322f40674864ae968d4bc1cc461c341cb362c63a7534e5` |
| `test/support/archive/basis_exchange_consumer.exs` | `86c5347efca4696572e270b0f75296f10b2a2a2aaf67bee635f8186b4e9b139a` |
| `test/support/archive/composition_run.exs` | `80bcc17a6cd6fe33ea0961e1cd27872b05a036274d2be29e07c11d0a782802d3` |
| `test/support/archive/continuation_journal_consumer.exs` | `09d0cfc6d4135226641a4ca20897cc9572ce1595a97436ec48b9dc283424feb9` |
| `test/support/archive/continuation_mutation_consumer.exs` | `a3f83f2e6f72dac2fb85b365d9451c44ea94e08a047095ee140f1be5f9773fdf` |
| `test/support/archive/continuation_source_consumer.exs` | `59598185c0409599bd0c94c78b2e09d91d3e6b5d29dd9835f428b1c036bd03f7` |
| `test/support/archive/host_consumer.exs` | `67272b4a650ef70c3d75169121ff210d1548303c35ea286e01e6e1abda119cd4` |
| `test/support/archive/host_inputs.exs` | `0b94fc05bc0d34afdf37b95043596b041396f80917d4ece87e04ce3dcd879577` |
| `test/support/archive/host_run.exs` | `d0de1c8e3d4f4fc8d683b7dfa1cb59161312b58906e80002ed77526cf62c6f73` |
| `test/support/archive/host_store.exs` | `84a978cea326ab5f09bc378bf9875396f1aac4e2adfb0df3ff355404d7b999af` |
| `test/support/archive/host_transaction.exs` | `bc5603521482ea84956f9208e9bbe7804b41acfc80086a6a4e44bd903ac0df5e` |
| `test/support/archive/identity_consumer.exs` | `3a5cd66b31a2b02d3c6eadd914bb7a6e05556b7f72f58c3e33d3190e286165d8` |
| `test/support/archive/journal_consumer.exs` | `5e7a694f46465c1d0f2d1d6ea0d24bfb05ca0d14c61bbd62d0c0cb535628fce3` |
| `test/wotex/routines/decision_field_test.exs` | `43055631596bd8df3f2e60ec1ad18a5a963565c159ed3aef97f942de567134c6` |
| `test/wotex/routines/decision_work_test.exs` | `18ea5cbbee6d4fb78fa54c7ba92fad1fb8bd2e69f59027d98d82d61f248f05ad` |
| `test/wotex/routines/decision_test.exs` | `79edf0e8e3890835dc9b6a1ec5fbf7f31ba0e32678c9f47fc345f6b26edc7cfb` |
| `test/wotex/routines/decision_time_matrix_test.exs` | `e8ecd6b2e42fd34ddf2c21ee7f2617d2337f4b9f8032218b3cb17c5204f10913` |
| `test/wotex/routines/decision_bounds_test.exs` | `a1dd431ba073a39a3f5c2e75a22d5f165c880ab4bd2d6b5c0228c145551a3b57` |

The table includes all 26 consumer sources and fixtures reported by the
combined command. The package tree pins the remaining test inputs. These runs
qualify the declared point, complete-set and time-cell checks for the
bounded software profile. They leave live source continuity, multi-owner
persistence, installed clock authority, wider model projections, external
checker containment and physical response to their respective owners.
