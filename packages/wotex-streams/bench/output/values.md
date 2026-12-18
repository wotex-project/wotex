# Stream validation workload

The one-track sample in `priv/vectors/session.json` uses the following input
sizes with compact Elixir JSON encoding. The frame carries four payload bytes
separately. The stream clock runs at 48,000 ticks per second.

| Constructor | Control bytes | Payload bytes |
| --- | ---: | ---: |
| Descriptor | 598 | 0 |
| Frame | 239 | 4 |
| Status | 826 | 0 |

The frame and status constructors also validate the supplied descriptor.
The workload excludes protocol I/O and media processing. No timing, throughput
or memory measurements have been collected for this workload.
