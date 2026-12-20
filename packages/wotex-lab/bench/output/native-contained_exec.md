# Containment launcher admission and accounting

The in-process work of the containment launcher (`priv/conformance/native`, `wotex-contained-exec`), without a contained child: parsing and budget admission of the argument vector of the default containment profile, of the largest admitted command (29 elements of 4 KiB) and of a memory budget above the ceiling (`config.rs`); selection of the contained process tree (root, process group, descendants that left the group, reparented descendants retained from an earlier tick, one reused PID) from synthetic host process tables of 512, 4,096 and 65,535 rows, the largest table the launcher admits; and one observation of this host's process table, the enumeration each 10 ms supervision tick performs (`accounting.rs`: libproc on macOS, `/proc` on Linux).

## System

- Operating system: macOS 27.2.1 (Darwin 27.2.0 arm64)
- CPU: Apple M5 Pro, 18 logical processors
- Compiler: rustc 1.97.1 (8bab26f4f 2026-07-14)
- Build: `cargo bench` (bench profile), criterion 0.8.2
- Source: `bench/native/contained_exec/`

## Results

| Benchmark | Mean | Median | Std. dev. | Throughput |
| :-- | --: | --: | --: | --: |
| `accounting/rows/this host` | 771.3 µs | 748.4 µs | 98.75 µs | - |
| `accounting/selected/4096 rows` | 107.7 µs | 104.8 µs | 8.187 µs | 38.02 Melem/s |
| `accounting/selected/512 rows` | 10.75 µs | 10.71 µs | 232.5 ns | 47.64 Melem/s |
| `accounting/selected/65535 rows` | 4.199 ms | 4.164 ms | 156.5 µs | 15.61 Melem/s |
| `config/parse default profile` | 1.375 µs | 1.365 µs | 45.26 ns | - |
| `config/parse maximal 29-element command of 4 KiB arguments` | 7.206 µs | 7.147 µs | 949.2 ns | - |
| `config/reject memory budget above the ceiling` | 277.0 ns | 276.6 ns | 10.14 ns | - |

Mean, median and standard deviation of the time per iteration are criterion's bootstrap point estimates; throughput is the declared throughput per mean iteration time.
