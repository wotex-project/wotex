# Paired composition archive consumer profile

Version: 0.1.2. Updated: 2026-12-19. Accepted software acceptance profile.
The [original cohort](../provenance/composition-archive-cohort.md) records
the earlier composition cases.

This profile executes WRO.01 exchange, WRO.02 composition and WRO.04 correspondence through two
fresh independent Mix consumers of the same exact extracted archive cohort.
It implements part of R6 in the owning completion contract. Neither consumer
imports another consumer's modules or shares its private state or policy.

The first consumer uses original-source AST references and a private retained
run to compare finite manual composition traces through the public Compiler and
Kernel. The corpus covers Boolean absolute output, scalar/absent predicate
inputs, staged completion, sequence, parallel, waits/delays, child invocation,
cancellation, clock changes and removed definitions. Reference code belongs to
the acceptance harness and is absent from the producer archive.

The second consumer explicitly starts its own bounded journal owner and applies
public transitions under an independently supplied consumer revision/policy.
Its compare-and-commit checks the exact prior original/busy/edge plus its current
snapshot/time. Race a held receipt and policy/resource revision against a
previously prepared transition: stale commit refuses, retained spend survives,
and no transport occurs. It also exercises whole-provided-set conflict before a
one-group cutoff through public Collection/Arbitration. This instrumented
journal demonstrates consumer ownership; it does not qualify a production
transaction engine, authentication, restart/backup or physical execution.

`bin/check_archive.exs --composition-consumers` builds core, Continuum and
routines archives with WOTEX_PATH_DEPS unset, validates archive contents,
extracts them into a disposable directory, and compiles/tests each fresh
consumer separately in production dependency mode. Each checks loaded BEAM
locations under its own build and passive library application metadata. Report
archive, consumer source and lock digests with the exact toolchain/source cohort.
No repository checkout path can substitute for an extracted dependency.
The optional occurrence-archive lane remains separately selectable; ordinary
composition adoption needs no unreleased calendar producer.

Success is a passing independent-source trace consumer and a passing private
journal/arbitration consumer against that same cohort. Dependency/load errors,
missing/changed vectors, stale commit success, refunded spend, a chosen conflict
winner or disagreement with the AST reference falsify this profile. Full model
projection, additional independent semantic profiles and real consumer-host
fault evidence remain separate completion obligations.

## Basis and exchange

Use the shipped `wro-01.json` vectors and the public libraries from the same
extracted core, Continuum and Routines archives. Reject an unexpected member
or byte difference. Compile and execute each consumer in a separate build
without starting the library applications. Require a clean diagnostic list
and a complete run with no failures, exclusions or skipped cases.

The source consumer checks the five installed interaction contracts and
their required imports. Exercise each quality against fresh, retained and
replayed data, three continuity states and two source epochs. Keep all 72
records distinct through Continuum exchange. Reject missing extension
members, unrepresentable source instants and invalid contributor expiry.
Compare affine conversion against hand-calculated values, including an
inexact degree, voltage versus fraction and integer overflow.

The private journal checks two independently installed Properties on
different Things. Shared resource identity must prevent selection before
the batch limit. Distinct resource identities must allow one group.
An uncertain result during a write keeps the held original through
repeated triggers, resume, duplicate evidence and cancellation. The run can
be cancelled while the individual effect remains unknown. Reject a subsequent
conflicting result and keep the original journal entry.

The basis and manual composition subset requires 17 source and 8 journal cases, each including
the passive dependency check. This acceptance profile covers supplied data
and simulated software receipts. Consumer authority and physical report
qualification remain external.

## Scalar Event and slow Action

Use `test/support/archive/composition_procedure.json` as inert public input to
two separate Mix consumers. It supplies one source, a Profile, three bindings,
a Time, a Snapshot without the compiled active-program digest and a rising
Event Fact. Each consumer independently adds the digest of its compiled
Program and uses the actual Routines archive identity for its compiler basis.
The consumers share no helper for creating events, executing the procedure,
computing expected results or retaining private state.

1. Establish the false Event baseline at elapsed 20 ms. Supply the rising Event
   at 30 ms. The scalar is measured in hundredths of a degree Celsius.
   At 2399 and 2400 require no proposal. At 2401 and 2500 require exactly
   one Action addressed to the supplied position binding, with input 650000
   parts per million and the complete actuator and Thing domains.
2. Keep the 180000 ms run duration, 15000 ms effect deadline and installed
   120000 ms duration distinct. The shorter deadline must still apply.
   An elapsed duration cannot qualify a report.
3. Charge the proposed original once and keep it through handoff. Require
   the complete pending collection to retain the reservation before handoff.
   Local queue, protocol response and correlated report each leave the
   original running. Complete only on the supplied reported match.
4. Refuse an effect when an input clock or source epoch changes, a report
   is replayed, continuity is lost or the sample is invalid or expired.
   At elapsed 15030 ms retain the uncertain handoff and original charge.
   Repeating the expired original produces no second proposal.

The direct consumer checks each point through `Transition.verify/8`. The
journal consumer uses `Collection.evaluate/3`, `Decision.new/3`,
`Arbitration.decide/5` and `Decision.check/4`. Its expectation is computed
from the declared threshold and its own journal. Run all 20 source and
11 journal cases, including dependency identity. The synthetic accepted
receipts establish neither report authenticity nor physical position.
