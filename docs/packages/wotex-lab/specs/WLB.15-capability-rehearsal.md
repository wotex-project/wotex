# WLB.15: Rehearse a capability change

Specification version: 0.1.1. Updated: 2026-12-30. Status: accepted.
Implementation status: implemented. Evidence status: partial.
Adoption status: reference_available.

## Scope and ownership

A developer replays observations, a manual intervention and the outcome of
a simulated command. A second layout can split, combine or replace the
sources without changing the engine. A monitoring-only layout can omit
the command altogether.

[WLB.01](WLB.01-library-foundation.md) supplies Lab errors. The test takes
consumer-normalized samples after any protocol or profile interpretation.
The profile boundary in `docs/architecture/profile-and-stream-boundary.md`
keeps model definitions, units and calibration with their owner. A source
names a simulated stream of observations. It grants no access to a Thing.
[WLB.13](WLB.13-multi-protocol-room.md) continues to own the mixed room.
A rehearsal never invokes a Runtime operation. An integration test may
supply independently observed samples from an isolated peer.

## Input, output and bounds

**WLB15-01.** `Wotex.Lab.Rehearsal.play(plan, events)` takes two immutable
values. Accept only plain maps with the fields below, explicit atom keys,
proper lists and exact scalar types. Identifiers start with a lowercase
ASCII letter and contain only lowercase letters, digits and hyphens, at
most 32 bytes. Integers, including times, sequences and generations, have
magnitude at most 9,007,199,254,740,991. Times are nonnegative simulated
milliseconds, never a wall clock. Reject unknown or extra data. A plan
has exactly `channels` and `rule`.

* `channels` maps 1–32 different channel ids to maps with `source` (id),
  `domain` and `max_age_ms` (1–3,600,000). A domain is `:boolean` or
  `{kind, minimum, maximum, unit}`. Use `:integer` or `:counter`, inclusive
  integer bounds with minimum strictly below maximum, and a 1–24 byte
  printable ASCII unit. Counters start at or above zero. Values are
  literal. There is no conversion or inferred meaning.
* `rule: nil` selects monitoring only. Otherwise require `trigger`,
  `manual`, `guards`, `action`, `feedback`, `desired`, `hold_ms` and
  `timeout_ms`. The trigger is a boolean channel. Manual is a different
  boolean channel id or `nil`. Feedback is a third, independently
  reported, non-counter channel. The desired value must fit its domain.
  Action is a local identifier for a simulated operation.
* Guards are a list of zero to eight distinct additional channels. Each
  tuple `{id, op, literal}` compares an exact in-domain value with
  `:eq`, `:lt` or `:gt`. Booleans support only equality. All channel
  references must exist. Sources can be shared. Hold is 0–3,600,000 ms
  and timeout is 1–60,000 ms for both review and readback.

Start at time zero with empty observations, source generations of one,
zero reset counts and no review. Apply at most 128 events in order.
Return `{:ok, snapshot}` with `now_ms`, `sources`, `readings`, `hold_until`,
`pending` and `trace`. A source records `generation` and `online`.
A reading records `value`, `generation`, `sequence`, `observed_ms`,
`fresh` and `resets`. Omit missing readings. Pending is
`nil` or a map with `ticket`, `action`, `desired`, `feedback`, `stage`,
`at_ms` and `deadline_ms`. Stage is `:review`, `:accepted` or
`:unknown`. The ticket is the 1-based position of the
trigger in this replay. A ticket has meaning only within that trace.
The ordered trace records maps with `step` (1-based), `at_ms` and
`outcome` (an atom) for each accepted step. No caller-supplied continuation or callback is accepted.

## Requirements and transitions

**WLB15-02.** `{:advance, delta}` adds a positive integer to the clock.
Reserve the last 3,600,000 ms of the integer range for deadlines.
A reading is fresh through its declared maximum age. At or after its
deadline a review expires and a pending readback becomes unconfirmed.
Losing freshness of a required reading invalidates review. Time alone
cannot create a review. Overflow refuses the replay.

**WLB15-03.** `{:sample, id, generation, sequence, observed_ms, value}`
requires an online current source, positive generation and sequence,
a sample time no later than now and an in-domain value. Ignore an old
generation, offline delivery, a non-increasing sequence or time regression
without refreshing the reading. A sequence gap establishes a new baseline
and cannot trigger an edge. Use strictly increasing sequence
numbers per channel. Sequence zero is not a sample. A falling counter increments its reset count
without inventing consumption. `{:disconnect, source}` removes its readings
and takes it offline. `{:replace, source}` clears them and brings the source
online in the next generation even after a direct hot swap. Retire a
dependent review or readback. A different source cannot clear the hold.

**WLB15-04.** Evaluate only a consecutive fresh false-to-true trigger.
Require fresh passing guards and feedback different from the desired
value. Manual is an event input. Each accepted true observation cancels
review or ends a readback as unconfirmed and starts the hold at receipt.
A stale manual sample updates the visible reading without starting a
hold. During the hold no edge opens review. An explicitly disconnected
manual source blocks new reviews until replaced.
Changes to the trigger, feedback or a guard invalidate an open review.
Unrelated samples do not. New inputs cannot silently replace a decision
or automatically replay an effect.

**WLB15-05.** `{:cancel, ticket}` cancels one current review.
`{:approve, ticket, result}` records one synthetic attempt against a
current review, with `:accepted`, `:refused` or `:unknown` supplied by
the test peer. Refusal closes it. Acceptance and uncertainty await a
fresh feedback sample taken strictly after the attempt and before the
deadline. The first such sample closes the attempt as `:matched` or
`:mismatched`. No observation can credit a timed-out attempt. Neither a
match nor an acknowledgement establishes a physical effect. A repeated
or foreign ticket is inert. Only a new edge can propose again.

## Failure, continuation and compatibility

Return `{:error, %Wotex.Lab.Error{}}` in phase `:rehearsal` with
`:invalid_plan`, `:invalid_event`, `:event_limit` or `:time_overflow`.
Locate an event failure by 1-based position. Retain no partial result,
raw input or peer identity in an error. Replaying a prefix reconstructs
its own state. The browser owns one bounded trace per connected view.
Replace it on reset, example change or disconnect. Bind browser input
to the active view and trace revision. Verify the session
on every command. Expose only server-supplied example controls and
current tickets. No endpoint, credentials or user code enter the view.

The API is additive. The optional Workbench view uses existing session
and appearance rules. It starts no room, listener or collector. Keep
the existing room, protocol profiles, routine evaluators, releases and
browser jobs independent of the examples.

## Examples and decisions

The [simulator guide](../labs/simulators.md) owns the local run commands.
Use a dark-sample limit of 20,000 millilux, a desired level of 65 percent,
10,000 ms of manual hold and a 5,000 ms timeout in the lighting example.
The first trigger value is false. Start feedback at 0 percent. Compare
19,999 with 20,000 at the strict limit. These choices are test data.
Changing the vocabulary, thresholds and sources requires only a new plan.

## Acceptance

| Case | Required observations |
| --- | --- |
| WLB15-T1 | Split and combined sources give the same eligible edge. Monitor a different vocabulary, boundary values and a counter reset. Reject missing roles, duplicate guards, guessed units and unsupported comparisons. |
| WLB15-T2 | Compare a bright and dark trace. Check first sample, duplicate gesture, stale guard, hold boundary, late packet, gap, source replacement and an unrelated reading. |
| WLB15-T3 | Refuse, cancel, lose a reply, inject same-time feedback, then supply a fresh match or mismatch. Check review expiry, timeout, lost source and repeated tickets. Count at most one attempt per review. |
| WLB15-T4 | Check exact and one-over event limits, malformed terms, deterministic replay, session isolation and inert mounting. Exercise the keyboard and narrow layout in Chromium. |
| WLB15-T5 | Feed real observations from isolated software peers. Compare the independent write and read traces. Keep the hardware outcome unrun. Benchmark a short replay and the longest admitted trace. |
