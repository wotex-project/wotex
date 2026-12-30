# WZG.02 — Network continuity, interviews and ZCL

Version: 0.19.0-target. The catalogue records implementation status separately.

## Network identity and security

**WZG2-01.** Distinguish coordinator IEEE identity, PAN/extended PAN, channel, network-key sequence, peer link keys and security counters. Key material remains private. A 16-bit network address is a route, not durable identity. Permit-join is explicit, scoped where supported and time-bounded; closing it is observable. Install-code support and insecure enrollment fallbacks are declared capabilities, not assumed protections.

**WZG2-02.** Backup and restore must preserve the selected stack's key/counter continuity. An old backup is not safe merely because its checksum is valid. Before restore, isolate the old coordinator and follow the backend's supported counter/identity procedure. If continuity cannot be established, refuse restore and require an explicit rekey/re-enrollment recovery. Never silently reset outgoing frame counters, clone a live coordinator or promise portable restore across chipset families.

The [pinned SDK persistence review](../decisions/pinned-sdk-persistence.md)
records separate/deferred NV saving, build-dependent counter increments and
private-read access behavior. These sources do not establish an atomic image,
a current high-water counter or old-coordinator isolation. Raw NV and reset
commands remain outside ordinary admission. There is no built-in TI
persistence procedure. The offline protocol below requires a separate,
qualified consumer implementation.

Channel migration, key rotation, network healing and leave/rejoin are separate finite administrative operations. No automatic factory reset, mass re-pair or security downgrade after transient loss. Return partial outcomes where some devices did not migrate.

`Wotex.Zigbee.inspect_network/2` supplies the finite metadata observation
profile owned by WZG1-04. It obtains local raw IEEE, capability/state and
association evidence, then PAN/extended PAN, parent, channel and state under
one deadline. Preserve the original replies, owner epoch, observation times,
partial issues and any disagreement between reported short address/state.
Unknown and uninitialized values remain visible. Matching sequential metadata
is not an atomic network image, credential/counter continuity or proof of
commissioning, radio authentication or reachability. The workflow reads no
keys or counters and performs no joining, reset or configuration change.
Qualify the private key and counter inventory independently under isolation.

### Offline custody and continuity

**WZG2-02a.** Close all live serial owners. The offline port is
`Wotex.Zigbee.Continuity.Store`. A consumer custody process supplies an
adapter, opaque handle, separate one-use permission for the operation and
a timeout of 1–60,000 ms. No operation uses raw host commands or starts a
radio. Supplying a profile or snapshot locator grants no authority.

`Wotex.Zigbee.Continuity.Profile` pins the TI CC26x2 family, exact model and
revision, serial identity, version, firmware and policy digests, coordinator
IEEE identity, extended PAN, PAN, channel and active network-key sequence.
Compare live observations with `Wotex.Zigbee.Continuity.Profile.matches?/3`
before shutdown when available. Require a pinned firmware observation and
two complete matching metadata readings from the same epoch for this
comparison. Copied decoded values must agree exactly with their raw bytes.
The adapter must independently check the actual installed builds, private
state, policy and target under isolation. The selected profile requires a
closed network, install codes, no insecure fallback and unique peer keys.

Reserve, prepare, commit and read back under a fresh attempt reference and
one monotonic deadline. Reservation may shorten it. The adapter binds the
caller and exact intent, excludes concurrent administration, isolates the
source and keeps the target offline. A denied or ambiguous reservation
cannot prepare. Preparation is private staging and observation only. Check
the exact attempt, profiles, exclusive isolation, closed joining, qualified
atomic procedure, security policy and independent durable generation before
commit. At commit the adapter must atomically recheck all constraints and
the unchanged staged contents and advance the generation once. Each store
must fence expired reservations and dead callers independently of the host.

Within custody only, use transaction-local references to compare private
key identities. Require the active network transmit high-water value and,
for every enrolled peer, the incoming network floor and both link-key
counters. Admit up to 256 distinct nonreserved IEEE peer identities and
unsigned 32-bit counters. Refuse missing keys, mismatched key associations,
extra scopes, pending rotations and any unrepresented private state. No
comparison value, key reference or counter appears in a public receipt.

- `Wotex.Zigbee.Continuity.backup/4` requires one coherent snapshot with the
  same inventory as the independent durable ledger and no smaller counters.
  Publish an authenticated sealed artifact at the next generation only if
  the generation and transmit counters leave room for a later import.
  Return a locator containing the source profile, generation and SHA-256
  of the sealed artifact after matching readback.
- `Wotex.Zigbee.Continuity.restore/5` requires the exact authenticated
  current locator. Only the target serial identity may differ. Reject an
  old generation or a counter below the durable high-water record. Advance
  every transmit counter strictly from the image, never decrease any
  incoming floor and leave all counters below exhaustion. Never apply
  a generic restart increment. Consume the image on commit.
- `Wotex.Zigbee.Continuity.rekey_and_reenroll/5` is separate recovery under
  its own permission. Preserve coordinator IEEE identity, chip, build and
  security policy. Require a different extended PAN, a fresh network key,
  an empty peer inventory and no image. Retire the old network and its
  images. Actual peer re-enrollment requires separate authorization.

After a commit attempt, require independent readback of the exact target,
generation, disposition, locator, closed joining, isolation, security,
resident inventory and durable watermark. The confirmed outcomes are
`:stored`, `:restored_offline` and `:reenrollment_required`. Local malformed
or incompatible inputs fail before dispatch. `:refused` means the port
received no commit. Any ambiguous commit or readback yields `:unconfirmed`,
without retry or rollback. Release only this attempt once after reservation
was tried. Report release failure separately even after confirmed readback.
Callbacks must honor deadlines and return promptly. Neither release nor
successful readback permits physical activation or proves continuity on
real devices. Keep both coordinators isolated until an independent consumer
procedure authorizes a single activation.

### Installed offline store exercise

The test consumer in `test/support/disk_continuity_store.ex` and
`test/support/continuity_files.ex` implements a synthetic, closed pair of
coordinators. Only the test supervisor can authorize a named caller,
operation and target. Use independent one-use grants. Competing attempts
must leave the original reservation intact. Fence a dead or expired
caller even if it never runs the release callback.

Use a new private local directory and an ephemeral sealing key per test.
Write separate authenticated resident data, images and generation records.
Bind each role and generation when sealing. A published generation names
its resident object, stores its own watermark and identifies at most one
available image. Check the latest record and referenced objects again at
commit. Reserve a new generation directory before atomically linking
its complete record. An empty directory, including after process death or
loss of the latest record, must block all subsequent operations.
After confirmed store death, recover under the same test authority. Never
infer a commit from staged objects or fall back from an invalid head.
Use explicit transmit allocations for this fixture only.

Run `bin/check_archive.exs --continuity-consumer` against the extracted
package. Check loss of the store on both sides of publication, one-time
restore, refusal of changed or stale images, competing owners, caller
death, expiry and separate re-enrollment. No test may start a serial
owner. This procedure exercises process loss on a private local
filesystem. It cannot qualify power loss, rollback of the whole volume,
firmware persistence, actual device isolation or radio counters.

The local permit-join profile uses `Wotex.Zigbee.PermitJoin` and
`Wotex.Zigbee.permit_join/4` under WZG1-04. The consumer explicitly selects
the expected coordinator IEEE, extended PAN, PAN, channel and a 0–254 second
duration; zero requests closure. Fresh complete matching metadata precedes
each consumer credential authorization. The port qualifies resident keys,
counters, Trust Center policy, install-code capability and any enrollment
fallback without returning private material. Authorization and matching
metadata each prove no secure enrollment or key continuity.

One deadline and caller monitor cover inspection, custody and NCP admission.
The finite authorization horizon reserves the requested duration before
dispatch; it does not prove physical window start/end timing. Results retain
available readings and admission, while raw management responses and local
duration changes remain separate queued observations. An old uncorrelated
management success cannot confirm a later close request. Drain the local
zero-duration indication and drop count where available; absence is unknown.
No automatic closing command, retry, network formation, reset or key change
follows. Remote/broadcast joining, qualified insecure fallback and actual
enrollment/closure remain unclaimed by this local software profile.

The finite channel-migration profile under WZG1-04 uses
`Wotex.Zigbee.ChannelMigration` and `Wotex.Zigbee.migrate_channel/5`. Fresh
expected-network metadata, current custody for every selected peer and
consumer credential authorization precede one broadcast/local-copy request.
The consumer qualifies installed network-manager support, update-ID headroom,
administrative pacing and settling delay. SDK source resolves the PDF's
broadcast-mode and reply-ID errors; literal vectors and digests live in
`test/support/profiles/zdo-channel-migration-mt-r1.14.json`.

One explicit timer precedes fresh target-channel metadata. The receiver then
reads Basic ZCLVersion once from each of `1..32` consumer-selected endpoints
under current route custody, using fresh retired AF/ZCL tokens. Preserve
NCP admission, APS confirmation, source/header matched ZCL records and original
security disposition separately. A missing application response after SREQ
admission may remain partial while a later peer responds. An unanswered SREQ
ends the epoch because its late uncorrelated reply cannot safely complete a
later probe. One original deadline and credential horizon cover the cohort;
dispatch reserves the qualified settling delay before that horizon.

The result retains both local readings and every requested peer, including
unprobed peers. `observed_cohort` means target coordinator channel and complete
Basic observations for the selected cohort, not all devices in the network or
independently verified per-device radio channels. Local-copy status alone proves
no broadcast delivery; sleepy devices may remain unconfirmed. Any administrative
dispatch ends this owner after observations, even when the local-copy send
fails. Reopen and adopt fresh custody before further operations. Recovery,
rollback, healing, leave/rejoin and key rotation remain separate explicit
requirements; no retry, reset or mass re-pair follows.

The finite key-rotation profile under WZG1-04 uses `Wotex.Zigbee.KeyRotation`
and `Wotex.Zigbee.rotate_key/5`. Expected network identity, a non-wrapping next
sequence, qualified distribution/switch delays and a `1..32` peer cohort are
inert request fields. Consumer custody independently qualifies the current
sequence, fresh key, resident security, counters and exact firmware support.
One update authorization and a private one-use owner writer precede broadcast
distribution. Fresh matching metadata and separate switch authorization follow
the distribution delay. A switch and settling delay precede fresh metadata
and one source-matched Basic probe per peer. All stages share one shortened
caller/custody/authorization deadline and caller monitor; dispatch reserves
the qualified delays. Exact source/layouts and switch/reply vectors live in
`test/support/profiles/zdo-key-rotation-mt-r1.14.json` without key fixtures.

Update and switch send status remain separate. The pinned SDK can alter its
local alternate key or schedule a local switch after a failed send, so failure
cannot imply no effect. Every attempted key write closes this owner after
available observations, without reset, rollback or automatic retry. Public
results retain all three snapshots and every peer, including unprobed peers.
`observed_cohort_after_switch` establishes complete Basic observations only;
these identify neither the active key nor its counters. `activation` stays
`:unconfirmed`, including when the NCP security flag is true. Independent
router/sleepy-device sequence and counter evidence remain necessary before
claiming successful rotation. Backup/restore and continuity recovery remain
separate obligations.

## Discovery and interview

**WZG2-03.** Joining creates a candidate. Obtain bounded node, active endpoint and simple descriptors plus selected Basic attributes. Interview policy must handle unavailable/sleepy devices without an endless retry loop. A standard-required enrollment response is allowed only in the explicitly admitted commissioning scope; broad device configuration is not a side effect of inspection.

Manufacturer/model strings are untrusted evidence, not cryptographic attestation. Preserve duplicates, conflicts and unknown descriptors. A consumer performs profile/Thing admission.

The discovery profile adopts [ZigBee Specification, document 05-3474-21,
August 5, 2015](https://csa-iot.org/wp-content/uploads/2019/12/docs-05-3474-21-0csg-zigbee-specification.pdf)
for the endpoint field and cluster lists in section 2.3.2.5 (Table 2.39),
Simple_Desc_rsp in section 2.4.4.2.5 (Table 2.96) and Active_EP_rsp in
section 2.4.4.2.6 (Table 2.97). The [Z-Stack 3.2.0 release notes](https://software-dl.ti.com/simplelink/esd/simplelink_cc26x2_sdk/2.30.00.34/exports/docs/zstack/release_notes_zigbee_3_2_0.html)
identify R21 for this SDK. SWRA198 revision 1.14 sections 3.12.2.5 and
3.12.2.6 govern the serial callback layouts. The host retains the MT device
version octet. This profile makes no claim about a particular radio,
application version assignment, full Zigbee support or certification.

The initial software query profile supplies IEEE identity, node, active endpoint
and simple descriptor requests and typed responses. Immediate SRSP admission
and later ZDO status remain distinct. The finite IEEE and node layouts are
owned by WZG1-04; successful decoding alone does not establish route custody,
cryptographic identity or Thing admission.

The owner-backed interview first matches the expected raw IEEE and candidate
route, then obtains node, active endpoint and simple descriptors. Descriptor
responses must match both source and address of interest; successful simple
descriptors also match the requested endpoint. The advertised list is bounded
by `max_endpoints` (default 16, maximum 77), including duplicates. Its original
order and duplicates remain evidence. Excess count ends the interview as
partial with `:overload` before any filtering or simple descriptor query.
For a successful in-budget list the owner records each applicable issue
once, in this order.

1. `:invalid_endpoint` for 0 or 255, outside the application range.
2. `:unsupported_endpoint` for 241 through 254. Section 2.3.2.5.1 restricts
   these endpoints to approved uses, including Green Power on 242. The
   ordinary profile neither queries them nor infers such approval.
3. `:endpoint_order` for a decrease anywhere in the advertised list,
   following the ordering rule in section 2.4.4.2.6.1.

Each issue makes the result partial and prevents route adoption. The owner
queries each distinct endpoint from 1 through 240 once in first-seen order.
Adjacent equal values alone do not fail inspection. Descriptor failures and
unknown clusters and profiles are preserved. No step retries automatically.

Basic reads apply only to profile `0x0104` endpoints with Basic input cluster
`0x0000`. The consumer selects from ZCLVersion, ManufacturerName,
ModelIdentifier and ClusterRevision; all four are selected by default.
Matching requires the route, remote/local endpoints, cluster, client-facing
direction, global Read Attributes Response, absent manufacturer extension and
the allocated ZCL sequence. APS confirmation is a separate required observation.
Record errors, duplicate IDs, missing/extra IDs, wrong types, nulls and invalid
or oversized strings remain partial evidence. Duplicate, unrelated, malformed
and unsolicited indications stay in the ordinary bounded event queue with
its existing drop counter. The NCP security flag is retained at its original
trust level. A complete inspection does not perform consumer profile admission.

After consumer review, `Wotex.Zigbee.Routes.adopt/4` admits a complete matching
interview into a finite raw-IEEE ledger. Manufacturer/model strings never key
the ledger. A newer owner observation moves the same identity to its new
route; an older result cannot restore the prior route. Different identities
claiming one route remain conflicted, even if one claim cannot fit in the
table. Retain the returned conflict table before further traffic. Removing a
claim does not grant authority to the remaining conflicted claim.

Validate all claims before resolving a source or dispatching a request.
A copied table with a current entry from another epoch or multiple claims
on one route without every claim marked conflicted returns `:invalid_value`.
A valid quarantined table still reports `:route_conflict` for that route.
Within an epoch, a higher sequence may break a tie in observation time,
but an earlier observation still returns `:stale_observation` and leaves the
table unchanged.

The consumer supplies monotonic time and a lifetime from the identity
observation, at most 24 hours. Adopting an old result does not refresh that
observation. `Routes.resolve/3` fences source resolution by epoch, expiry,
observation time and owner sequence while preserving the exact original
Event. `Wotex.Zigbee.send_routed_data/4` checks the current supplied ledger at
the receiver and limits the command deadline to custody expiry. A replacement
owner requires explicit rebind and a fresh complete interview. Retained
records, host ordering and IEEE matches do not authenticate a peer, establish
radio replay protection or turn custody expiry into an offline declaration.

## Explicit binding

`Wotex.Zigbee.Binding` represents one explicit Bind or Unbind for a source
IEEE, current unicast route, source endpoint and cluster. Select a qualified
IEEE/endpoint target or group target explicitly. Construction is inert;
inspection, writes, reporting configuration, Check-in and cadence observation
do not create a binding. Consumer authorization, destination qualification and
battery policy precede `Wotex.Zigbee.change_binding/4`.

The finite TI command profile and exact fixed-width SDK layout are owned by
WZG1-04 and recorded in
[`zdo-binding-mt-r1.14.json`](../../../../packages/wotex-zigbee/test/support/profiles/zdo-binding-mt-r1.14.json).
The serial receiver checks current unconflicted, unexpired source custody and
uses one absolute deadline and caller monitor through NCP admission and peer
status. Replies can arrive in either order. NCP rejection remains unconfirmed
even after an early successful callback. With NCP status zero and a matched
callback before expiry, retain `peer_reported_success` or `peer_reported_failure`
from the raw peer status; do not infer a successful binding from admission alone.

Retained request fields are caller context because the callback echoes only
source/status. It supplies no security flag or independent transaction byte.
Per-epoch route/operation retirement is finite and prevents reuse, including
after unsolicited observations; it does not establish radio replay protection.
Unrelated, duplicate and malformed indications stay in the bounded queue.
An admitted workflow ending without both observations retains an unconfirmed
result and bounded issue. There is no automatic retry or reporting change.
Peer status proves no current complete binding table, later report delivery,
wakefulness, battery suitability or physical effect. Qualified targets and
physical sleepy-device evidence remain required.

## ZCL

**WZG2-04.** Preserve attribute IDs, types, manufacturer code, direction, transaction sequence, status and the exact distinction among value, null, unsupported and malformed. Bound collection lengths and nesting. Support only explicitly catalogued cluster operations. Manufacturer-specific attributes remain opaque unless a consumer adapter supplies semantics. No generic automatic TD generation from a cluster name.

The selected Basic client read profile is pinned to
[ZCL document 07-5123 revision 8, December 2019](https://csa-iot.org/wp-content/uploads/2022/01/07-5123-08-Zigbee-Cluster-Library-1.pdf),
sections 2.4, 2.5.1–2, 2.6.2 and 3.2. Its reviewed source digest, attribute IDs,
types and string limits are recorded in
[`zcl-basic-r8.json`](../../../../packages/wotex-zigbee/test/support/profiles/zcl-basic-r8.json).
This is a finite Read Attributes profile. It does not implement all Basic
attributes/commands or establish complete ZCL, Zigbee or cluster conformance.

The finite global codec admits Boolean, short octet and character
strings, and the following little-endian scalar types. Read responses,
reports, writes and reporting configuration use the same widths.

| Type IDs | Value | Reporting | Non-value |
| --- | --- | --- | --- |
| `0x18`–`0x1F` | Unsigned bitmap, 1–8 octets | Discrete | None. Preserve every bit pattern. |
| `0x20`–`0x27` | Unsigned integer, 1–8 octets | Analog | All bits set |
| `0x28`–`0x2F` | Signed integer, 1–8 octets | Analog | High bit only |
| `0x30`–`0x31` | Enumeration code, 1–2 octets | Discrete | All bits set |

Use exact integers even above 53 bits. Reject overflow, implicit type
conversion, numeric change thresholds on discrete records and any
attempt to encode `:null` for a bitmap. Require a threshold of the
declared width on a configured analog sender. Preserve vendor codes
without assigning a name, unit, occupancy state or physical meaning.
The selected cluster definition and policy belong to the consumer.

Type IDs, widths, non-values and endpoint vectors are pinned in
[`zcl-global-r8.json`](../../../../packages/wotex-zigbee/test/support/profiles/zcl-global-r8.json),
from revision 8 sections 2.6.2.1–2, 2.6.2.5–9 and 2.6.2.13–14.
Standard non-values decode as `:null`, retaining the original bytes in `raw`:
Boolean `0xFF`, all-one unsigned integers and enums, the high-bit-only signed values and
short-string length `0xFF`. Other boolean values outside zero/one are malformed.
Failed read status, a successful null, an empty string and an unsupported type
remain distinct. Short strings retain encoded bytes; character interpretation
belongs to the selected descriptor/profile. Basic inspection applies its own
UTF-8 and 32-byte string limits.

Some attribute definitions admit the full numeric range rather than use the
type's non-value. `ZCL.decode_attributes/3` takes an explicit list of at most
32 distinct integer attribute IDs for that adopted policy. Refuse this
option for bitmaps and enums. For those IDs the
otherwise reserved encoding retains its integer value. No cluster or
manufacturer label infers this choice. Selection for a successful nonnumeric
record is refused. Truncated known values fail rather than become null.
An unsupported type has no admitted width: retain the whole remaining payload
as that record's opaque `raw` tail and infer no later record boundaries.

Read/write responses, default responses, unsolicited reports and command outcomes retain source and trust. Configure reporting/binding only under an explicit consumer request, with record-by-record success/failure. Retries are profile-sensitive; a failed write must not be silently repeated as a different command.

`Wotex.Zigbee.ZCL.Value` encodes the same finite value subset. Standard
non-values require explicit `:null`; the otherwise reserved integer requires
numeric `full_range: true`. Full-range policy excludes null and applies only
when the adopted attribute definition permits it. Values outside their width
are refused without wrapping or coercion. Short strings admit at most 64
encoded bytes; boolean input is `true`, `false` or `:null`.

`Wotex.Zigbee.ZCL.Configuration` builds inert ordinary Write Attributes,
Configure Reporting and Read Reporting Configuration requests, pinned to
revision 8 sections 2.5.3, 2.5.5, 2.5.7–10 and 2.5.12. The reviewed source
digest, command IDs, limits and response vectors are recorded in
[`zcl-configuration-r8.json`](../../../../packages/wotex-zigbee/test/support/profiles/zcl-configuration-r8.json).
Every request retains its command, byte sequence, header direction,
optional uint16 manufacturer code, canonical records and exact payload.
Admit 1–32 distinct records and at most 128 bytes including the complete
header. Refuse unknown fields, unsupported write types, malformed values,
duplicate keys and frame overflow. Do not chunk, dispatch, retry or select
undivided/no-response writes implicitly.

Write records contain `id`, `type`, `value` and optional numeric `full_range`
policy. Reporting records use a separate `report_direction`: `:send` (wire
zero) identifies reports sent by the addressed cluster; `:receive` (wire one)
identifies reports it expects. This is independent of the ZCL header
direction. Configure-send records contain type and uint16 minimum/maximum
seconds, with integer change only for admitted analog types. Discrete types
omit change. Configure-receive records contain only ID, direction and uint16
timeout seconds. Configure/read keys are `{report_direction, id}`; writes
key by ID.

Minimum zero imposes no lower reporting interval. A nonzero maximum must be
at least the minimum. Maximum `0xFFFF` disables reports. Minimum `0xFFFF`
with maximum zero requests the cluster defaults. Both special modes require
analog change zero on transmission. Other maximum-zero configurations retain
change-based reporting without periodic reporting. Signed changes retain
their bytes; revision 8 specifies that the receiver ignores their sign.
Receive timeout zero disables that reporting timeout. Binding destinations,
cluster-specific limits, authorization and power policy remain explicit
consumer responsibilities.

Response decoding preserves the exact bytes, header, record order and
duplicates. Write/configure success is exactly one zero-status byte with no
record keys. Otherwise those responses contain only failure records. A read
configuration response retains each key, status and send/receive fields;
failures omit configuration. Unconfigured analog change retains standard
null and raw bytes. Unknown types retain the whole remaining configuration
tail, after checking the fixed interval fields exist; no later record
boundaries are inferred. Malformed or oversized frames and reserved record
directions fail. Observed interval values are evidence, not an approved
configuration to retransmit.

`Configuration.observe/5` requires a complete valid request and AF context
with identical payload, current route custody and matching AF source,
remote/local endpoints and cluster. The ZCL response must match command,
sequence, manufacturer code and inverse header direction. Retain the exact
original Event, its security disposition, raw response and caller correlation.
Return outcomes in original request order. Aggregate success establishes
peer-reported success for those records. A failure-only response implies
success for omitted keys only when all response keys are expected and
distinct. Duplicate/unexpected failures leave omissions unconfirmed. Missing
read records, duplicate records and unsupported configurations remain
unconfirmed. Default Responses retain command status and leave every record
unconfirmed, including status zero. No response failure triggers a retry.

This pure matching API does not establish that the request was dispatched.
The consumer owns the finite operation deadline, fresh AF transaction/ZCL
sequence context and actual send, NCP admission and APS observations. Reused
context can match an old response. A matching record is no proof of radio
replay protection, authentication, consumer authorization or physical effect.
The profile supplies no binding, joining or autonomous transaction lifecycle.

## Sleepy endpoints and freshness

**WZG2-05.** Model expected reporting/check-in behavior and bound queued downlinks. No fixed short inactivity timeout for every end device. A quiet battery device is not immediately offline; freshness and reachability are separate. Reporting interval changes have power implications and require qualified consumer policy. Do not poll to make a dashboard appear live.

`Wotex.Zigbee.Freshness` supplies an inert, consumer-owned cadence table for
one owner epoch. Explicitly arm a `Freshness.Policy.report/1` or `checkin/1`
expectation for each selected stream. Select raw IEEE identity, remote/local
AF endpoints and, for reports, cluster, attribute ID, finite type, direction
and optional manufacturer code. Numeric full-range interpretation remains an
explicit adopted policy. Type, interpretation and cadence changes replace the
same selector, reset current observations and retain the preceding receipt
with its original policy. No device label or configuration response infers
an expectation, authorization or manufacturer semantics.

Periodic expectations admit 1 ms through 365 days, plus explicit grace from
zero through 365 days. Reports also admit `:on_change`; either stream admits
`:disabled`. Nonperiodic modes require zero grace and have no deadline, while
still preserving matching observations. These are bounded consumer host
expectations, not a promise that the device supports a corresponding wire
configuration. The first deadline starts at arming; subsequent deadlines use
the eligible owner's observation time, never delayed consumption time.
Snapshots distinguish `:awaiting`, `:within_window` and `:late`; the exact
deadline is late. Each stream keeps its own interval. A late window declares
no offline state or lack of reachability.

`Freshness.observe/4` requires current route custody and owner epoch, strictly
increasing owner sequence and nondecreasing owner observation time. Decode an
actual Report Attributes or finite Poll Control Check-in before matching a
policy. Check source endpoints, cluster, header context and attribute ID;
read responses, Default Responses and client commands do not satisfy these
streams. Matching observations predating arming remain unmatched. Preserve
the unchanged Event, its security disposition, raw records and decoded message.
Values and explicit nulls renew packet cadence; null remains unavailable
attribute data. Duplicate IDs, wrong types and unsupported records stay visible
without renewing the window. An opaque tail prevents proving uniqueness even
for a known preceding record; never infer later attribute boundaries.

The table admits 1–1,024 streams (default 128) and retains only the latest
matching receipt, latest eligible receipt and one previous receipt per stream.
Overflow refuses a new selector without dropping an existing stream. Revalidate
complete policies, Events, decoded receipts and time/sequence relationships
after copying. Supply monotonic milliseconds to every operation and retain
every returned table, including snapshots that advance the time watermark.
Clock rewind and deadline overflow fail. `forget/3` returns removed evidence;
`rebind/3` invalidates current observations, rearms retained policies and
requires fresh route custody for the new owner. No operation reads a clock,
sends, polls, responds, retries, changes intervals or selects a downlink.
Host ordering, copied context and immutable older tables establish no radio
replay protection, authentication or physical Property truth. Consumer policy
also retains evidence of dropped Events and qualifies bindings and battery
impact. Cadence remains separate from a Check-in response window and from
any authorized delivery decision.

`Wotex.Zigbee.ZCL.PollControl` pins the finite cluster `0x0020` profile to
revision 8 section 3.16. Source digest, ranges and literal byte vectors are
recorded in
[`zcl-poll-control-r8.json`](../../../../packages/wotex-zigbee/test/support/profiles/zcl-poll-control-r8.json).
Decode Check-in, Check-in Response, Fast Poll Stop, Set Long Poll Interval,
Set Short Poll Interval and Default Responses to those client commands.
Preserve direction, sequence, default-response flag, parameters and original
bytes. Manufacturer extensions, reserved fields, other commands and malformed
or trailing bytes are refused. This is no complete cluster conformance claim.

Client constructors return inert bytes and permit Default Responses. Check-in
Response accepts a boolean and uint16 quartersecond timeout. Zero selects the
server's FastPollTimeout attribute; it is no infinite host deadline. A false
start preserves the timeout even though the server may ignore it. Long poll
intervals admit 4–`0x6E0000` quarterseconds, short intervals 1–65,535. Conversion
to milliseconds is exact multiplication by 250 without inferring zero's
operation-specific meaning. Optional server limits, relationships among
intervals, binding, authorization and battery qualification remain consumer
responsibilities. No construction or decoding sends or modifies a device.

`PollControl.observe_checkin/3` checks current custody, AF source metadata,
endpoints, cluster and the complete Check-in frame, retaining the unchanged
Event and security disposition. Its response deadline is the earlier of
7,680 ms from the owner observation and custody expiry. Delayed observations
remain visible with an elapsed response window. An open host window is no
proof of wakefulness: the server may return to its long interval after 7.68 s
without a response. A successful Default Response establishes no fast polling
or delivery. Inspection sends no automatic response and changes no queue or
freshness policy.

`Wotex.Zigbee.Downlinks` supplies an inert queue for one owner epoch.
The consumer explicitly admits each AF request and supplies monotonic
milliseconds and a lifetime from 1 ms to 24 hours. Host limits are 1,024
entries globally, 128 per raw IEEE peer and 131,072 payload bytes; defaults
are 128, 8 and 16,384 respectively. These limits are independent. Revalidate
complete nested requests, timestamps, FIFO tickets, pending peer/correlation
identity and all budgets after copying. Tickets never wrap. A refused
admission leaves existing entries unchanged. Expired entries occupy capacity
until explicit expiry or selection; overflow never drops an older command.

`expire/2` returns removed entries in original order at their exact deadline.
`take/5` expires entries across all peers, then removes a bounded FIFO
selection for an explicitly chosen peer. Each selected request checks current
route custody. Ready receipts retain the original request, owner epoch and
the earlier queue/custody deadline. Refused entries retain their request and
bounded reason, including route rejoin, conflict or custody expiry. Other
peers and unselected entries retain their order. Clock rewind fails; no queue
operation obtains ambient time or sends.

Retain the returned queue before attempting ready receipts through
`Wotex.Zigbee.send_queued_data/4`; WZG1-04 owns receiver deadline enforcement.
Selection grants no authorization or wakefulness and allocates no fresh
AF/ZCL tokens. Cancellation returns the removed entry. Owner rebind
invalidates every queued request and retains ticket history. Neither removal
nor expiry declares a peer offline. No automatic retry, polling, retargeting
or reporting interval change occurs. The consumer owns serialization and
qualified battery policy. The cadence table supplies expected observation
windows; a queue selection remains a separate authorized delivery decision.

## Scope exclusions

Automatic OTA, Green Power proxy/sink behavior, arbitrary manufacturer codecs and concurrent multi-protocol radio scheduling are not implied. Each needs a separate explicit profile and evidence before it can be advertised. A Zigbee stack on the NCP does not turn every command into a supported public package operation.

## Acceptance

WZG2-T10 exercises every width in both directions. Use independent
minimum, maximum and non-value vectors. Test one-byte truncation at
every boundary, both overflow directions, explicit integer full range,
the all-ones bitmap, mixed records and the unknown tail. Include
synthetic occupancy and 48-bit meter reports. Compare the exact bytes
of a mixed discrete and analog Configure Reporting payload with an
independent vector. Check matching and wrong-type freshness policies.
These cases run without a radio or package-load behavior.

WZG2-T1: bounded join/interview and repeated joins preserve identity. WZG2-T2: same IEEE/new short address versus different IEEE/same label. WZG2-T3: forged/replayed reports preserve the stack's security disposition. WZG2-T4: stale backup, cloned coordinator and unsupported cross-chip restore fail safely. WZG2-T5: sleepy reporting and exhausted downlink queues. WZG2-T6: ZCL typed-value, manufacturer-extension, malformed frame and per-record error vectors. WZG2-T7: partial migration/key rotation and explicit recovery without false global success. WZG2-T8: explicit source-guarded Bind/Unbind with qualified targets, separate NCP/peer outcomes, finite correlation and cleanup.

WZG2-T9: explicit finite local joining/closing under fresh expected-network
metadata and qualified consumer credential custody; distinguish admission,
uncorrelated responses, local changes and physical enrollment/closure evidence.

`interview_owner_test.exs` checks all 256 endpoint bytes in bounded lists,
descending and duplicate claims, route refusal and literal callback payloads
from `test/support/profiles/zdo-interview-r21.json`. The selection distinguishes
a Basic server from a Basic output cluster or a different profile.

`serial_pty_test.exs` runs the software interview through the real UART
driver and an independent Python peer. For WZG2-T1, WZG2-T3 and WZG2-T6,
check literal descriptor requests, selection of two Basic servers, default
and selected attribute order, distinct admission and confirmation, an old
sequence, a report and a per-record failure. An identity mismatch or an
active list containing only 242 must leave no further request. Adopt only
the complete result. Resolve the report without changing its security
flag. Require slave release without extra writes in all four cases. This
covers host behavior without exercising radio delivery or enrollment.

`interview_owner_test.exs` executes the software inspection subset of WZG2-T1
and selected Basic record negatives of WZG2-T6. `routes_test.exs` and
`routes_owner_test.exs` execute raw-identity/rejoin/conflict custody in WZG2-T2
and host epoch/time/sequence fencing with unchanged security disposition in
WZG2-T3. The scripted peer exercises interview adoption, source resolution and
guarded AF sends. `zcl_test.exs` executes the pinned non-value/endpoint vectors
for read responses and reports, explicit full-range policy, malformed policy,
forbidden booleans, truncation, string bounds and opaque tails in WZG2-T6.
`interview_owner_test.exs` retains numeric Basic nulls as partial evidence.
`zcl_value_test.exs` executes pinned scalar endpoints/non-values for encoding,
explicit full-range policy and refusal of overflow/coercion.
`zcl_configuration_test.exs` executes write/configure/read wire vectors,
complete-frame budgets, reporting modes, fixed-field truncation, record
ambiguity, Default Responses and source/header/request mismatch negatives.
`zcl_configuration_owner_test.exs` independently frames all three requests
and responses through the serial owner after interview and route adoption;
NCP admission, APS confirmation and unchanged-source ZCL observations remain
separate. These tests cover the finite write/reporting subset of WZG2-T6.
`downlinks_test.exs` executes the software queue subset of WZG2-T5: constructor
purity, all three budgets, correlation/ticket exhaustion, FIFO selection,
expiry, cancellation, rebind, clock rewind and custody refusal.
`zcl_configuration_owner_test.exs` executes queued write/reporting dispatch
and absolute expiry before and after I/O. This supplies no physical sleepy,
check-in, wakefulness or battery evidence.
`poll_control_test.exs` executes pinned command/interval vectors, exact units,
malformed layouts, source/custody refusal and bounded response-window
observations. `poll_control_owner_test.exs` independently frames a Check-in
and all four explicit client commands through the serial owner, preserving
separate NCP admission, negative Default Responses and unchanged security.
`freshness_test.exs` executes per-stream periodic/grace boundaries, long,
on-change and disabled expectations, delayed consumption, null/full-range
interpretation, record ambiguity and opaque tails. It also executes capacity,
explicit replacement/forgetting, copied-value refusal, clock/sequence fences,
rejoin, conflict, expiry and owner rebind. Its public example runs as a doctest.
`freshness_owner_test.exs` independently frames reports and Check-in through
the serial owner after interview and custody adoption, retaining unchanged
security, partial evidence and prior-epoch history without sending or polling.
`binding_test.exs` executes pinned MT request/callback vectors, address modes,
constructor purity, bounds and malformed/copied inputs. `binding_owner_test.exs`
independently frames explicit Bind/Unbind after interview/adoption and exercises
both reply orders, NCP rejection, peer failure, unrelated/duplicate callbacks,
absolute deadlines, caller/serial loss, redacted write faults and finite pair
retirement. These execute the software subset of WZG2-T8, separate from
physical destinations, binding-table truth and qualified power policy.
`network_test.exs` and `network_owner_test.exs` execute finite raw metadata
inspection and partial/changed observations under WZG2-01. They do not qualify
the key/counter continuity or restore requirements of WZG2-02/WZG2-T4.
`continuity_test.exs` and `continuity_ledger_test.exs` exercise the offline
port against a simulated store, including competing reservations, old,
changed and consumed locators, post-snapshot use, key and counter changes,
overflow, caller death, forced readback disagreement and explicit recovery.
The simulated store supplies no physical isolation, sealed storage, power-loss
durability or installed procedure evidence.
`permit_join_test.exs` and `permit_join_owner_test.exs` execute the software
subset of WZG2-T9: exact local request/indication fields, fresh expected-network
checks, consumer custody authorization and refusal, finite horizons, distinct
admission and queued indications, redacted faults and lifetime cleanup. They
do not qualify resident keys/counters, insecure fallback, actual enrollment
or closing on a physical NCP. Qualified joining, battery policy, physical
rejoin/source security, network continuity and other administration remain
outstanding.

`channel_migration_test.exs` and `channel_migration_owner_test.exs` execute the
finite channel-change software subset of WZG2-T7: exact SDK bytes, before/after
network checks, consumer custody authorization, current peer routes, distinct
NCP/APS/ZCL observations and per-peer partial results. They exercise missing
peers without global success, record/source/header negatives, bounded tokens,
authorization/settling budgets, queued expiry, caller loss, close/serial loss
and redacted callback faults. Exact firmware, current update-ID/pacing and
resident security qualification, real router/sleepy migration, physical key rotation
and physical continuity recovery remain required.

`key_rotation_test.exs` and `key_rotation_owner_test.exs` execute the finite
key-update/switch software subset of WZG2-T7: exact SDK layouts, private key
custody, two authorization phases, three fresh metadata snapshots and per-peer
partial results under one deadline. They exercise private callback misuse and
redaction, absent adapters, delay reservation, late dispatch, caller loss,
write faults, malformed metadata, source/header/record negatives and serial
loss without implying activation. Installed key/counter behavior, distribution,
physical per-device activation and qualified continuity recovery remain open.
