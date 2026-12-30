# Wotex Thread completion contract

Plan version: 1.4.0. Package baseline: 0.1.0. Normative owner:
[specification catalogue](../specs/catalogue.yaml).

## M5 · Simulated Joiner recovery

[WTH.08](../specs/WTH.08-simulated-commissioning.md) extends the existing
Joiner software tests. The eight scenarios in `test/interop/openthread_test.exs`
cover both identities, wrong credentials, expired and removed admissions,
cancellation, timeout, owner loss and store reopen. Require the final callback,
explicit attachment and the leader's independent observation before counting
a successful join. The native fixture checks late callbacks separately.

Follow the [software matrix](qualification.md#native-and-software-matrix)
in a fresh Linux simulation workspace. Verify both inventories against
`test/software/acceptance.json` and check for surviving workers and interfaces.
For WTH08-T6 run the installed consumer against the same verified
simulators. Require eight case matches in each observer build, exact
archive origins and unchanged source evidence. Keep the default
archive lane independent of the SDK.
Record architecture and execution mode with each result. A run covers only
the selected platform. Real RCPs and radios belong to M8.

## Existing package contract

Graduate this library independently. Acceptance requires typed values and
conversion, exact-revision protocol rules, Form mapping with extension
preservation, structured errors, explicit OTP ownership and cleanup, neutral
telemetry, unit/property/malformed-frame/lifecycle tests and an independent
protocol peer software interoperability lane. Physical-device validation is
separate and does not block the defined software milestone.

A compatibility adapter exposes `capabilities/0`, `connect/1`, `send/2`,
`receive/2`, `disconnect/1`, `health_check/1`, `subscribe/2`, `unsubscribe/2`.
Wire acknowledgements never establish application truth. Unsupported operations
return an explicit error or the documented optional `:not_supported` sentinel.

Consumer policy, deployment and publication are outside this repository.
The source, specifications and evidence contain no consumer-specific metadata.

## Evidence rules

Every advertised behavior must name executable tests and exact standard
revisions. Negative responses and timeouts fail interoperability assertions.
Hardware tests require explicit target configuration; default tests never
contact a physical target. An injected response simulator proves adapter contracts only. Real upstream
software stacks using virtual controllers/radios can prove the explicitly
labelled software interoperability cells; they do not prove physical RF behavior.
Mutable audit notes remain in the ignored root `docs/tasks/local/wotex-thread/`;
this document is a durable acceptance contract, not a progress tracker.

The concrete software scope, API and state-machine decisions are in
[WTH.01](../specs/WTH.01-library-contract.md) and
[WTH.04](../specs/WTH.04-software-contract.md). Follow the
[ordered implementation sequence](software-implementation.md) for required
software fixtures, vector traceability, validation and local commits.

The mandatory target also includes [WTH.05 standalone API and preservation](../specs/WTH.05-standalone-client-and-preservation.md).
The ordered software plan assigns its N requirements and concrete F cases to
implementation packages; parsed fixtures and scenario identifiers alone do not
accept those packages.

The [WTH.06 integration contract](../specs/WTH.06-wotex-integration.md) and
[versioned catalogue](../specs/catalogue.yaml) are also mandatory. Acceptance
requires both native protocol workflows and supported cells through public core/Runtime
APIs. Dependency artifacts and local source evidence remain separately identified.

The [WTH.07 native backend contract](../specs/WTH.07-native-backend.md)
requires a first-party compiled Port and Mix/ExUnit software tooling.
Python is permitted only for required upstream build tools or an explicitly
justified independent software peer. It is not part of production execution.
