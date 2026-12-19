# Browser and native data channel checks

On 2026-12-19, the [receive profile](../specs/data-channel-v1.md)
in `packages/wotex-streams` at
`dbe0e41bdcf1046a42422b7b0655e594f7c45b30` ran with Firefox
153.9.0esr and aiortc 1.14.0. The evidence covers one direct data
channel between two processes in a private guest. It establishes no
media, relay, device, cross-network or general WebRTC compatibility.

## What reached the receiver

The native peer offered one application section. Firefox answered,
the native peer opened stream 1 and the browser sent a five-byte
challenge on the same connection. For each of two new connections,
the native peer checked the challenge and returned 1,024 binary bytes.
The browser checked every byte and computed the following digests.

| Connection | Challenge, hex | First and last received byte | SHA-256 |
| --- | --- | --- | --- |
| 1 | `0057ff0100` | 1 and 0 | `d686331c14fd88bad96326446e9d75bade98f89ce1d27bd0e0ebbbf401eb6f6d` |
| 2 | `0057ff0200` | 2 and 1 | `cb1591e5af7388b4c47cb6be2d05b1f6df11e3be613b55384572a080664154a4` |

Five fresh guests reproduced the two exchanges recorded in
`test/support/webrtc_peer.json`. Browser statistics showed exactly
one successful nominated UDP pair. Both candidates were host
candidates with the respective offered and answered UDP ports.
The native endpoint agreed with the single permitted dummy address.
The browser's local candidate used mDNS. The host checked the on-path
certificate against the offer and compared both sides' ICE usernames,
passwords and fingerprints across connections in memory. All changed.
The capture omits these private values.

## An open channel with failed ICE

An earlier pair using aiortc 1.11.0 carried both messages over the
older `DTLS/SCTP` negotiation. The installed consumer refused its
record. A separate modern negotiation exposed an important difference
between transport evidence and byte equality. The native peer learned
no remote candidates at the answer and reported failed ICE and
connection states. Its DTLS and SCTP states still read connected.
Firefox reported connected and received the complete second message.
The saved disagreement differs from the accepted observation only in
the native record. Replaying it at handoff returned `unauthorized`,
sent no frame and released the local attachment.

This disagreement recurred during a live run with a reused browser.
The installed binding refused the second open before start. Enabling
multicast on the dummy interface alone did not remove the failure.
The repeatable live runs below started a new browser and private
profile for each connection. They do not establish reliable reconnect
inside one persistent browser.

## Live attachment

A disposable Linux arm64 guest with no external network used loopback
for private signaling and one dummy interface for the approved peers.
The two peers and the installed Elixir consumer ran without root.
The guest permitted no privilege escalation. Firefox reported that
it could not create a user namespace. These results cover the data
channel and local attachment, excluding browser sandbox qualification.

The consumer compiled each extracted archive in production mode. A
private test driver connected `test/support/webrtc_session.exs` to
the browser and native peer. For every observation the browser sampled
the current descriptions, selected path, remote certificate and
channel, and the native process supplied its corresponding live
states. The driver checked that Firefox kept every original offer
line. It reported two extra lines in the browser's stored description.
The selected negotiation fields matched and the applied descriptions
remained fixed. No raw offer or answer reached the Elixir process.

| Archive producer | Ordinary runs | Connections | Delivered | Refused after closure | Local releases |
| --- | ---: | ---: | ---: | ---: | ---: |
| macOS | 3 pairs plus a closure pair | 8 | 7 | 1 | 8 |
| Linux | 3 pairs plus a closure pair | 8 | 7 | 1 | 8 |

Each successful attachment checked three observations at open, three
at start, one at renewal, one on receive and two for status. The
consumer compared every byte delivered through the session, attempted
a second handoff while the first held all credit, released the exact
token and checked for 1,024 accepted and zero queued bytes. The old
epoch refused on reconnect. Local release matched the session and
connection exactly once before normal session exit.

For the last connection of each closure pair, the browser received
the expected bytes and closed the data channel before submitting
them to the session. Both peers reported closed at handoff. After
eight observations the session returned `unauthorized`, released the
attachment and exited without sending the frame. The test host retired
the peer processes separately.

## Installed checks

All three hosts ran the package tests and `bin/check_archive.exs`
with a local build and then with each pinned archive. Each invocation
ran four isolated consumers. All 43 regular members had matching paths,
modes and bytes in both archives and the Git tree. The 243 consumer
cases include replay of the captured observations without live peers.

| Host | Elixir | OTP | Package | RTP | Waveform | RTSP | Data channel |
| --- | --- | --- | ---: | ---: | ---: | ---: | ---: |
| macOS arm64 | 1.18.4 | 27.3.4.18 | 80 | 3 × 8 | 3 × 6 | 3 × 6 | 3 × 7 |
| macOS arm64 | 1.20.2 | 29.0.4 | 80 | 3 × 8 | 3 × 6 | 3 × 6 | 3 × 7 |
| Linux arm64 | 1.20.5 | 28.5.0.10 | 80 | 3 × 8 | 3 × 6 | 3 × 6 | 3 × 7 |

Each macOS toolchain ran twelve unmodified cases in `webrtc_test.exs`
and repeated all twelve with each of 26 single replacements in
separate VMs. All changes failed through assertions. The 34 failures
per toolchain included 13 from omitting the six observation records,
14 from weakening track, port or approval checks, and seven from
changing expiry selection, basis comparison, receive or poll checks,
numeric equality or release confirmation. No other errors, skips or
exclusions counted.

| Input | SHA-256 |
| --- | --- |
| macOS package | `a4f2fa1452a08df8cd461179734ce9ad27174c4db4fbda68f0ba44ec076af36a` |
| Linux package | `d0a34405b040eebad52635cfc4923d27aded8364797f2ca3e7bf393d581f7c7a` |
| Implementation (two sources in order) | `5c1f145a5e6c916f38da3c6a32abd9b3d1b46eefcfe91467fcab797bbe8bf450` |
| lib/wotex/streams/webrtc.ex | `58a33e212f1d7ce9ae6749e42e14502d078d7a47a57735bbfbd8494e1802d498` |
| lib/wotex/streams/webrtc/receiver.ex | `5b6d92b4ebf931fc35f44b3b90a0fc17386fbf0633de2982fe56e3034dca4d03` |
| priv/schemas/webrtc.json | `368dbbfe3977ac4771a5b1c5067e89d905922933bcba11cf8a41d8d159f2c039` |
| priv/vectors/webrtc.json | `69e90299df0516b4a9001e725dc990b43eef6c0d4bc97510ab3752312461987f` |
| test/support/webrtc_peer.json | `f6ea1fc3805ce150f22b522d60230968c43e98b6f7ff1a752fb75e0a635510e8` |
| test/support/webrtc_consumer.exs | `b57ea7b5a1c0aec16697aa80705aac21138d4f035f1142369bc8e9d8f42c7b86` |
| test/support/webrtc_session.exs | `45ca0bd1ab45b21d3d477b4732d59376c682f5c0af030d858b0d9146e76ea118` |
| test/wotex/streams/webrtc_test.exs | `66581318e02e320c8700e050face648598384fb42a6245cef35487bbfc709540` |
| bin/check_archive.exs | `cfdb7a92fa87c77edd1e44bae34957a642d4b40233e61730519777ee9c2948d7` |
| mix.lock | `08df887d770885033c3fc24cbd800a975c1662a86f5a9470e3f3f18e0e066454` |

Reproduce the installed replay from the repository root with each
toolchain and a cached dependency set. Supply an absolute archive path
and its corresponding digest on the last invocation.

```bash
export MIX_ENV=test HEX_OFFLINE=1
mix pkg wotex-streams test --warnings-as-errors
mix pkg wotex-streams run --no-start bin/check_archive.exs
mix pkg wotex-streams run --no-start bin/check_archive.exs \
  --archive "$ARCHIVE" --sha256 "$DIGEST"
```
