# Wotex Thread completion contract

Plan version: 1.3.0. Package baseline: 0.1.0. Normative owner:
[specification catalogue](../specs/catalogue.yaml).

## M5 · Simulated Joiner recovery

[WTH.08](../specs/WTH.08-simulated-commissioning.md) extends the existing
Joiner software tests. Reproduce the final callback and explicit attachment
before adding WTH08-T1–T2 for both identities and expired or removed
admissions. Add T3–T5 for controlled cancellation, owner loss and store
reopen. Check both software inventories and independent leader observations.
Keep late-callback fixture results distinct from simulated-network results.
Both inventories require all eight scenarios. Only a complete, verified
software run establishes a result for a platform. Real RCPs and radios
belong to M8.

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
