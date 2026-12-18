# Stream delivery from two installed consumers

At repository commit `bf0976249dfc9613d2557b17aa608d7be03740a0` the
`packages/wotex-streams` archive supplied both the
[local session](../specs/WST.01-stream-values-and-lifecycle.md) and
[offline packet receiver](../specs/WST.02-protocol-profile-allocation.md).
Both toolchains produced the same archive on 2026-12-18.

| Elixir | Erlang/OTP | Package tests | Installed RTP consumer | Installed waveform consumer |
| --- | --- | --- | --- | --- |
| 1.18.4 | 27.3.4.18 | 34 passed | 3 passed | 4 passed |
| 1.20.2 | 29.0.4 | 34 passed | 3 passed | 4 passed |

Run `mix pkg wotex-streams test --warnings-as-errors` and
`mix pkg wotex-streams run --no-start bin/check_archive.exs` under each
toolchain. The minimum run used a separate package build directory. The
archive checker compared every member with the source tree, cleared inherited
build paths and built a fresh application for each consumer. Both depended
only on the extracted library. Each consumer count includes a check for
passive loading, the location of the compiled module, absence of the
coverage dependency and validation of the bundled sample.

## Observations

| Cases | What the tests established |
| --- | --- |
| WST01-T1 and T2 | Closed metadata, exact stream identities, bounded frames and original replay. An initial sequence greater than one could not prepare a binding. Retained IDs and status references detached 128 bytes from a 4,096-byte buffer. |
| WST01-T3 and T4 | A pending delivery occupied credit until the exact token was released. Blocking a start and terminating the owner stopped the worker even with a failed close. Killing a session left the consumer's sink grant in place. Only an explicit replacement grant and fresh epochs let a new session deliver a signed sample. |
| WST01-T5 | A local sample sink and an offline media receiver used independent ports and separate builds. Neither required a media engine. |
| WST02-T1 | Independently written packet bytes crossed both wrap points. A repeated sequence counted once. A late packet, a changed source, a different payload type and a full delivery slot produced distinct refusals. The next accepted packet exposed one missing frame. |
| WST02-T5 | The same 1,188-byte opaque payload produced identical protocol status with a missing, successful or failing processing callback. The sender report left clock trust unknown. |

These observations apply to one local temporary session profile and receiver
version 1.0.1. The application owned the sink grant. The tests do not establish
cross-host resource enforcement, remote cleanup, a live peer, protected media,
real decoding, rendering, recording or physical synchronization.

## Reproduction inputs

All digests use SHA-256. Paths are relative to `packages/wotex-streams`.

| Input | Digest |
| --- | --- |
| Hex archive | `07154ff7bf2f78da8766b18274a0c8d4aedc422adcbde6f21a711f768a3e02b3` |
| `mix.lock` | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |
| `bin/check_archive.exs` | `dd5ab9b015fe83498a4b81db79e9cafe488052d9525d146e5e59e2bdcc6b7b14` |
| `test/support/rtp_consumer.exs` | `277b4f5801fbaa402afa4e505e53859c51a89713658ca521c7b2abfba052229f` |
| `test/support/waveform_consumer.exs` | `02afc5e2f1bed86807d8c9373c9d11212f918dc8d6c2c80db1ed11d0f83c3f90` |
| `priv/schemas/stream.json` | `4050803a35a94bc5f272b1dd9ba4a084a0f84c4a4e284f13ac1b43097ab10aa4` |
| `priv/schemas/rtp.json` | `438083ad5e683651007cffea156ccf7df4d952ad6bfb0a83688d0127367f26b8` |
| `priv/vectors/session.json` | `4a013f80a413ead6fd513f2672f6cf2ecdf6b8db5f9de5fe8ccb1dfcc6e7189b` |
| `priv/vectors/rtp.json` | `c241ad29483e676899b23235d3563cbe5c8b12804e120ce031dd02ca161f2e2d` |
| `test/wotex/streams/values_test.exs` | `31a2c08140429bb17dad5cf7dede26e83c7bd56fd65402d07bf8c232f8f83d9f` |
| `test/wotex/streams/session_test.exs` | `82c75bba648473ed3944d7670ecc6759b84729cfa1e4681d62a3cb70d4781fa3` |
| `test/wotex/streams/rtp_test.exs` | `746bd6fd0cd4687fc022c827b33c416f96e9914bbd52e887db008f2b820dd189` |
