# Wotex Routines usage rules

These rules describe the completed public target contract. The package
catalogue records implementation status separately.

- Supply explicit limits and an immutable offline installed contract closure.
  Basis data may select installed meanings; it cannot install implementations,
  choose credentials, authorize an interaction or qualify a device.
- Use documented constructors and checked projections. Match payload-free
  errors by code/path. Do not treat caller-built structs as already validated.
- Preserve dimensions, exact units, source/receipt epochs, sequence, freshness,
  replay, continuity and derivation. Unknown is distinct from false or zero.
- Convert scalar values only to exact in-domain integers. Receipt precision is
  separate: explicitly install the exact clock or conservative floor-millisecond
  clock; never pair an old report with current processing time.
- Install the entire `InputMapping` identity before joining a Profiles proposal.
  Supply both limit selections and an explicit qualified clock correspondence;
  retain proposal/mapping/correspondence witnesses and recheck consumer admission.
  Unsupported quantities/shapes cannot relabel a legacy dimension or add an operator.
- Use `Input.binding_basis/3` for external Snapshot/Edge bindings, retaining the
  complete installed Mapping and external profile identity. Preserve explicit
  null receipt UTC and exclusive expiry; neither a Basis digest nor an evaluation
  timestamp can replace them.
- Use the public Continuum adapter with explicit scope and evidence references.
  Supply source time for conversion. Both source and receipt timestamps must
  fit years 0000–9999 through UTC normalization and represent an exact number
  of microseconds. Extra fractional zeroes are allowed.
- Whole-resource effect domains remain conservative. A protocol response is
  not reported equality or physical cause; uncertain absolute operations are
  governed by the installed repeat contract.
- Use civil queries for explicit finite weekday/time spans. Supply every policy
  and an immutable database; points have no DTSTART ordinal or continuation.
  Preserve original coordinates and database basis, regenerate checked pages,
  and reproject after clock-generation changes. Output overflow refuses the
  whole result. Missing producer capability never falls back to availability.
- Check a `proposal-prefix@1` path with `ProposalTrace.replay/6`. Supply
  the complete request, a `wotex.routines.proposal.trace@1` trace and
  identical input conditions for every step. Keep the same original
  on manual replay and cancellation. The count measures proposals only.
- Select `satisfaction-prefix@1` only with a frozen, qualified Fact matching
  the requested Boolean. Check its id, source, age, value and report contract
  before using the model. An unsent completion retains any held spend.
  Supply `wotex.routines.satisfaction.trace@1` to `ReceiptTrace.replay/6`
  and preserve the matching Fact in every frame, including duplicates.
- Select `condition-prefix@1` for one integer comparison and a fixed Boolean
  write. Keep the clock and expected source identity fixed. Supply the actual
  observations to `ConditionTrace.replay/6` with a
  `wotex.routines.condition.trace@1` path. Give changed snapshots distinct
  ids. Label stale readings `unknown` and false comparisons `unmet`.
  Neither reading can trigger a proposal.
- Select `parallel-pending@1` for exactly two parallel Boolean writes
  to one Property. Supply both original contributors on each live cut.
  Compatible inputs coalesce. Opposing inputs conflict unless the stated
  constraints or overrides exclude one. Retain each held charge once.
  Use `ParallelTrace.replay/6` to verify every labelled decision against
  the concrete history. Match each held receipt to its selected path,
  keep repeated receipts identical and retain the labelled digest and
  checked cuts with the Witness. Selection grants no reservation or handoff.
- Select `delay-prefix@1` only for a manual delay followed by one Boolean
  write. Keep the requested Time and elapsed-clock identity with the result.
  Pass each labelled boundary and its exact frame to `DelayTrace.replay/6`.
  Preserve the final input Time after clock replacement or regression.
  The named samples cannot establish when a scheduler will run.
- For receipt-model paths, supply every concrete event, snapshot and frozen
  time to `ReceiptTrace.replay/6`. Keep the request and its exact path binding
  with the replay. A path match alone establishes no violation or approval.
- Before reusing a completed analysis, pass its result and independently
  selected current Program, scope, request, Profile and Limits to
  `Analysis.verify_completion/6`. A match checks consistency only. Verify
  the producer and current installation separately.
- Kernel proposals and analysis are inert. The consumer owns collection,
  admission, durable originals, policy, clocks, supervision and effects.
- The normative specifications define the entire accepted programme; the
  catalogue separately records the implemented subset and executed evidence.
