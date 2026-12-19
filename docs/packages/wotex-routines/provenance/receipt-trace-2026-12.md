# Receipt paths and concrete replay

On 2026-12-19, both toolchains ran the [receipt correspondence checks](../specs/WRO.04-analysis-correspondence.md#receipt-trace-correspondence)
in `packages/wotex-routines` at commit
`b10e757d7d811c757f95ab00b880919329534a12` on macOS arm64. Each toolchain passed all 24
focused tests in `test/wotex/routines/{witness,receipt_model,input_execution_schema}_test.exs`.
Each also passed nine cases in a fresh installed consumer with the pinned
Maude 3.5.1 executable. No case was skipped or excluded.

Commit `f7109b84baa876b45d9d3ea7e419c79d62b744e2` contains the same
Git tree as the tested revision.

## What the tests established

The independent vector has 12 reachable states and 37 distinct labelled
edges. The tests selected a path to each edge for each source Boolean
and all four properties, giving 296 comparisons per toolchain. Each
concrete transition preserved the declared phase, proposal count and
input, spend, handoff, evidence and stopped state. The longest path
repeated one manual event 256 times. It retained one proposal and
refused a 257th step. Both model digests were unchanged.

A separately rehashed sequence shifted every frame forward by one
millisecond. Concrete replay accepted it. The receipt check rejected
the difference from the frozen request time. The prefix tests used
public JSON validation for the exact node limit and the canonical
encoding for bytes. Exact limits reached the next invalid event and
returned its receipt error. One fewer byte or node stopped replay
earlier. The final result also required its complete envelope.

The installed consumer compared the public receipt result with a
concrete Witness for manual, held, handoff and acknowledgement events.
The final step remained `handed_off`. It rejected both the changed
native model identity and an edge that treated the acknowledgement
as completion. Each installation checked 29 core, 83 Continuum and
110 Routines archive members. It verified 363 loaded module paths and
the same 386-file installation digest before and after the cases.

| Elixir / Erlang/OTP | Installation SHA-256 |
| --- | --- |
| 1.20.2 / 29.0.4 | `b9bcd8a7ed4f7844b20a116bfb85990acad0c79376feedd3029f3fe56430e6ea` |
| 1.18.4 / 27.3.4.18 | `40e49c6ed1019b982926d8df21b5979aa375d5e4dc8b4f372eeb08b9b0bb056b` |

## Sensitivity to changed behavior

The kernel baseline passed 17 tests. The receipt baseline passed eight.
Each replacement ran in its own VM and retained the baseline test
count. Every failing case was an assertion, with zero harness errors.

| Replacement | Current failures | Minimum failures |
| --- | ---: | ---: |
| `comparison_unknown` | 7 | 7 |
| `ack_completion` | 2 | 2 |
| `parallel_branch` | 2 | 2 |
| `root_deadline` | 1 | 1 |
| `held_spend` | 6 | 6 |
| `root_gate` | 3 | 3 |
| `trace_literal` | 5 | 5 |
| `trace_ack` | 4 | 4 |
| `trace_spend` | 4 | 4 |
| `trace_stopped` | 3 | 3 |
| `trace_handoff` | 5 | 5 |
| `trace_binding` | 1 | 1 |
| `trace_time` | 1 | 1 |
| `trace_digest` | 1 | 1 |

## Reproduction

Run from the repository root with `MAUDE` set to the absolute path of
the inspected executable. Use a separate test build per toolchain.

```sh
export EX_MAUDE_BUILD_CNODE=0 MIX_ENV=test
mix pkg wotex-routines test test/wotex/routines/{witness,receipt_model,input_execution_schema}_test.exs --trace --seed 0
mix pkg wotex-routines run --no-start bin/check_correspondence.exs
mix pkg wotex-routines run --no-start bin/check_correspondence.exs --receipt
mix pkg wotex-routines run --no-start bin/check_archive.exs --model-consumer \
  --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
```

## Inputs

| Subject | SHA-256 |
| --- | --- |
| `wotex_routines archive` | `abc1574a46efbd09e9b6522464a77a7838f35ab2587e76055a77f69fab60c848` |
| `wotex archive` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum archive` | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `test/support/archive/model_custody.exs` | `e21b3e3e62adc903ce4980505e2ee7713589b7af80680907c5f576fa8e392759` |
| `test/support/archive/model_workers.exs` | `d707c2671480c8051832a3723c9fab7856ff2904f777aad703f081e615491021` |
| `test/support/archive/model_run.exs` | `ba32def0adc54240b14183bc55d02ec1c6ad02a614f44a4aaeeef08ba0307f9c` |
| `test/support/archive/model_consumer.exs` | `d09412f9b824a3433f1dbe57343e2a168baf2fd7f153b446c468a232dedef2fb` |
| `test/support/archive/identity_consumer.exs` | `3a5cd66b31a2b02d3c6eadd914bb7a6e05556b7f72f58c3e33d3190e286165d8` |
| `model interpreter` | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| `model consumer lock` | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |
| `lib/wotex/routines/receipt_trace.ex` | `cb6a38885f4966e57e5715cd49c12aecb7393f33be350f210494393db167ed8e` |
| `lib/wotex/routines/receipt_model.ex` | `ca9ef4d532b2447e28a37dbaebcfe3013496449a33b19bc81c6f754136213242` |
| `lib/wotex/routines/witness.ex` | `7f13d947abf5f477e379af19b47ef9b0aa2db564c108126f6476b412187cac28` |
| `priv/vectors/wro-04-receipt-prefix.json` | `c3253feea80fda4fca4c8ae148b22f271eabd24f6c3b9ee60a7eedc4443fb06d` |
| `priv/schemas/wro-04-receipt-trace.schema.json` | `749b777ee3e169fbe6b1f49d67e092b52324ac70a5bb0dfce94017b397479208` |
| `test/wotex/routines/receipt_model_test.exs` | `d9f7b8d2ac5ab857670b96e21a050fcba00bec8c497f85ee9d520ef08ce0c150` |
| `test/wotex/routines/witness_test.exs` | `dfd0c55ca82b34f0f93ad5899bd2bc3550a5b6444d3b2c5fc1ab56120ec225f5` |
| `bin/check_correspondence.exs` | `78b88bde747c1e6285258758347fd6f16e4d870d63fc54446426d5ad883187f9` |

The result is limited to the frozen software prefix. The trace supplies
no receipt authentication, physical evidence, execution admission or
proof of OS containment. Changing clocks, wider compositions and
complete pending sets require separate models and evidence.
