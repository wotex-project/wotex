# WTH.08 — Joiner commissioning and recovery on simulated radios

Version: 0.2.1. Updated: 2026-12-30. Status: implemented.
The [existing Joiner](WTH.03-implemented-profile.md#explicit-native-sdk-implementation)
and two-node commissioning test remain available. Eight additional cases
use a separate observer build in each software lane. Qualification applies
only to a recorded platform and run.

## Scope and ownership

Exercise `Wotex.Thread.joiner_start/3` and `joiner_stop/2` against the
pinned OpenThread SDK with simulated RCPs in the existing Linux software
environment. Reuse [WTH.04](WTH.04-software-contract.md)
and [WTH.07](WTH.07-native-backend.md). This adds no second Joiner API,
daemon mutation, Runtime Action, hardware prerequisite or automatic
network creation. The test owns its leader, commissioner, joiner, network,
settings, interface and cleanup. The native host owns callbacks and
cancellation. Only the leader fixture may form a network.

## Inputs and bounds

**WTH08-01.** Add named ExUnit cases to the software inventory for both
ordinary and sanitized builds. Start one leader and one joiner in separate
SDK instances, with distinct node ids, interfaces and private settings
directories in the disposable workspace. Reject a real radio path, shared
store, missing simulator pin or reused node id before startup. Use a new
network and stores per case except the explicit commissioned-store check.

Use only `JoinerIdentity`, `JoinerAdmission` and `JoinerConfig` validated
under WTH.04. Cover both an exact factory EUI-64 and an exact 12-bit
discerner. Never use wildcard admission. Use synthetic PSKds only, with
60-second admissions for ordinary cases and one second for expiry.
Keep PSKds and Dataset contents out of traces, diagnostics and reports.
Limit each new case to 240 seconds monotonic, including setup and assertions.
Set the outer test timeout above this limit plus teardown. Keep the
existing commissioning test's shorter limit.
Cap formation at 30 seconds, commissioner startup at 10 seconds, each
Joiner attempt at 60 seconds, attachment at 30 seconds and ordinary
inspection or stop at 2 seconds, each within the remaining budget.
Allow 10 seconds separately for teardown. No timeout restarts an attempt.

## Requirements and transitions

**WTH08-02.** Retain the successful exchange in
`test/interop/openthread_test.exs`. Require a leader and active commissioner.
On the joiner enable IPv6 only, inspect disabled Thread and subscribe to
State with 64 queued reports. Add one exact admission. An invalid PSKd
shape fails locally. A valid but wrong secret must fail at the peer and
leave no active Dataset on this fresh joiner. Start a separately authorized
correct attempt. Only the final matched `%{joined: true}` qualifies as
commissioning. Check that Thread remains disabled. Enable it explicitly.
Require a child or router role, a matching peer entry on the leader and
matching active Dataset fields after attachment. Keep the three milestones
of admission, commissioning and attachment separately observable.

**WTH08-03.** For expiry, wait for the fixture to observe the commissioner
record disappear under a bounded clock. For removal, confirm successful
removal first. Try the old identity and secret on a fresh joiner. Require
no successful callback, new Dataset, attachment or implicit re-admission.
A harness timeout alone cannot prove rejection. Verify a newly authorized
admission can complete on the same simulated network.

**WTH08-04.** Use a controlled simulation barrier after attempt entry
and before final response. Check that a second start cannot reach the SDK.
Submit stop on the existing control path. Require cancellation of that
attempt, no enabling and no silent retry. Exercise deadline expiry and
owner loss independently. Observe the actual host, callback and RCP
lifetimes. Release a delayed response after retirement and distinguish it
from the next attempt by generation. Use the existing native callback
fixture to force precise late-callback ordering separately from radio tests.

**WTH08-05.** Reopen a successfully commissioned store only after confirmed
release. A new Joiner operation must refuse to overwrite that state. Compare
the original network identity privately and check that no reset was sent.
For recovery from an uncertain operation inspect state first. Start fresh
only with new permission and a verified uncommissioned store. Never erase
a Dataset to make a test pass.

## Failure and continuation

Preserve WTH.04 structured errors, including the distinction between local
refusal and unknown effect after submission. A stop acknowledgement
cannot prove that no state was stored. On every exit cancel the owned
attempt if still active, release subscriptions, remove live admissions,
stop the commissioner, disconnect surviving owners and verify release of
the exact children, interfaces and locks. Fail on missing evidence or
unconfirmed cleanup. A surviving leader must remain usable after joiner
loss. Never stop an unrelated daemon or interface.

## Entry and acceptance

Freeze additional inputs and phase expectations in `test/support/` and
case identities in `test/software/acceptance.json`. Keep the original
WTH-V08, WTH-V09 and WTH-V12 checks. Use independent leader observations
and simulated radio records alongside the public results.

The test-only host samples the SDK commissioner table and peer locators
directly. It records those observations, the number of accepted starts and
the pending flag under the private case directory. A test gate can pause SDK
processing while the control path remains live. The production executable
has neither the gate nor a side file. Validate the RCP and observer digests
before connecting. Check the observer records against
`test/support/joiner_cases.json`. The two loss cases reopen settings only
after the old processes and interface disappear. Both require a fresh grant.

| Case | Requirements | Stimulus and falsifier | Evidence |
| --- | --- | --- | --- |
| WTH08-T1 | 01–02 | Run both identities and the wrong-secret control. Fail if a start return counts as a join or if the joiner enables itself. | SDK simulation |
| WTH08-T2 | 01, 03 | Expire and remove separately, then re-admit. Compare callback, Dataset and leader membership before and after. | SDK simulation |
| WTH08-T3 | 04 | Block progress, start twice, stop once and deliver the late completion. Count one SDK attempt and zero successor completions from the old callback. | Simulation and native fixture |
| WTH08-T4 | 04–05 | Time out, lose the owner or terminate its RCP while joining. Verify no replay, a live leader, clean restart and an explicit new admission. | Fault simulation |
| WTH08-T5 | 02, 05 | Reopen a commissioned store, then attempt replacement. Compare the retained identity and reject a silent reset or leaked secret. | SDK simulation |

## Sources and decisions

Use the [OpenThread Joiner header at the selected revision](https://github.com/openthread/openthread/blob/f34c5e5476829d9205e80b37fccc2bdfe97e1dab/include/openthread/joiner.h)
and WTH.07 build pins. Record commit, package, case inventory, simulation
and build digests, host, timing, outcomes and resource counts under the
[qualification runbook](../plans/qualification.md). Real radios are
reserved for the final device milestone.
