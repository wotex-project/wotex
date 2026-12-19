# Installed analysis worker retirement

On 2026-12-19, the [interpreter retirement profile](../specs/WRO.04-analysis-correspondence.md#installed-interpreter-retirement)
ran from `packages/wotex-routines` at commit
`e1aed48aa37e429db4ea6a85b425e400b0c7e99b` on macOS arm64. Three fresh consumer
installations per toolchain each passed nine cases with no skipped or
excluded checks. Each installation used its own build and VM. The command
below ran from the repository root with the separately provisioned Maude
3.5.1 executable. The minimum toolchain used its own test build directory.

Commit `c821bd4afb77e9dd18535dfd0cd5239986378035` contains the same
Git tree as the tested revision.

```sh
EX_MAUDE_BUILD_CNODE=0 mix pkg wotex-routines run --no-start bin/check_archive.exs \
  --model-consumer --maude-path "$MAUDE" \
  --maude-sha256 266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf
```

## What ran

The consumer compared all 29 core, 83 Continuum and 108 Routines archive
members to the selected source. It loaded the installed applications, started
telemetry and kept the WoTEx and ExMaude applications stopped. It verified
module locations and hashed the sorted relative names and SHA-256 values of
the lock, application descriptors, BEAM files and consolidated protocols.
The manifest uses deterministic Erlang external term encoding. Its digest
was identical before and after each run. Fresh builds may embed different
paths. Compare each installation with its own initial measurement.

| Elixir / Erlang/OTP | Run | Files | Modules | Installation SHA-256 |
| --- | ---: | ---: | ---: | --- |
| 1.20.2 / 29.0.4 | 1 | 385 | 362 | `72ff7724fb2cbf0de86cf269814e967792d06d8d78e15e048998ade5e4a943ed` |
| 1.20.2 / 29.0.4 | 2 | 385 | 362 | `81e13fec096458754839b942b37738bae4184eb15d8e5796ae5b6561974fb555` |
| 1.20.2 / 29.0.4 | 3 | 385 | 362 | `d8abe3245326dac35a186f1337922dd01f3daed5d7c23fd1787fd06998e5208d` |
| 1.18.4 / 27.3.4.18 | 1 | 385 | 362 | `9484e66eed5bd7f645af1fa9c88c26c4f85859aecb6e88f0a0c20f030887f371` |
| 1.18.4 / 27.3.4.18 | 2 | 385 | 362 | `75b510061e71750c74146d9aa5db78074d56be5aa7101a64cb7720b406f640b7` |
| 1.18.4 / 27.3.4.18 | 3 | 385 | 362 | `d7c40264ea120564b894582333bdf32e21e1f31584884c31fc8b3e603ebda60a` |

The identity and five original model cases checked both requested Boolean
values, the three-state proposal and twelve-state staged receipt projections,
binding changes, a mutated proposal and concrete witness refusal. Three new
cases exercised the real Port backend through public Analysis calls.

- During each search, the consumer separately killed the active worker and
  the analysis caller. While a worker was paused at its first command, the
  single-slot supervisor refused another task and an ordinary Kernel call
  still produced its inert proposal. Loss of a worker cleared findings and
  counts. Loss of a caller produced no late receipt. Four subsequent requests
  completed both searches with new sessions. The loss and recovery case
  observed 14 distinct workers and Ports per run.
- A one-byte output limit produced a truncation receipt on the first search.
  With 1,024 bytes both searches completed but the final result exceeded the
  bound. Both returned `analysis_output_bound`.
- After state enumeration, the consumer held the literal search until the
  shared deadline expired. The result was inconclusive with a timeout, no
  findings and unavailable counts.

For each of those 19 observed sessions the consumer checked the selected
executable and connected Port, monitored retirement of both worker and Port
and used `ps` to check the individual interpreter PID before and after. The
runner removed its disposable workspace after every run.

## Bound inputs

| Input | SHA-256 |
| --- | --- |
| `wotex_routines archive` | `e551d198358149ea5fe58dfb1dc6e50cd880bdd646b07887ea83e4e407d7a4d7` |
| `wotex archive` | `315801c6dd2b48527cca10f3d6e6a3d333cadf58db2a03ef2088b05490b5c58b` |
| `wotex_continuum archive` | `775bc6a6a965f3bae80016a9da216f9ac3b593e3e9a58c08fec246a1d692e721` |
| `test/support/archive/model_custody.exs` | `e21b3e3e62adc903ce4980505e2ee7713589b7af80680907c5f576fa8e392759` |
| `test/support/archive/model_workers.exs` | `d707c2671480c8051832a3723c9fab7856ff2904f777aad703f081e615491021` |
| `test/support/archive/model_run.exs` | `ba32def0adc54240b14183bc55d02ec1c6ad02a614f44a4aaeeef08ba0307f9c` |
| `test/support/archive/model_consumer.exs` | `fe8e905f5b866126899fd63721d49f5bbc9eac259459f77418087b727e84a880` |
| `test/support/archive/identity_consumer.exs` | `3a5cd66b31a2b02d3c6eadd914bb7a6e05556b7f72f58c3e33d3190e286165d8` |
| `model interpreter` | `266eed04679fde6029a18e5e2b1828223d4a7169ac55503aa15d67e126792fbf` |
| `model consumer lock` | `f5e695de5d94bff9ab7356bdf92b3a7152792ceae5604ddcc5157932260effb6` |

This record covers the two declared finite prefix profiles and individual
interpreter processes. It does not qualify process trees, OS memory or file
limits, immutable installations, wider correspondence, production scheduling
or authority to execute a proposal. No C-Node was built.
