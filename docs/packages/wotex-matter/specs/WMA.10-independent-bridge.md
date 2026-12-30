# WMA.10 — Independent controllers on two bridge fabrics

Version: 0.4.0. Updated: 2026-12-30. Status: partial.
The [controller harness](https://github.com/wotex-project/wotex/blob/main/packages/wotex-matter/bin/installed/independent/independent-controller.md)
includes the five selectable cases. Installed verification remains outstanding.
The [installed results](../provenance/authenticated-bridge-2026-12.md)
cover one Matter.js principal. The two-fabric and conflict results use
the shared SDK. No independent result is claimed for the cases below.

## Scope and ownership

Exercise the installed [WMA.09 server](WMA.09-exposed-bridge-server.md)
with two independent instances of the Matter.js controller. Keep the
[existing controller check](../plans/exposed-bridge-profile.md#independent-software-controller)
and all shared-SDK checks. Use Matter.js for every controller operation
in this suite, including commissioning and group provisioning. Elixir
owns orchestration, consumer decisions, independent assertions and cleanup.
The bridge retains endpoint, ACL, fabric and store ownership. There is no
new public API, shipped controller or default build step.

## Inputs, observations and limits

**WMA10-01.** Extend the isolated harness under `bin/installed/independent/`.
Accept only the existing `normal` or `sanitized` mode, the independently
retained consumer and peer pins and an explicit case id from the table
below. Keep the original invocation intact. Verify the archived installation,
executable, lock, controller script and immutable dependencies before and
after each run. Refuse mismatches before commissioning. Use two private
controller stores, different roots, two distinct principals and one bridge
store. Generate fresh test credentials outside the package. Disable external
discovery and remote trust lookups. Keep the selected development trust
exceptions local to this fixture.

Each case starts with clean stores except for explicit reopen steps.
Use the profile's light at endpoint 3 and sensor at 4. Bound the harness
to two controller processes, one bridge, one outstanding operation per
controller and one subscription per controller. Allow 180 seconds per
case, 30 seconds per exchange within that deadline and 10 seconds for
joined cleanup. Never extend the deadline on progress. Cap a controller
line at 4,096 bytes and a case at 256 records. Reject missing, duplicate,
oversize, reordered or unexpected control records.

Use closed records containing case, controller (`a` or `b`), generation
and ordinal (positive uint32), step, outcome and the step-specific public
observation. Freeze exact keys and typed expected statuses per step before
implementation. Correlate with the bridge's policy, handler and observation
trace by principal, fabric, request and path. Compare numeric status, data
version and value independently. Never accept log text, elapsed silence
alone or a shared-SDK fallback as a successful response.

## Requirements and transitions

**WMA10-02.** Commission A, open a finite window, then commission B.
Read the same endpoint through both CASE sessions. Verify different
authorized fabric scopes and two distinct principals. Deny B by ACL and
then by consumer policy in separate trials. The former must stop before
policy, the latter before handler entry. Neither changes the value or
cluster version. Verify A still works.

**WMA10-03.** Both clients read the On/Off cluster data version V.
Commit A's approved change and verify a new version by reading it back.
B submits StartUpOnOff (attribute `0x4003`) with V. Require
`DataVersionMismatch` and no write handler. Read again before an explicitly
new authorized write with the current version and enum value 2. Require
one handler call and matching readback. Repeat with roles reversed.
The second fresh write of the same enum value must preserve the data
version. Check that this no-op reached its handler once. Request a
minimum reporting interval of zero on both subscriptions.
Correlate subscription reports to an approved On/Off change. A heartbeat
cannot count as a change. Cancel one subscription and prove the other
still receives a later change.

Subscription reporting can issue additional reads through the consumer
before the invoking client sees its reply. Account for these separately
from the one requested operation. Admit only reads for the watched light
on a commissioned fabric with an established subscription in this bridge
generation. Check each policy request, handler and approved observation
by identity. Bound the total trace. Reject unrelated paths, extra commands,
unknown principals, stale generations and duplicate deliveries. Local
cancellation must end delivery even while the server is retiring the
subscription. Keep the two controllers' report queues separate.

**WMA10-04.** Verify refusal before installing a group key mapping.
Provision each fabric separately. Create group 7 and scene 1 with different
On/Off values on A and B. Use membership, view, store, recall and remove
commands through each controller. Check scene contents and the subsequent
light reading after each recall. Remove A's scene and group. B's membership
and saved contents must survive. Fabric isolation applies to group and
scene records. The light itself is shared.

Apply the [approved state rule](WMA.09-exposed-bridge-server.md) to
each recall. Before giving the fixture a new sample, read the shared
light and require its previous approved value and data version. A
successful protocol Action alone cannot change it. Then supply a fresh
observation from the simulated light, separate from the protocol reply.
Use the reviewed fixture sequence of off, on, off. Require independent
scene views to agree with the sequence, the consumer to accept each
sample and both controllers to read the new value and version. Exercise
the case without new feedback as well. Never manufacture an observation
inside a protocol handler.

**WMA10-05.** Restart the bridge using the same store. Restore the
controllers from their own stores and establish fresh sessions and
subscriptions. Check endpoint stability, remaining group and scene state
and a fresh sensor baseline. Remove B, prove its old session and retained
consumer decision unusable and commission a replacement with reused
numeric ids and fresh identity. Require new authorization and empty
membership. Recreate the group and verify the old scene is absent.

Start the local controller network before a restored peer's first
operation. Do not commission to repair a failed reopen. Check both
fabric identities against the original stores and retire their old
subscriptions. A replacement must have a different root and operational
certificate even when its numeric identifiers match. Test denial before
granting it a new consumer decision.

Check the authenticated commissioned-fabric count through A before
removal, after removal and after replacement (2, 1, 2). Before removal
require a successful exchange on B's current session. After the removal
receipt require a negative bounded probe on that same session, no B
policy or handler activity and a working A. Never let a probe reconnect
or commission. A timeout alone supplies no evidence of removal.
Only after the negative probe, disable the retired peer and retire its
local session with the controller's peer-loss API. Check that the peer
has no live session. Join its controller without creating another
interaction before reusing its local port. Local shutdown supplies no
evidence of removal.

## Failure and continuation

**WMA10-06.** Kill the bridge after observing mutation handler entry and
before the reply. The harness must report unknown effect and no replay.
A separately authorized read after reopen cannot settle that operation.
Refuse old approvals and late reports across generations. On controller
exit, timeout, malformed output or assertion failure, stop both controllers,
the bridge and their owned workers. Check the process and network census
and release the private stores. Fail on any unconfirmed cleanup. Keep raw
traces private. Export only case, mode, digests, counts, elapsed time,
redacted outcomes and cleanup status.

## Entry and acceptance

Freeze the step schema, expected command bytes or decoded values, policy
counters and response fixtures in `bin/installed/independent/`. Check the
existing locked Matter.js API for conditional writes, secure multi-admin,
group keys and scenes before extending it. If an operation is unavailable,
keep its case open until a separately reviewed controller pin supports it.
Run each case against both installed builds on an isolated software network.

| Case | Requirements | Independent pass condition and falsifier | Evidence |
| --- | --- | --- | --- |
| WMA10-T1 | 01–02 | Alter one pin and observe no start. With valid pins require distinct principals, both denial paths and a working A. | Installed |
| WMA10-T2 | 02–03 | Force stale then fresh writes in both directions. Count handler entries and compare actual values, versions and report recipients. | Installed |
| WMA10-T3 | 04 | Use colliding group and scene ids. Compare both independent scene views, the read before new feedback and both reads after each separate sample. Fail on a missing-key success or cross-fabric lookup, recall or removal. | Installed |
| WMA10-T4 | 04–05 | Reopen both stores, remove B and reuse ids. Reject inherited membership, approvals, subscriptions or missing endpoint identity. | Installed |
| WMA10-T5 | 01, 05–06 | Interrupt an active mutation, then separately interrupt an idle peer. Only the former has an uncertain mutation. Verify teardown after a malformed record too. | Fault injection |

## Sources and decisions

Start from [the pinned software profile](../plans/exposed-bridge-profile.md),
connectedhomeip v1.6.0.0, Matter.js 0.18.2 and Node.js 26.15.1.
Record package path, commit, image, mode, locks, controller identities by
digest and each run result. Keep household controllers and real device
claims for final qualification.
