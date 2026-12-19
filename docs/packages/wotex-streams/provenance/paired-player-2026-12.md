# Paired player and installed protocol checks

On 2026-12-19, `packages/wotex-streams` at
`d117882b7bc6d7ed4ff3cf3ca67df525497515ae` received stereo PCM from
an independently paired software server and player. The same two
package archives exercised all five [protocol cases](../specs/WST.02-protocol-profile-allocation.md#acceptance-and-sources).
The results apply to the selected roles and formats only. No test
used a speaker, camera, microphone, shared network or remote device.

## What reached the player

Use the [paired player contract](../specs/sendspin-player-v1.md)
and [Sendspin revision ee8aad9](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md).
The helper was [aiosendspin 10.0.2](https://pypi.org/project/aiosendspin/10.0.2/)
at [d024f53](https://github.com/Sendspin/aiosendspin/tree/d024f53895cdb6d13d804c8343ecdf3659dfbe62).
The wheel had SHA-256
`373b8bda8986e0ceafd699b505b7947eceade4dd03e239131a29071436c29b69`.
The verified manifest of the 23 Python wheels had SHA-256
`5cc71b7996e490e162088d21b43da66eadf100d4c1432fe49acba041a75099aa`.
The SDK ran under Python 3.13.5 in a disposable Linux ARM64 guest
with loopback as its sole interface. Neither the SDK nor the driver
ships in the package.

For each connection, create two fresh synthetic SDK identities
and a matching long-term pairing in memory. Disable unencrypted
and legacy modes, use the configured ChaChaPoly suite and serve one
private WebSocket path. Check the expected player and server, the
encrypted connection, pairing category, negotiated roles, playback
activity and both group views. Wait for synchronization and availability
before starting the single native stream. The SDK owns the handshake
and time exchange. These checks cover its public observations and
configuration. They do not independently verify the cryptography
or the time filter.

Submit two synthetic ramps. An earlier trial with two 960-sample
inputs produced one complete 1,200-sample callback. Using two inputs
of 1,200 samples per channel produced two complete chunks exactly
25,000 microseconds apart. The SDK's public header packer reconstructed
each 13-byte header from the callback. An independent big-endian
packing of the message type, server timestamp and send-ahead value
matched every reconstructed header. The receipt is the local callback
time. The fixture contains no raw network recording or identity.

| Index on the left channel | Right channel | Payload bytes | SHA-256 |
| --- | --- | --- | --- |
| 0 through 1,199 | Negated left | 4,800 | `d80a72fb8a1401400fab6133f57a0c8fbf094b2c9406ea39e61be18afec66f96` |
| 1,200 through 2,399 | Negated left | 4,800 | `81b6462a90274760aed703dd4bf67d2077031376093be6440e939956f9fbdf20` |

`test/support/sendspin_peer.json` retains three separate runs. Each
has one start, two chunks and one end. The six callback observations
matched the common current record. The final change in each run
records the fields that differed. Integral millisecond values are
stored as integers. After an ordinary end, the group still reported
playing. Waiting for a group stop alone timed out. A change to a fresh
solo group kept the same player and availability. Withdrawal left the
player connected and paired. None of these states permits another
handoff under the old approval.

## Live handoff and retirement

Compile the extracted archive and the separate consumer session helper.
Run an application-free VM against those modules. For each of the
following four cases, attach one supervised session to a fresh pair.
Read both peers at every guard, including the guard after projection.
Call the synchronized player's filter for each offered timestamp.
In the loss cases perform the change after computing the second
projection and before returning it to the receiver.

| Native state during the second projection | Session outcome | Accepted bytes | Local releases |
| --- | --- | --- | --- |
| Same player, group, source and stream | Both chunks, then explicit close | 9,600 | 1 |
| Stream ended while the group reported playing | Second offer refused | 4,800 | 1 |
| Player withdrew availability | Second offer refused | 4,800 | 1 |
| Player moved to a new solo group | Second offer refused | 4,800 | 1 |

Run all four cases three times per archive. Across 24 connections
the host made 276 observations and 48 projections. It received 30
unchanged payloads, 18 `unauthorized` results and 24 correlated
local releases. In each session, replaying the original start caused
no second native start. The receiver checked each local token and
queued bytes were zero at release. The native peer continued to
process its own stream end. Explicit second-target and source-takeover
inputs were tested separately by changing observations. No second
player or external playback service was activated.

The 19 package cases in `test/wotex/streams/sendspin_test.exs`
also exercise missing fields, wrong helper, stale epochs, a full
queue, clock regression, mid-projection loss, blocked callback
retirement and unconfirmed release. On each macOS toolchain,
33 isolated changes to format checks, interval arithmetic, receipt
age, header decoding, projections, counters and release handling
produced 85 assertion failures. Every changed version failed an
assertion and the unchanged control passed. Three earlier changes
that also broke test setup were excluded and replaced with boundary
changes that kept setup valid.

## The same archives across profiles

The common files and consumers were checked again at the revision
above. Earlier records describe how the inputs were constructed.

| Case | Additional check and observable outcome |
| --- | --- |
| WST02-T1 | For each archive, generate four fresh [FFmpeg 9.1 sender files](offline-sender-2026-12.md). Independently unpack the report, headers and sample ramp. Verify the four packets across sequence wrap and refuse the other SSRC, CNAME and payload type. |
| WST02-T2 | Repeat the [loopback RTSP exchange](rtsp-control-2026-12.md) with a new endpoint for each archive. The six request and reply strings matched after endpoint substitution. Verify SETUP, PLAY and TEARDOWN, service and destination refusal, timeout and rejection of RTSP 2.0. |
| WST02-T3 | Repeat the [Firefox and aiortc checks](browser-receipt-2026-12.md) on both archives. Eight new connections produced six exact 1,024-byte handoffs, two refusals after real closure, 76 guard observations and eight local releases. The guest again reported a user namespace restriction. These runs do not qualify the browser sandbox. |
| WST02-T4 | Check the paired player outcomes above, plus the independent installed replay of three runs and refusal of changed approval and timing. |
| WST02-T5 | Repeat all five [consumer processing cases](consumer-processing-2026-12.md). The in-memory WAVE output matched the independent 4,796-byte Python file. FFmpeg recovered all 4,752 original bytes. |

The fresh sender and client checks used disposable copies of the
tests with independent expected timestamps and destinations. The
WAVE comparison wrote the consumer output to the temporary workspace.
The archives were unchanged. These additional runs are separate from
the unmodified installed suites below.

## Repeating the installed checks

```sh
mix pkg wotex-streams test --warnings-as-errors
mix pkg wotex-streams run --no-start bin/check_archive.exs
mix pkg wotex-streams run --no-start bin/check_archive.exs --archive "$ARCHIVE" --sha256 "$DIGEST"
```

At the repository root, use the exact checkout, an absolute archive
path and the corresponding pin. Run once with a fresh build and once
with each of the two pinned builds. On macOS ARM64 with Elixir
1.18.4 and OTP 27.3.4.18, macOS ARM64 with Elixir 1.20.2 and OTP
29.0.4, and Linux ARM64 with Elixir 1.20.5 and OTP 28.5.0.10, all
99 package cases passed. Each of the nine installations passed
eight RTP, six waveform, six RTSP, seven WebRTC and seven Sendspin
cases, 306 in total. The checks use captured inputs and do not start
the independent peers.

The archive digests differ. All 48 extracted regular files matched
the Git checkout in names, bytes and permission bits. Commit
`d117882b7bc6d7ed4ff3cf3ca67df525497515ae` has package tree
`e67c5a5dd514fe207f612fa7f8ba9eb1a3e2a3d0`.

| Input | SHA-256 |
| --- | --- |
| macOS archive | `bc33786da9371737e50f0d980232814fb342863e6a3a626e1d22423f60aa59a2` |
| Linux archive | `8ec4cf2cb377b5cab4f3670f7f345581a67ac831ec42bebf57be98f4bda5dec8` |
| Implementation (three sources in order) | `ff2ba70e62dc87b22345f2bb1207397902f94975c4302c4193f4f3b8ff4ce9ba` |
| lib/wotex/streams/sendspin.ex | `70c88d2324f15990f76ee8e85eaaadbb6acf954a528ffed19b43b97da90f4e28` |
| lib/wotex/streams/sendspin/packet.ex | `4f3f663cd5e4e20889b5d0c3cb6b3ba968610b67170b14b1dda75c7bafc6b81c` |
| lib/wotex/streams/sendspin/receiver.ex | `eede68420a9c40eed11ea15868baa0009c573508445711a026c47fa91ac31db9` |
| priv/schemas/sendspin.json | `c791916ab55b7b8121bee99958780875b58bad9f6806ade860103e2689d277ce` |
| priv/vectors/sendspin.json | `7fd2de3c565b11d95fd34f6748b80444f62700e37b3c595993f34e97f6387269` |
| test/support/sendspin_peer.json | `2641fcfe042050abd8bc5d00c6b4febd436a98566d8079485c951a20b9761dce` |
| test/support/sendspin_consumer.exs | `712927570e7a0a8c2cfada2165d1af4d03c12661ec417b92c4a394e281f68528` |
| test/support/sendspin_session.exs | `a12adeca5ac34bf86ea37fc713b602d4620fa0c5bab7c994136cbc0b714e5979` |
| test/wotex/streams/sendspin_test.exs | `9f3d1c27c3f8d280aa62618e5a52070f619cab0644f6cab41120ed7c3325f168` |
| bin/check_archive.exs | `ce586a5ca72e1d19309794908214a9e46a0ae82212fc9bb61f18fda5ea1228fe` |
| mix.lock | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |
