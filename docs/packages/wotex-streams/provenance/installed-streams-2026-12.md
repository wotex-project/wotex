# Stream delivery from two installed consumers

At repository commit `578c466f0fe8bc527890fd48024bcbf178f4ade0` the
`packages/wotex-streams` archive supplied both the
[local session](../specs/WST.01-stream-values-and-lifecycle.md) and
[offline packet receiver](../specs/WST.02-protocol-profile-allocation.md).
Both toolchains produced the same archive on 2026-12-19.

Commit `e6e773eef0fc04249044896b5c55172674bba7d0` contains the same
Git tree as the tested revision.

| Elixir | Erlang/OTP | Package tests | Installed RTP consumer | Installed waveform consumer |
| --- | --- | --- | --- | --- |
| 1.18.4 | 27.3.4.18 | 41 passed | 6 passed | 5 passed |
| 1.20.2 | 29.0.4 | 41 passed | 6 passed | 5 passed |

Run `mix pkg wotex-streams test --warnings-as-errors` and
`mix pkg wotex-streams run --no-start bin/check_archive.exs` under each
toolchain. The minimum run used a separate package build directory. The
archive checker compared every member with the source tree, cleared inherited
build paths and built a fresh application for each consumer. Both depended
only on the extracted library. Each consumer count includes a check for
passive loading, the location of the compiled module, absence of the
coverage dependency and validation of the bundled sample.

Before compiling the reader, the archive checker hashed the extracted
registration source, packet parser and receiver in order. It also hashed
the schema and vector files separately. The installed consumer used these
three digests and its own expected roles, operations, version and reference
names to construct the pin. This checks registration correspondence within
the archive. Approval of a particular release belongs to the consumer.

## Observations

The session ignored an unrelated monitor reference during start and at rest.
Two role exits produced one loss notice and one local release. The waveform
consumer also removed a second role while its release callback was waiting.
The callback finished once. A separate local callback that never confirmed
was cancelled. The original close returned `cleanup_unconfirmed` and could
not run again.

| Cases | What the tests established |
| --- | --- |
| WST01-T1 and T2 | Closed metadata, exact stream identities, bounded frames and original replay. An initial sequence greater than one could not prepare a binding. Retained IDs and status references detached 128 bytes from a 4,096-byte buffer. |
| WST01-T3 and T4 | A pending delivery occupied credit until the exact token was released. Blocking a start and terminating the owner stopped the worker even with a failed close. Killing a session left the consumer's sink grant in place. Only an explicit replacement grant and fresh epochs let a new session deliver a signed sample. |
| WST01-T5 | A local sample sink and an offline media receiver used independent ports and separate builds. Neither required a media engine. |
| WST02-T1 | Independently written packet bytes crossed both wrap points. A repeated sequence counted once. A late packet, a changed source, a different payload type and a full delivery slot produced distinct refusals. The next accepted packet exposed one missing frame. |
| WST02-T5 | The same 1,188-byte opaque payload produced identical protocol status with a missing, successful or failing processing callback. The sender report left clock trust unknown. |

The local session rejected an installed floating-point clock rate or frame
limit and refused to confirm cleanup with a floating-point queue count.
The host made no start call when its result exceeded the limit by one byte.
The exact limit passed. Reordered frames left the latest-sequence duplicate
count unchanged in both directions.

The installed packet sender supplied 51 datagrams at the maximum sequence
and timestamp steps, crossing three sequence rollovers. The receiver counted
149,950 missing frames and delivered 51 bytes. The 102 attempts one step
beyond either limit produced no frames. Separate sessions exercised all 64
CNAME lengths with changed names, stale reports and excess padding.
The reader refused synthetic RTSP 1 and 2, ONVIF Media and Media2, WebRTC,
Sendspin and SRTP references. These refusal checks cover profile selection.
They do not exercise negotiations or peers for those protocols.

These observations apply to one local temporary session profile and receiver
version 1.0.1. The application owned the sink grant. The tests do not establish
cross-host resource enforcement, remote cleanup, a live peer, protected media,
real decoding, rendering, recording or physical synchronization.

## Reproduction inputs

All digests use SHA-256. Paths are relative to `packages/wotex-streams`.

| Input | Digest |
| --- | --- |
| Hex archive | `a315de977f5f8502c63c403dab4066536222fcbf6d23d0daad5bde34665a1513` |
| `mix.lock` | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |
| `bin/check_archive.exs` | `f67b1e76bb9e12b4c6e3d2960fc99ef432cac6b94caa8964316960269f37cd5e` |
| `test/support/rtp_consumer.exs` | `841ef4cce01d33bf2fa079bcef2679f28c13dfd473aa2149a53ccb80874f5cd0` |
| `test/support/waveform_consumer.exs` | `1b1dd91bc9b6ab8b1e718fae142295550e0521ec40995c0212d0e10bf38e26f9` |
| `priv/schemas/stream.json` | `4050803a35a94bc5f272b1dd9ba4a084a0f84c4a4e284f13ac1b43097ab10aa4` |
| `priv/schemas/rtp.json` | `438083ad5e683651007cffea156ccf7df4d952ad6bfb0a83688d0127367f26b8` |
| `priv/vectors/session.json` | `4a013f80a413ead6fd513f2672f6cf2ecdf6b8db5f9de5fe8ccb1dfcc6e7189b` |
| `priv/vectors/rtp.json` | `c241ad29483e676899b23235d3563cbe5c8b12804e120ce031dd02ca161f2e2d` |
| `test/wotex/streams/values_test.exs` | `31a2c08140429bb17dad5cf7dede26e83c7bd56fd65402d07bf8c232f8f83d9f` |
| `test/wotex/streams/session_test.exs` | `e68a9f73cc7a246b2be0a68c9d0264bd399beafa2f0d79725fc721c8fdee14d7` |
| `test/wotex/streams/rtp_test.exs` | `746bd6fd0cd4687fc022c827b33c416f96e9914bbd52e887db008f2b820dd189` |
| `test/support/peer.exs` | `9a1ba28905cae73a5ed701ce86ebd9827e710ff99e3dbbf7b10c238c611ab365` |
