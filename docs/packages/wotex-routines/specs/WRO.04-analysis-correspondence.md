# WRO.04 — Analysis scope and semantic correspondence

Version: 0.2.38. Updated: 2026-12-19. Status: implemented for six bounded software profiles.

The [combined analysis checks](../provenance/analysis-correspondence-2026-12.md)
cover the supported projections, concrete paths, replacement workers
and evidence reuse on one set of package trees. Each projection has
its own finite language. A checked search never grants authority.
The host owns operating system containment and deployment decisions.

Version 0.2.38 adds [precedence and time checks](#consumer-precedence-and-temporal-guards)
to WRO04-T2. The six projection scopes and consumer APIs stay unchanged.

Version 0.2.37 adds [parallel pending path checks](#parallel-pending-path-correspondence)
to WRO04-T2 and WRO04-T3. The projection, request, queries and Witness
grammar stay unchanged. Parallel replay returns the labelled trace
digest and a checked decision for each step alongside the Witness.

Version 0.2.36 adds a [parallel pending projection](#parallel-pending-projection)
to WRO04-T1 through WRO04-T3. The new profile compares both ordered
inputs and the complete two-contributor decision before handoff.
The existing profiles retain their own query shapes and omissions.

Version 0.2.35 adds [conditional path checks](#conditional-path-correspondence)
to WRO04-T2 and WRO04-T3. The projection, request, queries and Witness
grammar stay unchanged.

Version 0.2.34 adds a [conditional proposal projection](#conditional-proposal-projection)
to WRO04-T1 through WRO04-T3. A changing integer Fact may make a
comparison true, false or unknown. The Witness vocabulary adds
`condition_required`. Earlier model bytes and queries stay unchanged.

Version 0.2.33 adds [proposal trace correspondence](#proposal-trace-correspondence)
to WRO04-T2 and WRO04-T3. The Witness vocabulary now includes the
existing model claim `fixed_absolute_proposal`. Model bytes, queries
and earlier replay properties retain their meaning.

Version 0.2.32 adds a [completed search check](#checking-a-completed-search)
to WRO04-T3. The four projections, existing binding check, analysis
request, result and search protocol retain their current grammars.

Version 0.2.31 adds [satisfaction trace correspondence](#satisfaction-trace-correspondence)
to WRO04-T2 and WRO04-T3. The four installed projections keep their
model bytes, queries and bounds.

Version 0.2.30 adds the [unsent satisfaction projection](#unsent-satisfaction-projection)
to WRO04-T1 through WRO04-T3. The earlier projections keep their exact
environments, model bytes and query bounds.

Version 0.2.29 binds a [delay path](#delay-trace-correspondence) to one
complete concrete Witness. It adds checks for proposals before a delay
finishes and at or after a root deadline. Earlier properties, request
identities, model bytes and receipt paths retain their existing meaning.

Version 0.2.28 adds the [delay and deadline projection](#delay-and-deadline-projection)
to WRO04-T1 through WRO04-T3. The earlier projections keep their exact
source restrictions, model bytes and query bounds.

Version 0.2.27 adds [receipt trace correspondence](#receipt-trace-correspondence)
to WRO04-T2 and WRO04-T3. The frozen model bytes, query and claims stay
unchanged.

Version 0.2.26 adds [installed interpreter retirement](#installed-interpreter-retirement)
to the independent evidence required for WRO04-T4.

Version 0.2.25 requires [literal partitions and refusal paths](verified-decision-v1.md#executable-partitions-and-refusal-paths).
Check the single-pass interval accumulator against the independent arithmetic
reference and the public refusals under both Time grammars.

Version 0.2.24 requires [rehashed field checks](verified-decision-v1.md#rehashed-transition-fields)
under both Time grammars. The point corpus also pins the distribution of
events, outcomes, Runs and Times so omissions cannot hide behind an unchanged
total.

Version 0.2.23 extends the [time-cell checks](verified-decision-v1.md#time-cell-traversal)
through [the public verifier](verified-decision-v1.md#public-decision-traversal).
It counts program regeneration, pending and transition traversal, dispositions
and conflict checks across fresh and retained decisions. The consumer's
transaction costs remain separate.

## Required outcomes

**WRO04-01.** Compile the same complete WRO.02 source-bound IR into runtime
decisions and supported semantic model projections. Generic rewriting/search
belongs to ExMaude; behaviour model compilation belongs to the routines package.
Consumer policy/proof obligations and final activation remain consumer-owned.
No backend success, schema validation or empty conflict list supplies admission.

Keep four result axes: input/model validity; findings; execution completion;
and consumer admission. Completion distinguishes bounded completed search,
truncation, timeout, unavailable backend, unsupported semantics and error.
A counterexample is a witness under named assumptions. Bounded absence remains
inconclusive where positive evidence is required.

**WRO04-02.** Every projection declares supported semantics, properties,
environmental changes, input domains, finite abstraction/horizon, fairness,
queue/time bounds and omissions. Relevant unknown/stale facts, source epochs,
multiple writers, overrides, partial/unknown effects, deadlines and causal roots
cannot disappear. Unsupported constructs return explicit unsupported scope
rather than a no-op model. A cycle witness needs its fairness/environment
qualification; an abstract witness is checked concretely before incident claims.

**WRO04-03.** Evidence binds exact source, IR/compiler, installed behaviour and
mapping, model closure/runtime, time-zone/clock policy, constraints and
effective budgets. Identity checks precede reuse. Changed dependencies or
consumer assumptions invalidate affected admission, not historical receipts.
Structural arguments are permissible only for an explicitly bounded supported
profile with independent runtime/guard correspondence.

**WRO04-04.** Keep an independent AST evaluator, calendar-day oracle and
transition reference that do not call production IR/recurrence/arbitration.
Mutations must expose dropped unknowns, steps/effects, complete-set members,
temporal guards, manual precedence and root accounting. A compile/harness
failure is not evidence that a behavioral assertion caught a mutation.

**WRO04-05.** Analysis execution is opt-in and consumer-supervised. Trusted
digest-addressed model bytes enter bounded workers; devices/profiles/voice
never supply raw Maude source or include paths. End-to-end budgets include
queue/preparation/native execution/parsing/result construction. Uncertain
workers retire before reuse; OS memory/process/file containment is a distinct
host requirement. Analyze definition/composition/assumption changes, not every
sensor event. Backend loss blocks fresh proof-required admission while applicable
admitted work continues with current runtime guards.

## Entry, compatibility and acceptance

The current ExMaude public API and its limited models are not silently promoted
to composed/temporal proof. Before code freeze projection profiles, result/error
values, evidence identity and independent trace/mutation corpus. Select any
producer enhancement in ExMaude itself; no proprietary consumer model belongs
in its generic kernel. Optional analysis remains absent from ordinary package
load and pure decision evaluation.

| Case | Requirements | Expected observation / falsifier |
| --- | --- | --- |
| WRO04-T1 | 01–02 | Unsupported timer/unknown/invocation semantics reject; timeout/truncation/empty bounded search never become positive admission |
| WRO04-T2 | 02–04 | Independent finite traces agree on every declared runtime property; listed behavior-changing mutations produce asserting refusals |
| WRO04-T3 | 03 | Change source, model, compiler, behaviour, time basis or policy after cache warming; affected evidence refuses reuse |
| WRO04-T4 | 05 | Worker failure/replacement/output bound cannot reuse stale evidence or starve ordinary control; native retirement and containment proved separately |

## Closed evidence/result boundary

`AnalysisResult.new/2` takes a complete closed JSON result and explicit Limits.
Format is wotex.routines.analysis.result@1. Exact members are format, binding,
validity, findings, execution, admission, reason, counts and effective_limits.
Binding has exactly scope_digest, model_digest, source_digest, ir_digest,
compiler_basis, behaviour_digest, mapping_digest, runtime_digest, policy_digest,
time_basis_digest and budget_digest; every member is a SHA-256 identity. They
bind different subjects and cannot substitute for one another.

Validity is valid/invalid/unsupported. Execution is completed_bounded/truncated/
timeout/unavailable/unsupported/error. Admission is only inconclusive/blocked;
this generic result carries no positive authorization. Findings is a finite
array of closed kind/property/trace_digest/concrete records. Kind is
counterexample; property is a nonempty bounded name; concrete is validated or
unvalidated. A validated concrete counterexample requires blocked admission even if execution
was truncated, but an abstract witness alone remains inconclusive. Invalid or
unsupported validity has no findings and cannot claim completed search.
Unsupported validity requires unsupported execution. Validated-witness findings
require valid input/model and completed_bounded or truncated execution. No
absence, zero count or schema validation becomes a positive finding.

Counts has states and transitions, each explicit null or nonnegative bounded
integer. Completed bounded execution requires both counts; other completion
states may lack them. Effective limits has exactly total_ms, max_states,
max_transitions, max_depth, max_model_bytes and max_output_bytes. All are explicit
positive selections: total_ms <=60000, max_states <=100000,
max_transitions <=1000000, max_depth <=256; byte bounds are no greater than
Limits.max_bytes. Reported counts cannot exceed their selected bounds. budget_digest is the canonical SHA-256 of effective_limits; altered selections cannot retain the old budget binding.

Reason is explicit null or model_invalid, scope_unsupported, budget_exhausted,
backend_unavailable, counterexample, incomplete, correspondence_failed or
stale_evidence. Completed bounded absence has null reason/inconclusive admission;
blocked admission requires a validated concrete witness and counterexample
reason. Unknown fields/axes, unsupported combinations, duplicate property/trace
identities and exceeded bounds refuse with payload-free Error.

`AnalysisResult.to_map/2` revalidates. `AnalysisResult.current/3` additionally
requires the complete expected binding and compares every subject before reuse;
changing policy, time basis or budget invalidates cached correspondence just as
changing source or runtime does. Constructors verify bounded shape and declared
consistency, not authenticity of supplied evidence or a consumer's assertion
that a witness was concretely validated. The producer adapter/replay seam must
establish that validation; the host independently owns evidence custody and
final admission. A caller-built native result is not trusted merely by its type.

`analysis_result_test.exs` checks that an empty completed search cannot
authorize, abstract witnesses remain inconclusive, a change to any
binding subject invalidates reuse and inconsistent limits or result
axes refuse. The [installed checks](../provenance/analysis-correspondence-2026-12.md)
exercise the model runner and replay separately.

## Checking a completed search

Use `Wotex.Routines.Analysis.verify_completion/6` for the completed result
of an installed query. Supply the retained result, current
Program, current scope, current request, Profile and Limits in that order.
The return is `:ok` or a payload-free structured refusal. A match means
only that these inputs are consistent. The consumer owns the record,
its provenance and authenticity, the interpreter installation, the
applicability of the assumptions and any admission decision.

Rebuild the model from the current Program and scope. Check the same
request shape, supported runtime, Time domain, selection and eleven
binding subjects used by `Analysis.run/5`. Obtain those inputs independently
of the retained result. A request carrying an old subject is refused as
`stale_analysis_binding`. A valid retained result for a different current
binding is refused as `stale_analysis_evidence`. Even a matching behaviour
or compiler digest cannot excuse a different mapping, budget or clock.

Revalidate raw and native results with the closed result grammar. Require
the exact completed response of the selected query. Its input is valid,
its execution is `completed_bounded`, its admission is `inconclusive`, its
reason is null and it has no findings. The state and transition counts
must equal the graph counts below. A smaller, otherwise valid count,
an incomplete execution or another well-formed response cannot stand
in for that completion. Return `analysis_completion_mismatch` on a
difference after checking the bounds.

| Profile | States | Labelled edges | Minimum depth |
| --- | ---: | ---: | ---: |
| `proposal-prefix@1` | 3 | 5 | 2 |
| `receipt-prefix@1` | 12 | 37 | 5 |
| `satisfaction-prefix@1` | 14 | 45 | 5 |
| `delay-prefix@1` | 20 | 68 | 5 |
| `condition-prefix@1` | 8 | 44 | 2 |

The selected depth, state, transition and model byte limits must fit
the regenerated graph and emitted model. Refuse `analysis_completion_bound`
if any falls short, even with a recomputed budget digest and reduced
counts. Existing result-grammar errors, including a reported count over
its own bound, take precedence. Check the encoded completion against
`max_output_bytes` and return `analysis_output_bound` on overflow.

The comparison starts no worker, reads no installation, clock or cache
and does not recreate search timing or interpreter output. It cannot
establish that a search ran. Use `AnalysisResult.current/3` for the
separate question of binding equality on any admitted result, including
timeouts and findings. Keep concrete witness checks separate.

## Independent transition reference profile

The first transition reference consumes original source AST, explicit pinned
child definitions, prequalified predicate values, binding effect deadlines and
a finite sequence of caller-supplied events/times. It never consumes compiled
IR or calls production compilation, truth, receipt, execution or arbitration
helpers. The test harness alone compiles the same source for the public Kernel
and compares the two results. Source/definition validation, exact unit
conversion, fact qualification and calendar expansion have their own acceptance
lanes; they are not inferred from prequalified oracle inputs.

The finite reference profile covers manual roots; literal/comparison and nested
three-valued predicates; absolute effects; sequence; all-required parallel;
sticky conditional choice; finite waits/delays; and parameter-free pinned child
invocation with its own condition/duration. Parameter unit conversion, temporal
trigger identity, edge qualification and collection arbitration remain separate
reference profiles. Unsupported reference input fails the harness explicitly;
it never supplies an expected no-op.

Compare every transition's aggregate outcome/reason, canonical step paths and
kinds, statuses, selected branches, start/deadline coordinates, retained receipt
references/outcomes, spent root references and ordered proposal binding/input/
completion. Check original identities for stability and uniqueness separately;
the reference does not call the production identity hash. Include duplicate,
out-of-order and conflicting receipts, admission refusal, below-threshold ACK,
unknown/failure, cancellation before/after handoff, later historical evidence,
deadline equality/regression/generation change, and definition removal.

Behavioral mutation checks run isolated production-module replacements against
the same assertions. A baseline run must pass first. Each declared single-site
mutation must compile and reach ExUnit, then fail an assertion; missing mutation
sites, compile errors, crashes or timeouts are harness errors. Initial mutations
drop unknown under comparison, advance on a protocol ACK below a reported-match
threshold, omit a parallel branch, ignore the root elapsed deadline, discard
held spend, and allow effects through a false/unknown root gate. These checks
establish sensitivity only to those mutations in the declared finite profile.
They do not complete model projection, calendar/reference-set mutations, native
containment, consumer transaction evidence or physical qualification.

Executed finite-reference evidence is `correspondence_test.exs` and the independent predicate cases in `evaluation_test.exs`. `bin/check_correspondence.exs` executes a passing baseline and six isolated replacements; its formatter distinguishes assertion failures from harness errors. These are software correspondence checks for this reference profile, not a completed analysis/admission gate.

## Consumer precedence and temporal guards

For WRO04-T2, start two separate manual Programs that write the same
Property. Enumerate all four ordered Boolean input pairs. Independently
combine allowed, refused and unknown constraints with ordinary, selected
and suppressed overrides on each proposal. This gives 81 ordered policy
pairs per input. Run the same table under both Time grammars, first on
fresh proposals and then on retained work with no new proposals.
The 1,296 comparisons must agree on every outcome and every contributor
in the selected groups. Compare the entire result from
`Arbitration.decide/5` with the independent all-pairs reference. Pass
the reference result directly to `Decision.check/4` with a decision
created before choosing the current policy.

Repeat the comparison with five Programs. Two conflict, two are
equivalent and another has a separate resource. Vary the batch limit
from one to five in both phases and both grammars. Check that the
conflict persists and the equivalent Programs share a dispatch when
selected. Reject incomplete membership and changed snapshot membership.
Reject altered decisions, contributors, policy, identity or batch limit
even with a valid decision certificate. These are software choices on
the provided set. They do not discover missing host work or authorize
a dispatch.

Run the scalar, calendar and civil guard checks against the public
adapters. Include a negative due instant and exact one-shot endpoints.
Feed the calendar adapter independently repeated instants and ordinals.
At both ends of a UTC query, move the bound by one microsecond while
keeping the producer's response unchanged. Require the exact half-open
window. Alter civil dates, weekdays, wall times and fold policies one at
a time. An invalid point must refuse the complete page. The isolated
adapter fixtures do not replace the [installed Gregorian day checks](../provenance/temporal-software-2026-12.md).

Run the two corpus selections with `bin/check_correspondence.exs`.
Each unmodified suite must pass. Restore compiler diagnostics immediately
after compiling a replacement so a fixture can still verify its own module
setup. Require every replacement to reach all tests in its suite with
assertion failures and no other failures, invalidations, skips or exclusions.

| Selection | Baseline cases | Changes | Required detection |
| --- | ---: | ---: | --- |
| `--precedence` | 7 | 22 | Omitted members, pending contributors, constraint and override order, whole-set conflicts, coalescing, batching and changed verification inputs |
| `--temporal` | 28 | 22 | Scalar bounds, stale cursors and clocks, exact retained coordinates, calendar order, civil selection and partial output |

## Bounded concrete witness replay

`Witness.replay(program, witness, profile, limits)` is an opt-in pure check of
one finite claimed runtime-property counterexample. It invokes the public
Kernel with the supplied frames and its own bounded mathematical original
ledger. It is not a model search, a calendar oracle or an authenticated Store.
All facts/time/receipts remain explicit caller assertions. Reproducing a
violation establishes that this trace violates the named software property
under those inputs; it does not establish that a device or host experienced it.

Witness is closed JSON with exactly format, property, program_digest,
source_digest, compiler_basis, max_steps, max_originals, initial and frames.
Format is wotex.routines.witness@1. The three program subjects must match the
complete current regenerated Program. max_steps is positive and <=256;
max_originals is positive and <=1024. Both also obey JSON Limits. frames is a
nonempty ordered array no longer than max_steps; each frame has exactly event,
snapshot and time, using WRO.02's complete values. There is no implicit clock,
empty snapshot, receipt, original or authority. initial has exactly runs and
edge: runs is a bounded array of fully checked Runs for distinct originals of
this Program, with at most one nonterminal run; edge is explicit null or its
fully checked Edge. Total retained originals never exceeds max_originals.
Unknown members, stale subjects, invalid retained values, incoherent histories,
unsupported properties and exceeded input/work/output bounds refuse.

Before each frame choose its retained original and the sole current busy run;
call Kernel once and retain its returned Run/Edge before the next frame. A
Kernel refusal ends replay with its typed refusal and no reproduced finding.
Only returned transitions are evidence; callers cannot supply claimed outputs.
Terminal originals stay in this replay ledger. It performs no compaction,
Store operation, admission callback or physical repetition.

Select a named property from the following table. Callers cannot supply code.

| Property | Concrete violation |
| --- | --- |
| proposal_once | A step original is proposed twice, including one already started in initial retained history |
| fixed_absolute_proposal | An emitted proposal differs from the single root Boolean Property write or the transition emits more than one |
| condition_required | A new proposal is emitted on a false or unknown comparison in the single-comparison profile |
| held_spend_retained | A previously held exact original/ref pair disappears or changes on that original's next transition |
| stopped_continuation | A previously completed/refused/failed/unknown/cancelled/expired/partial root produces a new proposal |
| completion_evidence | A completed effect lacks its handoff or accepted receipt at/above its installed completion threshold |
| delay_not_early | A proposal precedes the end of the first delay in a two-child delay/effect root sequence |
| deadline_closed | A Run issues a proposal at or after its exclusive root deadline |

Property checks inspect returned public records independently of production
receipt/execution helpers. The effect paths/thresholds come from the complete
current IR; all possible paths, including invoked/conditional copies, count.
This vocabulary does not claim liveness, fairness, physical causation,
authority validity, completeness of environmental inputs or complete-set safety.
Those require independently declared projection/property profiles.

Successful output has exactly format (wotex.routines.replay@1), property,
trace_digest, program_digest, source_digest, compiler_basis, reproduced,
violation_step and transitions. The trace digest binds the complete checked
Witness; it is not authenticity. reproduced is Boolean; violation_step is the
first zero-based violating frame or explicit null when none. Continue the finite
trace after a violation so receipts/history remain reviewable; any later refusal
invalidates the complete claimed trace. transitions retains all complete Kernel
results in frame order. The whole output obeys JSON Limits. A valid finite trace
with reproduced=false is not positive admission or proof of universal safety.
An analysis adapter may mark a finding concretely validated only after matching
its complete model/assumption binding and reproduced=true for the named property.

Acceptance covers valid nonviolating staged/cancelled/history traces, a false
witness claim, stale program subjects, empty/extra/over-budget input, invalid or
foreign retained histories, complete output/digest stability, and deliberate
property-violating returned-record mutations caught by these checks. Public
replay integration and property-check sensitivity remain separate evidence;
an invalid forged Run is not a concrete counterexample.

Implemented replay evidence is `witness_test.exs`: public replay validates finite trace/history/subject bindings, rejects false or malformed claims, retains staged/cancelled history and enforces amplification bounds. Separate returned-record mutation tests exercise all four property checks; their forged records deliberately refuse public replay. The shipped `wro-04-witness.schema.json` reconciles WRO.02 execution definitions offline and describes both input and output. The [six path checks](../provenance/analysis-correspondence-2026-12.md)
exercise correspondence between the installed models and replay.

## First inert proposal projection

`Model.compile(program, scope, profile, limits)` is pure compilation to an inert
model artifact, not a search or admission. The first projection profile is
proposal-prefix@1, purpose proposal_generation_only. It supports exactly one
manual, unconditional literal-true, parameter-free Boolean writeproperty effect
at root path []; overlap is reject. There is one declared/resolved binding and
no child definitions. Unsupported predicate/trigger/type/operation/step/closure
refuses explicitly; no effect or unknown predicate becomes a no-op model.

Scope is a closed required object: profile, purpose, initial_history,
time_policy, environment, claims, omissions and policy_digest. Required values
are proposal-prefix@1, proposal_generation_only, no_existing_run,
frozen_before_deadline, and manual_and_cancel_one_original, respectively.
claims is exactly [proposal_once, fixed_absolute_proposal]. omissions is exactly
[admission, handoff, receipts, time_progress, fact_changes, multi_original_overlap,
authority, complete_set_arbitration, physical_effects]. policy_digest is an
explicit consumer-verified SHA-256 assumption identity, not a grant.

The finite environment starts with no original history, one active current
program, unchanged source/mapping and a fixed valid elapsed/clock epoch before
the root/effect deadline. Its valid trace alphabet is manual submission/replay,
and cancellation once an original exists. No admission or handoff ever occurs.
Unknown/partial physical outcomes and device-behaviour analysis are outside
this pre-admission horizon; the installed basis's device model classification
is not promoted. No fairness, time progress or liveness property is claimed.
Any receipt, time/environment change or other-original trace needs another
declared supported projection; this artifact cannot evidence those obligations.

The transition model has fresh/count0, proposed/count1 and cancelled/count1
states. The first manual event emits the exact compiled absolute Boolean and
fixed target/basis. Duplicate manual events emit nothing and keep count1.
Cancellation emits nothing and preserves count1; manual/cancel replay after
cancellation cannot produce another effect. Cancel with no original is a
Kernel refusal and outside the valid alphabet. Model count denotes emitted
inert proposals, not held-root spend. The full effect descriptor and complete
current Program remain in the artifact; source/IR/compiler identities stay
distinct. Model symbols are installed static syntax; no source/profile/Thing
string becomes Maude code or an include path.

Artifact has exactly format (wotex.routines.model@1), program, scope,
scope_digest, model_bytes and model_digest. Digests bind canonical scope and
exact generated model bytes, respectively. Full regeneration in Model.to_map/3
and Model.current/5 rejects altered native artifacts even with recomputed
digests. The complete output/model bytes obey JSON Limits. Scope is not inferred
from a backend query or default. Optional execution budgets and full evidence
binding are supplied by the separately owned analysis runner; loading/compiling
this artifact starts no worker or filesystem operation.

Acceptance compares model prefix transitions/values against independent source
and public Kernel cases for both Boolean inputs, manual duplicates and
cancellation. Test unsupported unknown/timer/invocation/parallel/parameter
profiles, changed policy/source/compiler and recomputed forged model bytes.
Use the installed runner to check native execution. The separate
receipt, delay and parallel projections define their own additional
properties. The proposal prefix cannot establish physical effects. A completed
bounded query with no counterexample remains inconclusive for admission.

Implemented prefix projection evidence is `model_test.exs`: both Boolean values and actual emitted model-transition syntax agree with public Kernel prefixes; unknown/timer/invocation/composition/parameter profiles refuse; changed subjects and recomputed forged bytes fail regeneration. The installed consumer separately exercises native prefix execution.

The opt-in archive lane `bin/check_archive.exs --model-consumer --maude-path /absolute/maude` selects exact released ExMaude 0.5.0 in a fresh consumer and supplies explicit per-search absolute deadlines/response bounds. [Its cohort record](../provenance/model-archive-cohort.md) binds three passing native/code-identity tests and the abstract model mutation that actual Witness replay does not reproduce. This historical lane predates the package runner below and does not establish its complete budgets/containment. The initially refused abbreviated Boolean query was diagnosed and rerun successfully with explicit `= true`, preserving the producer exact-token echo guard. Only the recorded canonical form has executed evidence.

## Proposal trace correspondence

`Wotex.Routines.ProposalTrace.replay/6` takes the current Model, complete
analysis request, trace, concrete frames, Profile and Limits. Use the
[proposal projection](#first-inert-proposal-projection). Check the model,
scope and all eleven binding subjects before accepting a trace. The
request time is frozen for the whole path. This operation is pure and
starts no search.

The closed `wotex.routines.proposal.trace@1` object has exactly `format`,
`binding`, `property`, `witness_digest` and `edges`. Select `proposal_once` or
`fixed_absolute_proposal`. Supply the canonical digest of the complete
[Witness](#bounded-concrete-witness-replay) with the selected property and
current Program subjects, no initial runs, null edge, one permitted original
and a step limit equal to the exact frame count.

Each edge contains only `from`, `event` and `to`. Start in `["fresh", 0]`
and use the previous destination as the next source. The second component
counts proposals. Use integer counts. The event names the concrete action.
Its source state determines the corresponding model rule.

| From | Event | To | Rule |
| --- | --- | --- | --- |
| `["fresh", 0]` | manual | `["proposed", 1]` | manual-first |
| `["proposed", 1]` | manual | `["proposed", 1]` | manual-repeat |
| `["proposed", 1]` | cancel | `["cancelled", 1]` | cancel |
| `["cancelled", 1]` | manual | `["cancelled", 1]` | manual-stopped |
| `["cancelled", 1]` | cancel | `["cancelled", 1]` | cancel-repeat |

Supply one frame per edge with a matching event, the same original,
the identical snapshot with exactly the current Program active, and the
request Time. Repeat events exactly. Every edge consumes one transition
and one depth unit, including loops. Charge distinct states including
the initial state. Limit paths to 256 edges and enforce the request's
model, state, transition, depth and encoded replay byte bounds.

Require the first transition to emit exactly one descriptor. Check
all thirteen fields against the regenerated root step, installed
binding, Run and step original using the independent transition verifier.
Both claims require the complete descriptor. The Run and outcome stay
`running` while the step is `proposed`. Cancellation leaves all three
`cancelled`. No step has an admission, handoff, receipt or held spend.
A replay returns the complete Witness result, including the first
violation if any. Retain the request, trace and frames with the result.

The standalone `fixed_absolute_proposal` Witness property requires a
Program in the same projection. It checks every emission. By itself it
cannot detect an omitted proposal or establish the count or path.
Other Program shapes return `unsupported_model_scope` for this property.

Keep the common request, field and Witness refusals. Return
`invalid_proposal_trace` for empty or unequal path and frame lists, or
an unavailable initial event identity. Use `unsupported_model_scope`
for another model or initial active set, `stale_analysis_binding` for
a different binding, `stale_witness` for a changed Witness digest,
`analysis_bound` for a path budget overrun and `proposal_trace_mismatch`
for a disconnected edge, event mismatch, moved snapshot or clock, or
inconsistent concrete step. No positive result establishes search
provenance, admission, handoff or physical effect.

## Installed interpreter retirement

The model archive consumer measures one explicitly selected absolute executable
before the build. With `--maude-sha256`, require a single matching lowercase
digest. Missing, conflicting or mismatched inputs cannot select a fallback.
Measure the executable again in the fresh consumer. Check every declared
module against that installation, including consumer-consolidated protocols.
Bind the lock, installed application descriptors and BEAM files to one
installation digest before and after the cases. A different build can have
different debug paths and bytes. Check that the WoTEx and ExMaude applications
remain stopped. This consumer starts telemetry explicitly.

Exercise both native searches under a single-slot caller supervisor. Hold
the first command of a real Port worker at the public telemetry event.
Verify ordinary proposal progress and overload refusal. Lose the worker or
caller separately during each phase. Observe retirement of the exact worker,
its connected Port and the interpreter process. Worker loss yields only
inconclusive evidence with empty findings and unavailable counts. Caller
loss cannot deliver a result. A further request must use fresh sessions.
Cover truncation by the interpreter, a combined result exceeding the output
limit after two completed searches, and deadline exhaustion during the
literal search. No outcome grants execution authority.

The [executed consumer record](../provenance/analysis-worker-retirement-2026-12.md)
identifies six fresh installations and the exact inputs used in each.
These checks observe individual processes on a host with `ps`. They do not
establish descendant containment, hard memory or file limits, immutable
installation custody or the semantics of wider model projections.

## Explicit proposal-prefix execution boundary

`Analysis.run(model, request, options, profile, limits)` is an explicitly invoked,
synchronous, opt-in operation. The consumer runs it in its own supervised task
and bounds its admission queue/concurrency. The package starts no persistent
worker, queue, registry or callback. Each public ExMaude search uses a separate
retired Port session. Loading routines does not select or start ExMaude.
The optional backend requirement is exact released ExMaude 0.5.0; absence returns
unavailable evidence. No consumer may supply raw model/query/include text here.

Request is closed JSON with exactly format, binding, effective_limits, runtime
and time_basis. Format is wotex.routines.analysis.request@1. binding and
effective_limits have the exact AnalysisResult vocabulary above. runtime is
closed: ex_maude_version (0.5.0), ex_maude_digest (consumer-retained exact package
closure SHA-256), executable_digest, executable_version, parser_version
(ex_maude.search-run.v3) and backend (port). The latter executable identities
are checked against every actual SearchRun receipt; package version is checked
against the selected loaded dependency. Package closure custody/authenticity
remains the consumer's responsibility. runtime_digest hashes this complete
record. time_basis is the complete WRO.02 Time supplied for the frozen prefix;
time_basis_digest hashes it. This operational analysis clock is distinct from
that semantic time assertion.

The runner regenerates the full Model before backend use. scope/model/source/IR/
compiler/policy bindings come from that artifact. behaviour_digest hashes all
retained installed bases; mapping_digest hashes the complete registry and
binding map; budget_digest hashes the selected effective_limits. Every expected
binding must match, including runtime/time. Unknown members, unsupported models,
stale subjects, malformed native inputs or impossible selections return a
payload-free refusal before search. No supplied result/native artifact is trusted
by struct type alone.

Options is a closed native map with maude_path (explicit absolute UTF-8 path)
and deadline_ms (signed timestamp from this VM's monotonic millisecond clock).
The consumer establishes this deadline before its queue using the selected
total_ms. At entry the runner also caps it at entry+total_ms; it never extends a
queued request's deadline. Queue expiry, regeneration, preparation, each native
query, parsing and construction share this deadline. Expiry clears findings and
counts and returns timeout/inconclusive/budget_exhausted. Checks before and after
each phase prevent late evidence reuse; filesystem/cleanup/scheduler latency
is not a hard real-time or OS containment guarantee. Caller loss is handled by
ExMaude's public per-search retirement contract; consumer supervision owns caller
lifecycle. A failed/uncertain session is never reused or automatically replayed.

The proposal-prefix scope has exactly three reachable prefix states and five declared rewrite
edges, including self-loops. These are model-profile counts, not undocumented
backend transition statistics. max_states<3, max_transitions<5 or max_depth<2
returns truncated/inconclusive/budget_exhausted before native work. The fixed
native query enumerates the three states at depth 2 with solution limit 4, so a
solution cutoff cannot masquerade as exhaustion. A second fixed query checks
the requested Boolean literal. Every query passes the shared absolute deadline,
remaining timeout and max_output_bytes to SearchRun. A completed result requires
both complete receipts, the exact three canonical states and the exact requested
literal. Changed executable/parser/model identity or mismatched correspondence
returns error/inconclusive/correspondence_failed, with no findings or counts.
Timeout, unavailable, worker/parser failure and truncation remain distinct.
Backend truncation or unsupported receipt shapes never become completion.

The runner emits only checked AnalysisResult values, with no positive admission.
This initial profile emits no concrete counterexample: unexpected native states
are correspondence failure, not a concretely validated runtime incident.
Completed bounded absence has null reason, counts 3/5 and inconclusive admission.
Generated model bytes obey max_model_bytes; oversize work returns truncated.
Complete returned JSON obeys both Limits and max_output_bytes; if even the
bounded result cannot fit, return analysis_output_bound without partial output.
No raw native stdout, private executable path or backend error payload is copied
into evidence. Unsupported wider receipt-history/time/composition/complete-set projections,
concrete model-witness translation and OS containment retain their own gates.

Acceptance includes expired queued requests with no backend invocation, shared
remaining deadlines, both Boolean values through the released native facade,
all eleven changed binding subjects, regenerated model forgery, low model/state/
transition/depth/output budgets, backend absence/loss/parser/output cutoff,
changed runtime identity and unexpected state/literal correspondence. Bounded
absence never becomes admission; adverse fake backend tests establish adapter
control flow, while extracted-archive native tests establish the selected public
producer seam. Neither establishes hard real-time or physical qualification.

Implemented runner evidence is `analysis_test.exs`: seven focused groups cover
all bindings, forgery, queue expiry, shared deadlines, selected work/output limits,
backend loss/truncation and changed native identities/correspondence. The shipped
`wro-04-request.schema.json` describes the complete offline request. Native
runner evidence is recorded in the [runner cohort](../provenance/analysis-runner-cohort.md)
through the extracted archive lane.

## Staged software-receipt projection

The additive `receipt-prefix@1` Model scope has purpose
software_receipt_transitions_only, initial_history no_existing_run,
time_policy frozen_before_deadline and environment
manual_staged_receipts_one_original. It retains the same closed eight scope
fields as proposal-prefix. Claims are exactly proposal_once, held_spend_retained,
completion_evidence and stopped_continuation. Omissions are exactly
[authority, time_progress, fact_changes, multi_original_overlap,
complete_set_arbitration, historical_receipts, physical_effects]. Policy digest
remains an explicit consumer assertion. Installed device-analysis support is
not promoted: this model describes the software kernel receiving qualified
host assertions, rather than a device producing them.

Source support is the same single manual unconditional parameter-free Boolean
writeproperty effect, additionally requiring completion reported_match. No
sequence, wait, invocation, other threshold or unknown predicate is approximated.
The environment has one unchanged active program/binding, a fixed valid clock
before every deadline and immutable references for each accepted receipt stage.
Its finite alphabet is manual (including duplicates), held/refused admission,
handoff, accepted protocol_response, accepted reported_match, failed/unknown
protocol_response, and cancellation. Result stages require held/handoff;
reported_match may skip protocol_response. Repeated receipts must be exact
logical duplicates. All post-terminal receipts (including duplicates), local_queue, correlated_report,
other stages/outcomes, grant checks and changed environmental inputs are outside
this declared profile, not inferred successful transitions.

A state records effect phase, emitted-proposal count, retained-held count,
handoff Boolean, evidence (none/ack/match) and stopped-root Boolean. Effect
phases are fresh/proposed/reserved/handed/completed/refused/failed/unknown/
cancelled; they are normalized step phases, not an aggregate physical outcome.
Manual creates one proposed effect; duplicates emit none. Held adds one retained
spend; refusal adds none. Handoff changes only a reserved effect. ACK leaves
handed status/evidence ack; reported_match completes it with evidence match.
Failed/unknown protocol_response outcomes before any accepted ACK stop the root
and retain held/handoff/evidence. An accepted ACK cannot be changed to a conflicting
outcome under the same immutable receipt slot. Cancel
changes proposed/reserved to cancelled and handed to unknown, preserving spend;
already terminal step records stay unchanged. Cancellation/manual duplicates
never emit a new proposal. Historical post-terminal receipt evolution remains
outside this scope, while its stopped-proposal claim covers manual/cancel input.

All model symbols and rules are installed syntax. Only the checked Boolean
literal enters code; receipt/Thing/author/ref strings never become executable
text. Model regeneration, size/identity and current-scope checks apply unchanged.
The additive receipt Analysis runner uses only ROUTINE-RECEIPT-PREFIX with
initial state(fresh, 0, 0, false, none, false), pattern S:State, depth 5 and
solution limit 13. A second fixed requested/B:Bool query retains the exact
source Boolean. Its independent finite alphabet in
priv/vectors/wro-04-receipt-prefix.json has 12 reachable states and 37 labelled
state-transition edges including self-loops; the longest shortest-state path is
five transitions. These are installed profile counts, separate from native
backend statistics and the 30 schematic rewrite rules. Every returned state
must match the complete canonical tuple set exactly, with no duplicate, missing
or foreign states. The native order is irrelevant. Completion requires both
checked receipts and the source literal. max_states<12, max_transitions<37 or
max_depth<5 refuses as truncated/inconclusive/budget_exhausted before search.

Successful bounded enumeration returns counts 12/37, null reason, no findings
and inconclusive admission. Changed runtime/binding, held-spend/evidence/root
state or Boolean literal returns correspondence_failed with cleared counts.
Shared queue-inclusive deadline, output/model bounds, timeout/truncation/backend
absence and redaction follow the runner contract above. Unknown scopes refuse before search; a receipt scope cannot select the proposal module,
query or counts. No counter-state is classified as a concrete incident until a
separately supported translation and actual Witness replay establish it.

Acceptance interprets the emitted literal rules, compares every modeled state
component to the public Kernel and independent source AST under the same explicit
valid finite alphabet, and covers held/handoff/ACK/report, skipped ACK, refusal,
failure/unknown, cancellation before/after handoff and manual/cancel duplicates.
Both Boolean values retain their exact proposal. Native scope execution and a
mutated ACK-completion counter-state require separate extracted-archive evidence;
abstract violations require actual Witness reproduction before incident claims.
The receipt model covers neither arbitrary compositions nor physical effects.

Implemented receipt-prefix evidence is `receipt_model_test.exs`: eighteen finite
traces (both Boolean values over nine staged/cancel/failure paths) compare every
emitted state component with both the public Kernel and independent source AST.
Unsupported installed completion thresholds and incomplete runner requests
refuse; regenerated native model forgery fails. The extracted native model
consumer additionally enumerates this scope, retains held/ACK/cancel distinctions,
and finds an ACK-completion mutation's abstract counter-state. Those native
counter-states are not concrete runtime incidents or admission.

The [receipt-model cohort](../provenance/receipt-model-cohort.md) binds native
execution and independent finite-prefix evidence to its exact source/archives.

The [quality milestone](../provenance/quality-milestone-2026-10.md) passes the
unchanged full gate and renews all four exact-archive consumer lanes together.

The receipt Analysis runner now passes three additional focused groups over both
Boolean literals, its independent 12-state/37-edge oracle, distinct query/budget
selection, queue expiry and state mutations for ACK completion, lost held spend,
stopped roots and duplicate/missing state sets. The renewed archive consumer
executes both literal values through Analysis.run/5; it keeps completed bounded
results inconclusive. The labelled replay below covers the frozen receipt
prefix. This scope excludes wider histories, changing clocks, composition
and complete sets.
The [receipt-runner cohort](../provenance/receipt-runner-2026-10.md) retains its
exact source, archives, interpreter, lock and executed checks.

## Receipt trace correspondence

`Wotex.Routines.ReceiptTrace.replay(model, request, trace, frames, profile, limits)`
checks one labelled path under `receipt-prefix@1`. Its Model and complete
analysis Request are the values used by `Analysis.run/5`. Regenerate the
Model, recompute all eleven binding subjects and require the trace to name
that exact binding. A different scope, policy, installed mapping, runtime,
time basis or budget requires a new trace. No interpreter, clock, store or
device is consulted. The request's elapsed-time budget identifies the
analysis run. The caller owns scheduling and any deadline for this pure
replay.

The closed `wotex.routines.receipt.trace@1` value has exactly `format`,
`binding`, `property`, `witness_digest` and `edges`. Select one of the
four receipt claims. Every edge supplies exactly `from`, `event` and `to`
as in the independent graph in `priv/vectors/wro-04-receipt-prefix.json`.
Each state is an ordered array of phase, proposal count, retained spend
count, handoff, evidence and stopped root. Require integer counts and
Boolean flags. Begin at `["fresh", 0, 0, false, "none", false]` and apply
only the installed labelled rules. Include the initial state when counting
distinct states. The path has 1–256 edges within the requested depth and
transition bounds. The state, model-byte and replay-output bounds also
apply. A path is independent of the order in which the interpreter visits
states.

Supply exactly one complete Witness frame per edge. Every frame has the
same snapshot, one active Program, one original and the Request's frozen
Time. Manual and cancel use the matching events. Held and refused use
admission events. Handoff uses the handoff receipt. The ack and match
labels require accepted protocol response and reported match receipts
respectively. Failed and unknown require those outcomes at protocol
response. A repeated label uses the identical event, including its
reference. An unsupported event, changed clock or different original
cannot be substituted. The consumer supplies every receipt and takes
responsibility for its provenance.

Construct a `wotex.routines.witness@1` with the selected property, current
Program digest, source digest and compiler basis, empty initial runs,
null edge, one permitted original, the exact frame count as `max_steps`
and the supplied frames in order. Require the canonical digest of that
Witness to equal `witness_digest` before replay. Call `Witness.replay/4`
and compare the six state components and proposed Boolean at each step.
Malformed inputs, divergent edges and concrete disagreement return a
payload-free refusal. No partial replay is returned.

Success returns the same `{:ok, replay}` as concrete replay. Its
`trace_digest` must equal the trace's `witness_digest`. Retain the trace
and Request with the replay to preserve their model and assumption
binding. A successful comparison with `reproduced=false` establishes
agreement on that path only. It cannot validate an abstract violation,
authorize execution or establish a physical incident. A caller-supplied
trace also cannot establish that an interpreter visited those states.

Check the independent graph with both Boolean inputs and all four
properties. The 256-step manual path must issue one proposal and remain
within the selected limits. Refuse a 257th step. Rehashing a path with
a different frozen time cannot bind it to the original Request even
when concrete Witness replay succeeds. Run
`bin/check_correspondence.exs --receipt` to check eight isolated replacements that change the proposal,
acknowledgement, spend, terminal state, handoff, binding, time or digest.
Require a passing baseline and at least one assertion failure for each
replacement, with the same test count and no errors or skipped cases.

The [installed receipt checks](../provenance/receipt-trace-2026-12.md)
record both toolchains, the 296 comparisons per toolchain, all eight
isolated replacements and the exact installed inputs.

## Continuation correspondence successor

The [bounded run continuation contract](bounded-run-continuation-v1.md) adds
explicit Time@2/Run@2, unsent satisfaction and complete pending Collection@2.
Model and Witness boundaries must either preserve the complete supported
semantics or return unsupported scope; omission, clock relabelling, a fabricated
handoff or loss of retained pending contributors cannot establish correspondence.
Concrete Witness replay now retains complete Time@2 frames and Run@2 results;
its native delay/resume case passes in the 137-case affected caller run.
Concrete satisfaction replay now checks all four runtime properties without
fabricating handoff evidence; actual accepted Runs and replay frames/results
validate against the frozen schemas. A requested satisfaction environment
explicitly refuses unsupported_model_scope in the existing frozen staged Model.
These are native cases in `test/wotex/routines/satisfaction_test.exs`.
The staged receipt profile refuses a request for complete-pending
arbitration as `unsupported_model_scope`, exercised in
`test/wotex/routines/pending_collection_test.exs`. Frozen model identities retain
their exact omissions. The [bounded continuation milestone](../provenance/bounded-continuation-2026-10.md) now passes
independent source/journal continuation consumers and all ten assertion-only
mutations with zero harness errors. The full owning gate passes 241 tests at
95.5% coverage, including package Dialyzer. This closes the bounded successor's
explicit concrete/unsupported-scope correspondence. Wider supported models,
model/witness translations, containment and current consumer admission retain
their broader obligations.

## Independent decision verification target

[The verified-decision successor](verified-decision-v1.md) owns independent
point transition/complete pending/arbitration checks and canonical time-cell
correspondence. It verifies supplied conclusions without calling the forward
transition engine. Isolated forbidden-call checks, independent source/receipt
and all-pairs oracles, two extracted consumers and assertion-only mutations
are required. The [combined verification record](../provenance/verified-decision-matrix-2026-12.md)
maps each VD case to the guarded corpora, extracted consumers, assertion
failures and public work counts. The earlier [source](../provenance/decision-source-preflight-2026-10.md)
and [journal](../provenance/decision-journal-preflight-2026-10.md) preflight
records cover their own native revisions. Frozen Model and Analysis profiles retain
their explicit unsupported boundaries. Independent decision verification
does not extend the Model grammar, establish checker containment or grant
consumer admission.

## Delay and deadline projection

The optional `delay-prefix@1` scope describes one manual original with no
prior history. It accepts a parameter-free, unconditional sequence of a
delay of D milliseconds and an absolute Boolean `writeproperty` effect.
Use one binding, no definitions and `reported_match` completion. Let R be
the root run budget in milliseconds. Require (2 ≤ D ≤ R − 2) and a
binding deadline of at least R − D milliseconds. The root deadline then
bounds the effect even at its earliest proposal. Reject all other programs
with `unsupported_model_scope`. Keep both existing prefix models unchanged.

Use the same eight scope fields as the earlier profiles. Set purpose to
`software_delay_transitions_only`, initial history to `no_existing_run`,
time policy to `elapsed_delay_boundary_samples` and environment to
`manual_resume_cancel_one_original`. In order, the four claims are
`proposal_once`, `delay_not_early`, `deadline_closed` and
`stopped_continuation`. The ordered omissions are `authority`, `admission`,
`handoff`, `receipts`, `other_time_samples`, `utc_progress`, `fact_changes`,
`multi_original_overlap`, `complete_set_arbitration` and `physical_effects`.
The policy digest is an explicit assumption. No fairness, periodic wake,
queue service or physical timing guarantee is assumed.

Keep one active Program, one immutable snapshot and the same original.
The Request Time gives the starting elapsed coordinate. Require space for
that coordinate plus R + 1 in the selected integer budget before search.
Preserve the Time grammar, UTC interval and UTC generation. The offsets
below are relative to the start, measured in elapsed milliseconds. No
system clock supplies a sample.

| Label | Input and resulting boundary |
| --- | --- |
| `manual` | Start at zero or repeat the original at its current sample. |
| `start`, `early` | Resume at 0 or D − 1. Keep waiting. |
| `due`, `last` | Resume at D or R − 1. Propose once, retaining the original proposal on later samples. |
| `deadline`, `late` | Resume at R or R + 1. Expire without proposing, including a direct jump past the delay. |
| `cancel` | Cancel at the current live coordinate. Stop without a new proposal. |
| `epoch`, `generation` | Resume at the current live coordinate with only the corresponding elapsed identity changed. Expire with `clock_changed`. |
| `back` | At a positive live offset, resume one millisecond earlier. Expire with `clock_regressed`. |
| `resume` | After stopping, resume with the exact last input Time. Retain the stopped result. |

A state has phase, offset and cumulative proposal count in that order.
The initial state is `state(fresh, 0, 0)`. Only the first manual submission
can leave it. Live phases are `waiting` and `proposed`. Only forward or
equal named samples are allowed, apart from `back`. Terminal phases are
`expired`, `cancelled`, `changed` and `regressed`. The offset is the last
accepted elapsed offset, including R or R + 1 on deadline expiry. A
regression retains the preceding offset. Only identical-time manual
repeats and resumes follow a terminal state. The original effect's start
time, deadline and input remain available in the concrete trace.

Use the fixed `ROUTINE-DELAY-PREFIX` module, the initial state above,
pattern `S:State`, depth 5 and solution limit 21. Check all 20 reachable
states and the separate `requested` Boolean literal query. The 68 labelled
edges count the complete declared relation including self-loops. Interpreter
state enumeration alone cannot verify the edges. Compare each emitted rule
and the public Kernel transition with the independent samples in
`priv/vectors/wro-04-delay-prefix.json`. Check additional admitted D and R
pairs. Require the baseline suite to pass before testing the ten changes in
`bin/check_correspondence.exs --delay`. Count a change as detected only
when a behavioral assertion fails. Compilation errors, crashes and timeouts
cannot count. The existing eleven binding checks and result axes apply. A
completed search remains inconclusive and cannot authorize a proposal.

## Delay trace correspondence

`DelayTrace.replay(model, request, trace, frames, profile, limits)` checks
a supplied path through `delay-prefix@1` against concrete Kernel results.
The closed `wotex.routines.delay.trace@1` contains exactly `format`,
`binding`, `property`, `witness_digest` and `edges`. An edge has exactly
`from`, `event` and `to`. The two states are the ordered triples above and
the event is one label. Select any one of the scope's four claims. Check
all eleven binding identities against the regenerated model and current
request before replay. The consumer must pin the digest of the complete
Witness. A supplied result or model-search transcript cannot replace it.

Require an unbroken path from the fresh state, one complete frame for each
edge and one active Program in the same immutable snapshot throughout.
The original and Program digest are fixed. Use the exact manual event on
`manual`, cancel on `cancel` and resume on every other label. A named clock
sample is relative to the request's initial elapsed coordinate. Require
the complete Time representation including both UTC bounds and, when
present, the UTC generation. For `epoch` or `generation` only the named
identity changes. For `back` only the elapsed coordinate decreases by one.
After stopping, repeat the complete last input Time, including a changed
clock identity or a regressed sample.

Start the Witness with no runs and null edge. Set `max_originals` to one
and `max_steps` to the exact nonzero frame count. Use the same path,
distinct-state, model-byte and replay-output bounds as the receipt trace.
Compare phase, accepted offset, cumulative proposal count, original,
root and effect deadlines, effect start, input and path at every step.
No spend, handoff, receipt or extra proposal belongs to this projection.
Retain the first effect start even when a later sample is still eligible.

The concrete Witness vocabulary gains two properties. `delay_not_early`
applies only to a two-child root sequence with a delay followed by an
effect. A proposal before the delay started and completed its declared
duration violates it. `deadline_closed` detects a proposal at or after its
Run's root deadline. Both use the last elapsed coordinate accepted by
the Run. A trace that disagrees with the model returns a refusal instead
of a replay result. A matching path returns the complete Witness replay.
It proves neither backend execution nor the absence of other paths.

## Unsent satisfaction projection

Use `satisfaction-prefix@1` for one manual, unconditional Boolean
`writeproperty` effect with `reported_match` completion. It has the
[source and receipt restrictions](#staged-software-receipt-projection)
of the staged prefix and one additional environmental assumption. A
single current Fact for the effect binding already matches the requested
Boolean. Freeze that Fact, its source, epoch and clock basis, the snapshot,
the original and the Time before the first deadline. The assumption
requires the same identity, continuity, freshness, quality, unit, value
and report contract as the concrete satisfaction rule. The consumer must
check it before applying this projection to a run. A missing, stale,
unknown or different value cannot support it.

Keep the eight scope fields and the exact ordered claims and omissions of
`receipt-prefix@1`. Change only these three constants.

| Field | Value |
| --- | --- |
| `profile` | `satisfaction-prefix@1` |
| `purpose` | `unsent_satisfaction_and_receipts_only` |
| `environment` | `manual_staged_receipts_frozen_matching_fact` |

Retain all 37 staged edges. A matching Fact alone leaves the ordinary
proposal and receipt paths available. Only a separate `satisfied` event
can complete an unsent step. Accept it at the root path in the proposed
or reserved phase, with the frozen Fact id, the installed report contract
and one immutable reference. Leave the proposal count at one. Retain the
held admission and its spend when present. Create no handoff, queue,
protocol or report receipt. Keep the two completed states distinct from
each other and from a handed step completed by a report.

| Source phase | Completed state in phase, proposal, spend, handoff, evidence, stopped order |
| --- | --- |
| proposed | `completed, 1, 0, false, satisfied, true` |
| reserved | `completed, 1, 1, false, satisfied, true` |

For each new state, manual, cancellation and an exact duplicate
`satisfied` leave the state unchanged. This duplicate is the only
post-terminal receipt in the profile. A conflicting event, a new
satisfaction after handoff or a change to the frozen inputs has no
accepted edge. No inferred device effect or authorization follows.

The public runner selects `ROUTINE-SATISFACTION-PREFIX`, the staged
initial tuple, pattern `S:State`, depth five and solution limit 15.
Require all 14 distinct states and compare the second `requested`
query with the source Boolean. The 34 schematic rules expand to 45
labelled edges including self-loops. These are counts of the declared
graph. Reject a smaller state, transition or depth budget before either
search. Use the same identity, truncation, timeout and correspondence
checks as for staged receipts. A complete result has counts 14 and 45,
no findings and inconclusive admission.

Expand each emitted rule independently against the states in
`priv/vectors/wro-04-satisfaction-prefix.json`. Check the full labelled
relation and every transition through the public Kernel under both
Boolean inputs and both Time grammars. Check the real state and literal
queries from an extracted installation. Retain separate runs with a
changed handoff, initial charge, held spend, completion evidence,
stopped flag and duplicate. Change the concrete Fact id, value,
duplicate check and spend in isolation. Every replacement must reach an
assertion failure after a passing baseline.

## Satisfaction trace correspondence

`ReceiptTrace.replay(model, request, trace, frames, profile, limits)`
checks the [unsent satisfaction projection](#unsent-satisfaction-projection)
with the same complete request, binding, edge list, Witness digest and
concrete frames as [receipt replay](#receipt-trace-correspondence).
Use `wotex.routines.satisfaction.trace@1` with
`satisfaction-prefix@1`. Accept the label `satisfied` and evidence
value `satisfied` in this pair only. A receipt trace cannot select the
new edges, even if its binding and Witness digest have been recomputed.

Before following the first edge, validate the entire first snapshot
against the regenerated Program. Qualify its Fact for the bound Property
at the request's frozen Time. Require the exact known Boolean input.
Return `unsupported_model_scope` at `/snapshot/facts` when the snapshot
is valid but the assumption fails. Apply this guard to every path,
including a manual prefix with no satisfaction event and a path that
finishes through the ordinary handoff and result stages.

Keep the one active Program, snapshot, original and Time unchanged for
every frame, including after a terminal step. A duplicate uses the same
event. Check every concrete `satisfied` through the Kernel with its
Fact id, report contract and immutable reference. The step must have
matched satisfaction evidence without a handoff. Compare every proposal
and every field of the six-element projected state. Retain the exact
concrete Run in the Witness. A later cancellation can set the root
status and reason to `cancelled` while the step remains completed,
the root remains stopped and all receipts and spend remain intact.

The [receipt path bounds](#receipt-trace-correspondence) apply without
change. Return only the complete matching Witness replay. Neither
model selection nor a trace match authenticates the Fact, proves a
physical change or grants a write.

Check each reachable edge with both inputs, both Time grammars and all
four claims. Rehash changed frames to exercise the assumption itself.
Compare the extracted consumer's held and unreserved paths with direct
Witness replay, including an exact duplicate. Removing the Fact must
invalidate both. Require separate asserting failures for changes to Fact
presence, value, expiry, epoch, replay classification, source clock,
snapshot equality, duplicate identity, evidence and profile selection.

## Conditional proposal projection

Use `condition-prefix@1` for one manual original with no prior history,
a single integer Property comparison and one Boolean Property write.
Compile the complete current Program. It has no parameters or invoked
definitions and has exactly two bindings. One is a `readproperty`
binding with an installed integer unit. Compare its value to an integer
strictly between the installed minimum and maximum, using `eq`, `lt`
or `gt`. The other binding is the root effect's `writeproperty` target
with a fixed Boolean input and `reported_match` completion. Refuse
compound predicates, schedules, a different effect or a boundary that
could exclude one side of the comparison as `unsupported_model_scope`.

Use the exact ordered scope in
`priv/vectors/wro-04-condition-prefix.json` with the consumer's own
`policy_digest`. The purpose is `conditional_proposal_generation_only`,
the initial history is `no_existing_run`, time is
`frozen_before_deadline` and the environment is
`manual_resume_cancel_one_observation`. The claims are `proposal_once`,
`condition_required` and `stopped_continuation`. Preserve the listed
omissions in order. The existing projections retain their closed scopes.

### Observation and history

One event at a time may supply a new snapshot of the same installed
sensor. The expected source and clock bases stay fixed. Qualify the Fact
at the request Time using the installed evidence contract. Use exact
unit conversion before comparison. The following three labels distinguish
the results.

| Observation | Meaning | Effect on a live run |
| --- | --- | --- |
| `met` | Comparison true | Enter or return to running. Propose only if the step has never started. |
| `unmet` | Comparison false | Block. Keep any earlier proposal. |
| `unknown` | Comparison unknown | Block. Keep any earlier proposal and preserve the distinction from false. |

An absent, expired, untrusted or replayed Fact, broken continuity or a
different source epoch can produce unknown. A malformed record still
refuses. No observation acts as an Event trigger. Facts, binding names,
units, source strings and threshold text never enter the interpreter.
The Program and all eleven request subjects bind the comparison. Two
comparisons can share model bytes. Changing the operator, threshold or
installation still invalidates reuse.

### Search and replay

Start the `ROUTINE-CONDITION-PREFIX` query at `state(fresh, 0, none)`.
Each state records the phase, cumulative number of proposals and the
last comparison used by a live run. A manual submission begins the run.
For each observation, use `manual-` followed by its label. A live run
also accepts `resume-` followed by the label. The `proposed` phase has
one proposal and a true comparison. The `blocked` phase retains zero or
one proposal and a false or unknown comparison. From either phase,
`cancel` keeps the count and enters `cancelled` with observation `none`.
After cancellation the bare labels `manual`, `resume` and `cancel` leave
that state unchanged. They make no new proposal or observation decision.

The eight states have 44 labelled edges. Enumerate `S:State` to depth
two with nine solution slots. Check `requested` separately against the
program's Boolean literal under the same end-to-end deadline. Exact
completion is inconclusive for admission. There is no fairness assumption,
queue, time progress, other writer, handoff, receipt or physical effect.
The abstraction permits every succession of the three results. The host
must establish that a given history is feasible.

For `condition_required`, concrete Witness replay checks every new proposal
against the independent transition observation and predicate evaluator
at that frame. Unknown and false both violate a claim of permitted
emission. A waiting or retained step without a new proposal cannot
violate this property. The consumer supplies original identity, source
continuity and the actual observations.

The independent vector lists each labelled edge. Compare its shortest
prefix and final transition with the public evaluator and Kernel under
both Boolean literals, both Time grammars and all three comparisons.
Repeat against the installed search and reject retained results when the
comparison changes. Test the count, repeat, cancellation, observation,
bound, literal and predicate checks through the isolated changes in
`bin/check_correspondence.exs --condition`.

## Conditional path correspondence

Call `Wotex.Routines.ConditionTrace.replay/6` with a current
`condition-prefix@1` model, its request, a
`wotex.routines.condition.trace@1` trace, ordered concrete frames,
Profile and Limits. The trace has exactly `format`, `binding`,
`property`, `witness_digest` and `edges`. Use the eleven request
subjects and a single declared claim. The installed
`priv/schemas/wro-04-condition-trace.schema.json` checks the record
shape. Regenerate the model and verify its request before reading edges.

Start at `["fresh", 0, "none"]`. Each edge contains exactly `from`,
`event` and `to` and must belong to the generated relation. The previous
target is the next source. Keep integer counts exact. Use one frame with
exactly `event`, `snapshot` and `time` per edge. A labelled event such as
`resume-unknown` uses bare `resume` in the concrete frame. After cancellation
only the bare event labels are legal. Every frame retains the same
original, the requested Time and the one active Program.

A new snapshot can replace only the observed Fact and the snapshot id.
Repeated ids must identify strictly equal snapshots, including after
intervening samples. The host supplies consistent Fact identities and
qualifies the source history. The caller can supply a missing observation
as a null Fact. A malformed record must refuse even when labelled unknown.

Bind the digest of the complete canonical Witness with the selected
property, empty runs, null initial edge, one permitted original and
`max_steps` equal to the frame count. Check each concrete transition
against the projected state. Recompute the three-way comparison with the
independent transition evaluator while the run is live. Check the exact
proposal descriptor, cumulative count, status, reason, root step and
start time, empty spend and absence of receipts. In a blocked run an
unstarted step stays unsent, while a proposed step retains its start.
A cancelled step preserves the count without starting a replacement.

Charge the initial and distinct visited states to `max_states`. Each
edge consumes one transition and one depth level, including a self-loop.
Accept one through 256 steps subject to the smaller effective limits.
Bound the model bytes and the canonical bytes of the full replay result.
On success return precisely the direct Witness result. Refuse mismatched
steps as `condition_trace_mismatch`, a missing or misaligned path as
`invalid_condition_trace`, and exceeded analysis budgets as
`analysis_bound`. Keep request, scope, field, Witness and installation
errors distinct. Return no partial path. A match grants no admission or
physical-effect claim.

## Parallel pending projection

Use `parallel-pending@1` for exactly one manual Program in a supplied
Collection@2 membership. Start with no history, one original and the
request Time. Require an unconditional parallel root with two direct
Boolean Property writes at paths `[0]` and `[1]`. Both use the same
sole installed `writeproperty` binding and `reported_match` completion.
The fixed input literals may differ. The Program has no parameters or
invoked definitions. Its Profile must allow two pending contributors.
Refuse any other program as `unsupported_model_scope`.

Use the ordered claims and omissions of
`priv/vectors/wro-04-parallel-pending.json` with the consumer's own
`policy_digest`. The scope checks both contributors **before** handoff,
including a retained reservation. It cannot discover other members or
prove the host's admission, authority, resource ownership or effect.
The existing five profiles still refuse this environment.

### States and decisions

Write `state(phase, left, right, decision)`. The two integers are the
cumulative charges on the original branch paths, each zero or one.
In `fresh` both are zero. The first `manual` enters `live` and issues
both proposals. A live run has a waiting root and two pending branches.
Each uncharged branch stays proposed, each charged branch reserved.
Every subsequent event emits zero new proposals. Recompute the complete
pending set on each cut, even with no new proposals. Keep the same
snapshot, active Program, membership generation, original and Time.

A live `manual` or `resume` applies the normal policy. A policy label
in the following table uses a concrete `resume` and changes only the
specified disposition for that cut. The default on each contributor
is an allowed constraint and no override. The batch limit is one group.
Resolve both contributors before applying it.

| Label | Change | Decision |
| --- | --- | --- |
| `manual`, `resume` | None | Normal |
| `unknown-left` | Left constraint unknown | `left-unknown` |
| `refuse-right` | Right constraint refused | `right-refused` |
| `suppress-left`, `suppress-right` | Suppress that path | `left-suppressed`, `right-suppressed` respectively |
| `prefer-left`, `prefer-right` | Select that override | `joint` for equal inputs, otherwise suppress the opposite path |

Normal means `joint` for identical inputs and `clash` for different
inputs. In `joint` the first contributor is selected and the second
coalesces into the same group. Keep both original identities. In
`clash` both conflict and the selection is empty. In each other live
decision, the affected path records exactly `constraint-unknown`,
`constraint-refused` or `override-suppressed`. Select the other path
alone. A preferred contributor cannot suppress an equivalent one by
priority alone.

A `hold-left` or `hold-right` receipt is in scope only if the previous
selection includes that contributor. Use a held admission for its
path and keep that exact event on duplicates. Set its bit to one and
apply normal dispositions to the resulting cut. The consumer supplies
the receipt. An abstract selection never grants a reservation. Neither
a repeated receipt nor a repeated proposal evaluation spends again.

From any live state, `cancel` stops the root and both branches, keeps
held spend and clears the pending and selected sets. The decision is
`none` in `fresh` and `cancelled`. Once cancelled only bare `manual`,
`resume` and `cancel` may repeat. They leave the state unchanged.

### Parallel searches and independent evidence

Query `ROUTINE-PARALLEL-PENDING` from `state(fresh, 0, 0, none)` with
`S:State`. Use a depth of six and a solution cap of 26. The expected
25 states include five live decisions for each charge combination
and four distinct cancelled states. Equal inputs give 217 labelled
edges, unequal inputs 209. Count labels separately, including loops
and policies with the same destination. Independently search
`requested` as `I:Inputs` for the one ordered `pair(left, right)`
of Boolean literals under the same queue-inclusive deadline. Require
both exact results. A missing, extra, duplicate or wrong state or an
altered input pair cannot constitute a completed search. Completion
remains inconclusive.

Cover every edge with the public Kernel, complete Collection@2 and
one-group arbitration. Check the full point and current decision with
the independent decision verifier. Compare both Boolean choices on
each path, both Time grammars, duplicates, opposite inputs, retained
charges, priority, constraint and cancellation cases. Compare all
generated rules to an independent finite reference. Verify all four
literal pairs in the installed consumer with the real interpreter.
Require behavioral mutations to fail through assertions. Keep model
assumptions separate from consumer membership or effect evidence.

## Parallel pending path correspondence

Use `Wotex.Routines.ParallelTrace.replay/6` for `parallel-pending@1`.
Supply the model, current request, a `wotex.routines.parallel.trace@1`
record, ordered concrete frames, Profile and Limits. The record has
exactly `format`, `binding`, `property`, `witness_digest` and
`edges`. Each edge has exactly `from`, `event` and `to`. Each frame
has `event`, `snapshot` and `time`. Follow the declared relation from
the initial state with no gaps. Keep duplicate events exact per label.
Bind the complete canonical Witness with the selected claim, null
initial edge, empty runs, one original and one step per frame.

After direct replay, reconstruct one complete Collection@2 at each
frame using the preceding run as the prior original. While running it
also fills the busy position, as in Witness. Use a null edge and no
other prior run. Require exact agreement with the
corresponding Witness transition. Independently verify the collection
and arbitration using `Decision.new/3` and `Decision.check/4`. Check
the two proposal descriptors, pending statuses, ordered contributor
identities, both individual outcomes, selection and retained spend.
No other Program or batch size can enter this projection.

The result has exactly `format` equal to
`wotex.routines.parallel.replay@1`, `trace_digest` of the complete
labelled trace, `witness` equal to direct replay and a `cuts` array
in frame order. Each cut binds the checked `decision_digest`,
`collection_digest` and `arbitration_digest` of the canonical
arbitration result. A policy-only change can leave the concrete
Witness identical. The labelled digest and affected arbitration
digest must distinguish it.

Bound the entire result, including cut commitments, by the effective
output budget and JSON Limits. Charge the initial state, distinct
targets, all transitions and path depth including duplicates. Apply
the smaller of the requested depth, transition limit and 256 steps.
A bad path shape refuses as `invalid_parallel_trace`. A disconnected
edge, changed environment, unsupported event or inconsistent decision
refuses as `parallel_trace_mismatch`. Preserve the specific binding,
scope, Witness, verification and budget errors. Never return partial
cuts. A successful replay supplies no admission.
