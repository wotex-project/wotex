# Software-lane command guardian

The command guardian of the software lane (`test/interop/native/command.c`, linked with its `main` renamed), which runs one command in its own process group under a deadline, a bound on its combined output and owner liveness on standard input. Eight invalid argument vectors rejected in process (status 126); then, with the benchmark executable as the command, that command spawned directly as the baseline and, with the guardian in a child process, a command that exits at once, relays of 64 KiB and 1 MiB, 1 MiB stopped at a 64 KiB output bound (status 125), a waiting command stopped at a 20 ms deadline (status 124), and the fixture lock acquired and released (`--lock`). Each process row reads the output to its end and checks the exit status and the byte count; it includes the forks and the command's exec, and the guardian polls every 10 ms, which quantizes these rows.

## System

- Operating system: macOS 27.2.1 (Darwin 27.2.0 arm64)
- CPU: Apple M5 Pro, 18 logical processors
- Compiler: Homebrew clang version 23.1.7
- Build: `-O2 -DNDEBUG`, nanobench 4.6.0
- Source: `bench/native/command_guardian.cpp`

## Results

|           ns/vector |            vector/s |    err% |     total | command guardian |
|--------------------:|--------------------:|--------:|----------:|:----------------- |
|               13.23 |       75,591,278.18 |    1.2% |      0.60 | `reject 8 invalid argument vectors` |

|          ns/command |           command/s |    err% |     total | command guardian |
|--------------------:|--------------------:|--------:|----------:|:----------------- |
|        2,285,077.19 |              437.62 |    3.2% |      2.93 | `baseline: the same command without the guardian` |
|        5,865,565.87 |              170.49 |   12.9% |      2.90 | :wavy_dash: `run a command that exits at once` (Unstable with ~40.6 iters. Increase `minEpochIterations` to e.g. 406) |
|        8,270,454.44 |              120.91 |   15.0% |      2.79 | :wavy_dash: `relay 64 KiB of output` (Unstable with ~30.7 iters. Increase `minEpochIterations` to e.g. 307) |
|        9,812,023.63 |              101.92 |    6.5% |      3.04 | :wavy_dash: `relay 1 MiB of output` (Unstable with ~28.0 iters. Increase `minEpochIterations` to e.g. 280) |
|       10,256,189.12 |               97.50 |    4.4% |      3.15 | `stop 1 MiB of output at a 64 KiB bound` |
|       33,750,026.12 |               29.63 |    0.7% |      3.12 | `stop a waiting command at a 20 ms deadline` |
|          899,124.34 |            1,112.19 |    1.6% |      2.96 | `acquire and release the fixture lock` |

nanobench's columns: the time and the rate per unit, `err%` the median absolute percentage error across epochs, and `total` the seconds the benchmark ran. `:wavy_dash:` marks a result nanobench considers unstable.
