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
|               13.65 |       73,281,861.82 |    1.4% |      0.57 | `reject 8 invalid argument vectors` |

|          ns/command |           command/s |    err% |     total | command guardian |
|--------------------:|--------------------:|--------:|----------:|:----------------- |
|        2,339,863.15 |              427.38 |    7.5% |      2.89 | :wavy_dash: `baseline: the same command without the guardian` (Unstable with ~110.0 iters. Increase `minEpochIterations` to e.g. 1100) |
|        5,169,648.82 |              193.44 |   22.1% |      3.06 | :wavy_dash: `run a command that exits at once` (Unstable with ~52.6 iters. Increase `minEpochIterations` to e.g. 526) |
|        6,447,932.69 |              155.09 |   16.6% |      2.38 | :wavy_dash: `relay 64 KiB of output` (Unstable with ~29.3 iters. Increase `minEpochIterations` to e.g. 293) |
|       12,009,388.32 |               83.27 |    8.9% |      3.06 | :wavy_dash: `relay 1 MiB of output` (Unstable with ~23.2 iters. Increase `minEpochIterations` to e.g. 232) |
|        9,682,072.23 |              103.28 |   14.2% |      2.98 | :wavy_dash: `stop 1 MiB of output at a 64 KiB bound` (Unstable with ~27.8 iters. Increase `minEpochIterations` to e.g. 278) |
|       32,374,421.88 |               30.89 |    3.8% |      3.04 | `stop a waiting command at a 20 ms deadline` |
|          672,153.55 |            1,487.76 |    6.8% |      3.07 | :wavy_dash: `acquire and release the fixture lock` (Unstable with ~420.9 iters. Increase `minEpochIterations` to e.g. 4209) |

nanobench's columns: the time and the rate per unit, `err%` the median absolute percentage error across epochs, and `total` the seconds the benchmark ran. `:wavy_dash:` marks a result nanobench considers unstable.
