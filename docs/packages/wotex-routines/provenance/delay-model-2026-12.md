# Delay boundaries and concrete paths

On 2026-12-19, two macOS arm64 toolchains ran the
[delay model](../specs/WRO.04-analysis-correspondence.md#delay-and-deadline-projection)
and [path checks](../specs/WRO.04-analysis-correspondence.md#delay-trace-correspondence)
in `packages/wotex-routines`. Counts below apply separately to
Elixir 1.18.4 with Erlang/OTP 27.3.4.18 and Elixir 1.20.2 with Erlang/OTP
29.0.4. No case in these runs was skipped or excluded.

| Revision | Package tests | Focused tests | Installed cases | Checked modules |
| --- | ---: | ---: | ---: | ---: |
| `203198ccbd1ec0297cf150ad22e7fb416e8c9346` | 368 | 61 | 10 | 364 |
| `45c5aec6c3b4956a5f384b7bfbc6b03082030891` | 375 | 68 | 10 | 366 |

## Elapsed time and proposal identity

At both revisions, the independent graph had 20 reachable states and
68 labelled edges. The tests compared each edge with the public Kernel
for delay and run budgets of 2 and 4, 100 and 1,000, and 3,000 and
18,000 milliseconds. Both Boolean inputs and both Time grammars gave
816 edge comparisons per toolchain. Each run checked initial waiting,
the last early sample, the due instant, the final live sample, exact
expiry and late expiry. It also checked cancellation, clock regression,
epoch replacement and elapsed-clock generation changes.

The second revision added 1,088 labelled path comparisons per toolchain.
For each edge, the tests replayed a concrete prefix under both Booleans,
both Time grammars and four claims. Rehashing an altered clock or event
did not make it consistent with the named edge. A path of 256 steps was
accepted. The next step was refused. Exact and one-under limits covered
depth, transitions, distinct states, model bytes and result bytes.

The installed runner used ExMaude 0.5.0 and Maude 3.5.1. It checked the
state set and source literal for the first two delay and run pairs. At
the second revision the consumer replayed the five-frame path for every
claim and both literals. The path emitted one proposal at the due instant,
retained its start time through expiry and spent nothing. The replay
matched the public Witness result. Moving the due frame one millisecond
earlier and recomputing its digest was refused.

## Changed behavior

At the first revision the two delay tests passed before ten changes
were checked in separate VMs. All ten caused assertion failures.
At the second revision the same checks ran alongside three other
comparisons. Each changed run kept its suite's unmodified test count.
All failures were assertions. No harness error counted as detection.

| Suite at the second revision | Baseline tests | Changes detected | Failing tests across changes |
| --- | ---: | ---: | ---: |
| Kernel | 17 | 6 | 21 |
| Delay model | 2 | 10 | 10 |
| Receipt paths | 8 | 8 | 24 |
| Delay paths | 7 | 10 | 30 |

The delay changes covered early and late proposals, duplicate issuance,
clock replacement and regression, cancellation and open deadlines.
Path changes altered the expected time, backward sample, generation,
edge source, state budget, Boolean, proposal start, root deadline and
the two temporal property checks.

## Installed inputs

Each consumer checked the archive member lists, loaded module paths and
the complete installation digest before and after the cases.

| Input | Files | SHA-256 |
| --- | ---: | --- |
| `wotex` | 29 | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum` | 83 | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `wotex_routines` at the first revision | 112 | `16dce29b087e075db15bcd8a3b99a716a7986bc28fcc3314125cf8b985cf96db` |
| `wotex_routines` at the second revision | 115 | `6d6107a003e03be2c01aa437bfe21c737c104b12b3daf3bc82107f0dc22860b8` |
| Consumer lock | 1 | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| Maude executable | 1 | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |

| Revision | Elixir | Installation files | Installation SHA-256 |
| --- | --- | ---: | --- |
| First | 1.18.4 | 387 | `5b605abb6249642921574e299e8bfca1bc79dcbe9341ed0e1a0da8522e667364` |
| First | 1.20.2 | 387 | `d6b7bea3e852d3f824125b700b4fc21994b4b4d355f1c1a5e094cf2e5d97f957` |
| Second | 1.18.4 | 389 | `b227ae5556be1a3e3a502be7bb9d0dcc02a6c2338272cbd3fa3dc186b7eb396e` |
| Second | 1.20.2 | 389 | `8443bb909d63a831eafc3f14748356c56bc5b2684d88c858861b736160691866` |

## Reproduction

From the repository root at each revision, supply the absolute path of
the inspected executable in `MAUDE`. Use a separate build for each
toolchain. The focused run used `analysis`, `model`, `receipt_model`,
`delay_model`, `witness`, `continuation`, `time_basis` and
`input_execution_schema` under `test/wotex/routines/`, with the
`_test.exs` suffix. The second revision added `delay_trace_test.exs`.

```sh
export EX_MAUDE_BUILD_CNODE=0 MIX_ENV=test
mix pkg wotex-routines test --warnings-as-errors --seed 0
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
mix pkg wotex-routines run --no-start bin/check_correspondence.exs --delay
```

At the second revision, also run the script without a flag and with
`--receipt` and `--delay-trace` separately. The results cover the named
software paths. They cannot establish scheduler behavior between samples,
OS containment, physical effects or consumer admission.
