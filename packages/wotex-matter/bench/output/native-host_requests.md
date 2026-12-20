# Matter host request dispatch

`HostProtocol::ProcessLine` of the Matter controller host (`native/src/protocol.cpp`) for one request line of each kind: the bounded JSON parse, envelope, request-id and parameter validation, the call into the controller backend and the encoded reply frame. The requests are a health check, a read of OnOff, a batch read of the four Descriptor attributes on four endpoints, writes of a Thermostat setpoint and of a four-entry Access Control List, and an OnOff Toggle invocation. A scripted backend answers as a node would, so the rows measure the host's JSON and TLV handling around the SDK. The unit is one request.

## System

- Operating system: macOS 27.2.1 (Darwin 27.2.0 arm64)
- CPU: Apple M5 Pro, 18 logical processors
- Compiler: Homebrew clang version 23.1.7
- Build: `-O2 -DNDEBUG`, nanobench 4.6.0
- Source: `bench/native/host_requests.cpp`

## Results

|          ns/request |           request/s |    err% |     total | host request |
|--------------------:|--------------------:|--------:|----------:|:------------- |
|            2,170.13 |          460,801.00 |    1.1% |      0.24 | `health` |
|            5,182.33 |          192,963.26 |    1.8% |      0.24 | `read OnOff` |
|           97,336.32 |           10,273.66 |    0.7% |      0.24 | `read_paths Descriptor 4 endpoints x 4 attributes` |
|            5,041.69 |          198,346.35 |    1.1% |      0.24 | `write Thermostat setpoint` |
|           46,712.10 |           21,407.73 |    0.4% |      0.24 | `write ACL 4 entries x 4 subjects` |
|            4,357.33 |          229,498.36 |    0.5% |      0.24 | `invoke OnOff Toggle` |

nanobench's columns: the time and the rate per unit, `err%` the median absolute percentage error across epochs, and `total` the seconds the benchmark ran. `:wavy_dash:` marks a result nanobench considers unstable.
