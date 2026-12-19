# Wotex Routines

Bounded, inert behaviour and observation values over installed Web of Things
capabilities. Consumers own device identity, policy, credentials, canonical
observations, clocks, persistence and effects.

The source currently provides explicit limits, offline contract closure,
behaviour basis, exact dimensional conversion, qualified-fact representation
and a lossless Continuum observation adapter, complete source compilation, qualified snapshot evaluation, retained composition transitions and continuous reported-edge qualification. Loading or constructing these
values starts no routine, network operation or timer. Complete provided-set evaluation and whole-resource arbitration are also implemented; UTC interval/one-shot and boot-scoped countdown calculation are implemented; the optional direct calendar adapter refuses unavailable producer capability; the explicitly started bounded wakeup driver is implemented; real host transactions, wider analysis models and consumer runtime adoption remain accepted successors; consult the
[catalogue](../../docs/packages/wotex-routines/specs/catalogue.yaml) for status.

Wotex Routines 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

## Consumption

The family is unpublished. Follow the repository's
[pinned-source instructions](https://github.com/wotex-project/wotex#using-wotex)
or consume a coherent exact archive cohort. All siblings must be selected
explicitly; development path dependencies are not released-artifact evidence.
Supported family lanes run Elixir 1.18.4/OTP 27 through Elixir 1.20.2/OTP 29.

Start with the complete caller-selected Limits map. Every constructor returns
an accepted immutable value or a payload-free Error with code and JSON Pointer.
There is no default registry, clock or rounding policy. Basis construction
requires the exact installed contract closure; changing a proposal digest does
not install its meaning. Unit conversion requires equal dimensions and an
exact in-domain integer result. Unknown observations retain null/quality and
never become false or zero.

The [behaviour contract](../../docs/packages/wotex-routines/specs/WRO.01-capability-behaviour.md)
contains every required member and the Continuum field mapping. The shipped
schema is `priv/schemas/wro-01.schema.json`; independent scalar, event, fast/slow
actuator and media examples and hand-calculated conversions are in
`priv/vectors/wro-01.json`. They are software fixtures, not device qualification.
Checked projections revalidate caller-built structs against explicit limits.

The pure `Wotex.Routines.Kernel.advance/7` takes an explicit Event, complete Snapshot/Time and retained original/busy/edge slots. It returns inert proposals with their complete revalidation basis; the consumer persists originals and receipts, rechecks authority atomically and owns every handoff. Queue/protocol receipts never satisfy a higher installed report threshold. See the [source/kernel contract](../../docs/packages/wotex-routines/specs/WRO.02-source-kernel.md) and shipped `wro-02-*.schema.json` contracts.

Calendar consumers construct `Wotex.Routines.CalendarRequest` with a finite
query and an immutable database. The optional ExBooking pin `== 0.2.3`
lacks the occurrence API, so calendar enumeration returns
`recurrence_unavailable`. A separate consumer can test a producer with
the public occurrence API against the exact Routines archive. The adapter
always works from original trigger coordinates.

Civil weekday/time patterns use `Wotex.Routines.CivilRequest.new/4` and
`Wotex.Routines.Civil.page/3`. Supply an explicit local span of at most 366 dates,
an independent half-open UTC horizon, immutable database and gap/fold policies.
Points have no DTSTART ordinal; their original identities bind the pattern and
database basis independently of query boundaries and clock generation.
`Civil.to_map/2` and `Civil.event/6` regenerate retained input before projection
or program binding. Output Limits refuse the complete result, never truncate it.
This optional seam needs ExBooking SP.09; the selected released 0.2.3 returns
`civil_unavailable`. For a published producer check, supply
`--occurrence-archive`, `--occurrence-sha256` and `--civil-consumer` to
the [archive check](../../docs/packages/wotex-routines/specs/WRO.03-temporal-host.md#calendar-adapter-and-native-continuation).
This check leaves the package pin unchanged. Calculation grants no effect authority.

`Wotex.Routines.AnalysisResult` keeps validity, findings, completion and
admission separate. `Wotex.Routines.Witness.replay/4` checks a finite
claimed counterexample against the pure kernel with explicit frames and
retained originals.

`Wotex.Routines.Model.compile/4` projects a single manual Boolean write.
Choose a frozen proposal or staged software receipts. If a current Fact
already matches the requested value, `satisfaction-prefix@1` also models
completion before handoff. A held reservation stays charged. Use
`delay-prefix@1` for a delay followed by the write. It samples the delay
and run boundaries, cancellation and changes to the elapsed clock.
Use `condition-prefix@1` for a single integer Property comparison with
one Boolean output. False and unknown observations block new proposals.
A true observation can start the write once. The `condition_required`
Witness property checks the original observation at each emission.

Check a labelled path with `Wotex.Routines.ConditionTrace.replay/6`.
Supply the model, current request, `wotex.routines.condition.trace@1`,
an ordered list of event, snapshot and Time frames, Profile and Limits.
Keep one original and the same Time throughout. The observed Fact and
snapshot id can change. A snapshot id always identifies the same sample.
The path must agree with the full Witness even when a previous proposal
is retained during a block. The caller establishes the source history.

Use `parallel-pending@1` for a single manual Program with two parallel
writes to the same Boolean Property. Each decision considers both
eligible pending contributors even after a held reservation. The
model distinguishes coalescing, conflict, constraints and overrides.
The host supplies the complete membership and any real held receipts.
Use `Wotex.Routines.ParallelTrace.replay/6` to compare each labelled
edge with a concrete event, a full pending decision and its arbitration.
Retain the returned trace digest alongside the Witness. Two policy
choices can share the same concrete resume and give different decisions.

`Wotex.Routines.Analysis.run/5` requires the complete expected binding, an
explicit interpreter and a monotonic deadline that includes queue time.
A bounded search cannot authorize a write. ExMaude is optional and pinned
to Hex 0.5.0. See the [analysis contract](../../docs/packages/wotex-routines/specs/WRO.04-analysis-correspondence.md).

Before reusing a completed search, call `Wotex.Routines.Analysis.verify_completion/6`
with the saved result, current Program, scope, request, Profile and Limits.
It compares the regenerated model, all binding subjects, selected limits and
exact completion counts without starting an interpreter. The consumer still
verifies the record's origin and the current installation. Use
`AnalysisResult.current/3` to compare bindings on other results.

Use `Wotex.Routines.ProposalTrace.replay/6` for a path before admission.
The first manual request must produce the exact Boolean Property write.
Duplicates and cancellation keep the count at one. Use the same original,
snapshot and request Time throughout. The standalone
`fixed_absolute_proposal` Witness property checks emitted descriptors
without requiring a proposal to appear.

Use `Wotex.Routines.DelayTrace.replay/6` for one ordered path through the
delay model. Supply every event, snapshot and Time sample, including
the final clock value after cancellation or expiry. The check compares
each elapsed offset and retains the first proposal's start and deadline.
Keep the full Witness and request with the returned replay.

Use `Wotex.Routines.ReceiptTrace.replay/6` to check a labelled receipt path
against its complete analysis request and explicit runtime frames. Keep the
request and path with the returned Witness replay. A protocol
acknowledgement leaves the write pending. For unsent satisfaction, use
`wotex.routines.satisfaction.trace@1`. Supply the unchanged matching
Fact in every snapshot, even after the step has completed. A matching
path authenticates no receipt and grants no permission.

## Development

`InputMapping.new/3` checks a consumer-installed exact scalar correspondence.
`Input.project/4` joins a public Profiles proposal with explicit metadata and
registry/limits/reader_limits context into a Fact and witnesses. Mapping and
source/receipt clock mismatches refuse. Scalar conversion stays exact. Receipt
precision uses either the original exact clock or an explicitly installed
`floor_millisecond` clock, with expiry capped by the installed freshness bound.
`received_at` may remain explicit null; source UTC is never substituted.

`Input.binding_basis/3` returns the qualified external binding for Snapshot/Edge.
It preserves the Fact's external profile digest and embeds the complete installed
Mapping; the selected Basis identity remains separate. Snapshot/Edge revalidate
both against the current program, and mismatched Fact identities become unknown.
These pure joins grant no source trust or effect authority. The optional Profiles
dependency can be absent during ordinary routine use. See the [input contract](../../docs/packages/wotex-routines/specs/WRO.05-external-profile-inputs.md)
and [execution join](../../docs/packages/wotex-routines/specs/external-input-execution-v1.md).

The [completion contract](../../docs/packages/wotex-routines/plans/wotex-routines-completion.md)
orders the accepted programme. From the repository root run focused tests with
`mix pkg wotex-routines test test/wotex/routines/basis_test.exs`, then
`mix check.fast --package wotex-routines`. The package gate adds archive,
application-free and boundary checks. Repository-wide expensive gates are
selected by the owning milestone and affected mechanisms.

## License

[Apache-2.0](LICENSE).
