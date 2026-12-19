# Receiving a paired Sendspin player stream

Version 1.0.0, accepted on 2026-12-19 for
[WST.02](WST.02-protocol-profile-allocation.md#profile-allocations), case WST02-T4.

## One player on an existing stream

Attach a [local session](WST.01-stream-values-and-lifecycle.md) to
one existing Sendspin core v1 connection. A single server feeds its
own buffered source to one paired `player@v1` in a group of one.
The host owns the server, player, source, current group, credentials,
clock filter and both transport endpoints. Never discover a player,
start remote playback, acquire a microphone or select an output device
from a registration or a control.

Use [Sendspin revision ee8aad9](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md)
and the [aiosendspin 10.0.2 distribution](https://pypi.org/project/aiosendspin/10.0.2/)
at [d024f53](https://github.com/Sendspin/aiosendspin/tree/d024f53895cdb6d13d804c8343ecdf3659dfbe62).
The selected SDK runs outside the library. It handles the complete
protocol, including extensions, framing, fragmentation and unknown
fields. The closed records below are observations made by the
consumer. They are never sent to the peers.

* Allow only a private, approved WebSocket connection initiated by the
  player at `/sendspin`. Use the existing long-term pairing and the
  [server-initiated Noise handshake](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L224-L245)
  with the client selecting `25519_ChaChaPoly_SHA256`. Require both
  expected identities and [the protected hello and activation exchange](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L319-L350).
  Refuse unpaired and temporary sessions, clear application data,
  alternate suites and silent compatibility modes.
* Require [playback alone](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L547-L565),
  a converged [four-timestamp clock filter](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L432-L450)
  and current availability. The SDK owns the time exchange and
  [wire arrival measurement](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L596-L611).
  Keep servicing the peer on withdrawal as required by the
  [availability rules](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L633-L665).
* Match the [current group identifier and stream](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L708-L768)
  on both ends. Check the full native member set separately. A friendly
  name cannot identify the group. Reject a replacement, a second target,
  another source or any takeover, even if the player stays connected.
  Keep a generation counter across every change so a return to the
  earlier visible state cannot restore an old approval.

## Installation and ownership

`Wotex.Streams.Sendspin.registration/0` returns the exact registration.
Take the id, version and sorted sets from `priv/schemas/sendspin.json`.
Use lowercase SHA-256 of those bytes for the profile, each named
contract and the `pcm` format. Hash `priv/vectors/sendspin.json` for
`vectors`. For `implementation` hash the concatenation of `sendspin.ex`,
`sendspin/packet.ex` and `sendspin/receiver.ex` in that order under
`lib/wotex/streams/`. Append a colon and the subordinate name to the
base id. The host checks the installed package and the actual helper
code and dependencies independently.

`Sendspin.install(pin, descriptor, limits, approval, ports)` first checks
`Registration.check/5` for `open`. Require a single receive track with
the registered role and format, an empty `requires` list, exactly 4,800
maximum frame bytes and a 1,000,000/1 source clock. Otherwise return
`unsupported_format` after the common registration checks.

Use exactly the string keys `descriptor`, `basis`, `session_epoch`,
`stream_epoch`, `clock_epoch` and `association` for private approval.
Match the entire descriptor, independent basis and session, stream
and local clock epochs. The association contains only the following
distinct private references. Use 32 lowercase hexadecimal characters
for each reference, basis and epoch. Never include a key, credential,
network address or native identifier in these values.

| Reference | What the host approves |
| --- | --- |
| `connection_ref` | One authenticated connection and both endpoints |
| `helper_ref` | Verified helper installation and process generation |
| `server_ref`, `player_ref` | Exact paired peer identities |
| `pairing_ref` | Current long-term pairing generation |
| `group_ref` | Native group and membership generation |
| `source_ref` | Exclusive buffered source and ownership generation |
| `stream_ref` | One continuous native stream generation |
| `clock_ref` | Current synchronization generation |
| `server_clock_epoch` | The track's server clock epoch |

Use exactly the atom keys `:observe`, `:project` and `:release` with
arities 2, 3 and 2. Require approval and expected observation to fit the
control limits. Malformed inputs return `invalid_input`, a mismatched
approval returns `stale_basis`. Merge the returned private options into
the session. Admission repeats the checks, reserves the profile id and
requires exact operations and no flags. Installation and startup call
none of the ports. Grant the resulting pid exclusive access before
`open`. Set finite host limits for helper work, negotiation, receipt,
buffering and cleanup. No fallback or automatic retry is available.

## Live checks

At each normal check, including polls, require the independent session
guard and then `observe.(session_pid, operation)` within the same
worker budget. Supply `{:ok, observation, until_us}` with signed 64-bit
expiry on the session clock. Apply the earlier expiry. Obtain the
observation independently from live state. Require the exact following
records with string keys, integer counts and no additional fields.

* `association` matches all ten current references.
* `connection` has `helper` equal to `aiosendspin-10.0.2`, `core` 1,
  `state` set to `connected`, `pattern` set to `KKpsk2`, `suite` set to
  `25519_ChaChaPoly_SHA256`, `pairing` set to `long_term`, `activities`
  equal to `["playback"]` and `active_roles` equal to `["player@v1"]`.
* `group` has `members` equal to the single-element list of the current
  player reference, `state` set to `playing`, `source` set to `exclusive`
  and `takeover` set to `none`.
* `player` has `availability` set to `available`, `clock` set to
  `synchronized`, `buffer_capacity` 131,072, `required_lead_time_ms` 300,
  `min_buffer_ms` 20 and `output_delay_ms` 0.
* `stream` has `starts` 1, `clears` 0, `ends` 0, `codec` set to `pcm`,
  `sample_rate` 48,000, `channels` 2, `bit_depth` 16 and `codec_header`
  null. Advertise this format alone and require the same start format.

An absent, malformed, expired or changed observation fails the guard
with `unauthorized`. Retire on guard loss. Apply normal role-loss,
lease, deadline and cancellation rules. Local `start` enables receipt
only. A repeated original returns a historical result. Neither calls
the SDK to start a stream.

## One chunk per handoff

The producer calls `Sendspin.ingest(session, packet, connection_ref,
stream_epoch, receipt)` with the complete authenticated
[player body](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L1315-L1330)
or its byte-exact reconstruction from the SDK callback. Use type 4,
a signed big-endian 64-bit server presentation time in microseconds
and an unsigned big-endian 32-bit `send_ahead`. The payload is exactly
1,200 pairs of [signed little-endian 16-bit samples](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L1219-L1245)
in left, right order. One chunk spans 25,000 microseconds. The SDK must
enforce [server buffer accounting](https://github.com/Sendspin/spec/blob/ee8aad9660fc57345e726a888486f47f66a41f97/README.md#L1373-L1378)
for all 4,813 bytes until completion. Releasing a local token frees
4,800 bytes of local credit only.

Validate the envelope, including both reference shapes and WST.01
receipt, before copying or queuing. Reject bodies above 4,813 bytes
with `invalid_input`. Only the installed producer can offer a body,
only during local activity. Refuse a different connection, stream
epoch or receipt clock with `stale_basis`, `stale_epoch` or `clock_lost`
respectively. The receipt is the local callback observation. Reject
a future receipt or one older than 250,000 microseconds with `deadline`.
Reject a shorter body, another type, negative server ticks or an
off-grid or excessive forward step with `protocol_error`.

Anchor sequence 1 at the first accepted presentation time. Require
1 to 40 whole chunk intervals between successive accepts. Count a gap
for missing intervals. Return `original_retired` for a regressing
receipt or a prior timestamp. Count only repeats of the latest accepted
timestamp with a current receipt as duplicates. A refusal advances
neither sequence nor accepted bytes.

After checking local credit, run `project.(session_pid, clock_ref,
timestamp_us)` within the current guard budget. Require
`{:ok, clock_ref, timestamp_us, play_time_us}` with exact echoes and
a signed 64-bit integer projection by the current SDK filter onto the
session clock. Recheck authority before handoff. Require a fresh
receipt and a strictly increasing projection in the next 2,000,000
microseconds. Reject a late chunk with `deadline`. Retire on absent,
invalid, regressing or implausibly distant projection with `clock_lost`.
Do not use `send_ahead` to project or schedule anything.

Deliver the unchanged payload, source ticks, receipt, sequence and
empty flags under normal session credit. Return `{:ok, timing}` with
canonical decimal strings `timestamp_us`, `play_time_us` and
`send_ahead_us`. Return null for the last field at either saturation
limit, 0 or 4,294,967,295. These observations establish no trusted
clock, playback, speaker selection or physical synchronization.

## Retirement and independent vectors

On local close after prepare, run `release.(connection_ref, context)`
once. Require `:ok` and confirmed worker exit within the local cleanup
deadline. The host monitors the session, handles unprepared loss and
retains custody on uncertain release. Continue handling native clears
and ends separately. Remote tail remains unknown. Any native restart,
clear, reconnect, clock reset, pairing, group or source change requires
fresh approval, session and stream epochs.

For chunk numbers 0 and 1, generate stereo pairs `(i, -i)` for 1,200
successive indices starting at `1,200 * n`. For the first synthetic
packet use header `04 00000000000f4240 000493e0`. Compare the same
two payloads with independently paired software peers and use their
actual timestamps, projections and lead fields for replay. Withdraw
availability and change the group in separate runs. Require zero
additional handoffs, one local release and no second native start.
