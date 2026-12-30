# Wotex Matter completion contract

Plan version: 1.6.1. Package baseline: 0.1.0. Normative owner:
[specification catalogue](../specs/catalogue.yaml).

## M2 · Independent bridge controllers

The [two-fabric record](../provenance/two-fabric-bridge-2026-12.md)
identifies the installed inputs and results for WMA10-T1–T5. It also
records a timeout on the first attempt at the separate SDK runtime matrix
and the subsequent full run. Use the following procedure to repeat M2.

Start with [output admission](exposed-bridge-profile.md#independent-output-admission)
in both native builds. Verify that observation publication and clock
probes cannot block a report read. Exercise all three output classes,
including the last identity. Repeat the two-subscriber case with
immediate reporting in the installed consumer.

[WMA.10](../specs/WMA.10-independent-bridge.md) has a selectable harness. Start with
the [installed software profile](exposed-bridge-profile.md#independent-software-controller)
and verify the client capabilities and pins. Run WMA10-T1–T3 for
commissioning, independent conflicts and group and scene isolation.
Include subscription reads in the per-fabric trace. Check the last
approved light reading before a separate source supplies feedback for
each scene. Compare both controllers again after that observation.
Exercise immediate and delayed scene recall directly on the registered
cluster. Check that no recalled target can publish its own observation.
Then run T4–T5 for store reopen, fabric replacement and interrupted
commands. Verify loss of the old session before local retirement,
then prove the replacement requires separate authorization.
Require every case in ordinary and sanitized builds, with
both controller and bridge observations. Keep existing shared-SDK checks
and the single-controller baseline separate. Real controllers and devices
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

The optional controller port requires malformed-input and exact open-response
tests, plus both WMA.08 stress workloads in isolated Linux namespaces. Keep the
existing operation counts, deadlines, failure outcomes and cleanup evidence.
The controller must still open without the option. Check recovery after startup
and stress faults against separate commissioned peers so outstanding report
retries from other tests cannot delay the first recovered read.

Consumer policy, deployment and publication are outside this package.
The source, specifications and evidence contain no consumer-specific metadata.

## Evidence rules

Every advertised behavior must name executable tests and exact standard
revisions. Negative responses and timeouts fail interoperability assertions.
Hardware tests require explicit target configuration; default tests never
contact a physical target. An injected response simulator proves adapter contracts only. Real upstream
software stacks using virtual controllers/radios can prove the explicitly
labelled software interoperability cells; they do not prove physical RF behavior.
Mutable audit notes remain in the ignored root `docs/tasks/local/wotex-matter/`;
this document is a durable acceptance contract, not a progress tracker.

The concrete software scope, API and state-machine decisions are in
[WMA.01](../specs/WMA.01-library-contract.md) and
[WMA.05](../specs/WMA.05-software-contract.md). Follow the
[ordered implementation sequence](software-implementation.md) for required
software fixtures, vector traceability, validation and local commits.

The mandatory target also includes [WMA.06 standalone API and preservation](../specs/WMA.06-standalone-client-and-preservation.md).
The ordered software plan assigns its N requirements and concrete F cases to
implementation packages; parsed fixtures and scenario identifiers alone do not
accept those packages.

The [WMA.07 integration contract](../specs/WMA.07-wotex-integration.md) and
[versioned catalogue](../specs/catalogue.yaml) are also mandatory. Acceptance
requires both native protocol workflows and supported cells through public core/Runtime
APIs. Dependency artifacts and local source evidence remain separately identified.

The [WMA.08 native backend contract](../specs/WMA.08-native-backend.md)
requires a first-party compiled Port and Mix/ExUnit software tooling.
Python is permitted only for required upstream build tools or an explicitly
justified independent software peer. It is not part of production execution.
