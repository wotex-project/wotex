---
wotex:
  document_type: specification
  document_version: 1
specification:
  id: WTD.01
  title: Storage-neutral Thing Description Directory contract
  status: accepted
  version: 1.1.1
  target_revision: 2023-12-05
---

# WTD.01: Storage-neutral Thing Description Directory contract

## 1. Purpose

This specification defines the public, storage-neutral values and mechanics for
a W3C Web of Things Thing Description Directory. It covers registration,
retrieval, replacement, JSON Merge Patch, deletion, bounded listing, a listing
query profile, registration expiry, and well-known Introduction.

The target standards are the W3C WoT Discovery Recommendation and Thing
Description 1.1, both published 2023-12-05. Requirement words in this document
apply to this package. W3C requirements are cited separately so package choices
cannot be mistaken for Recommendation text.

## 2. Authority and dependency boundary

The `wotex` core package is the sole authority for:

- Thing Description value construction and validation;
- Thing Description `id` semantics;
- DataSchema, Form, security-scheme, Property, Action, and Event affordances;
- JSON-compatible map conversion;
- extension-term preservation; and
- lossless and canonical serialization.

This package consumes only the public `Wotex.ThingDescription` facade. It does
not inspect or construct core struct fields.

This package owns:

- Discovery registration information;
- directory entry and operation result values;
- operation ordering across authorization, clock, core validation, and the
  repository port;
- optimistic version expectations;
- RFC 7396 JSON Merge Patch orchestration;
- bounded listing and collection-revision continuity;
- explicit expiry evaluation and caller-invoked expiry batches; and
- the value returned by the well-known Introduction surface.

The consumer owns persistence, repository transactions, actor policy,
authentication, scheduling, process supervision, transport routes, HTTP status
mapping, credentials, monitoring, and deployment.

## 3. Non-goals and non-claims

The package does not provide:

- a database, filesystem store, or authoritative in-memory production store;
- an HTTP server or router;
- background expiry scheduling;
- a credential store or policy engine;
- JSONPath, XPath, or SPARQL search;
- listing parameters beyond `limit`, `format`, and the opaque continuation
  cursor: `sort_by` and `sort_order` are explicit non-goals, and the only order
  the package produces or accepts is ascending Unicode code point order by
  identifier;
- a client-visible pagination offset;
- an event stream, event persistence, replay, or transport encoding;
- alternate RDF serializations;
- Thing provisioning or canonical Thing state; or
- W3C certification.

Unsupported query profiles return a typed `unsupported_query_profile` error.
They are never treated as an empty result.

## 4. W3C baseline and implementation choices

| Concern | W3C baseline | Package choice |
|---|---|---|
| Collection | Discovery 7.3.2.1 defines a Things API collection | Transport-neutral `list/3` and `query/3` values |
| Named creation | Discovery 7.3.2.1.1 uses PUT and treats an existing target as an update | `register/4` is an atomic-intent upsert; result is `created` or `replaced` |
| Anonymous creation | Discovery 7.3.2.1.1 uses POST and requires a directory-local identifier | Identifier port supplies an absolute IRI before repository insertion |
| Retrieval | Discovery 7.3.2.1.2 retrieves one Thing Description by identifier | `get/3` returns an enriched entry value |
| Replacement | Discovery 7.3.2.1.3 replaces a complete Thing Description with PUT | `replace/5` requires an existing entry and an optional version precondition |
| Partial update | Discovery 7.3.2.1.3 requires RFC 7396 for PATCH | `patch/5` merge-patches the enriched JSON value, then validates before write |
| Deletion | Discovery 7.3.2.1.4 deletes by identifier | `delete/4` is conditional on the observed or supplied version |
| Listing order | Discovery 7.3.2.1.5 requires ascending Unicode code point order by identifier | Every page is checked for that order |
| Pagination | Discovery 7.3.2.1.5 defines an optional `limit` and a `next` Link header that carries every argument needed to continue | Listing uses bounded keyset pages: an opaque cursor binds the collection revision and the last identifier, and a transport host places it in the `next` link |
| Registration information | Discovery 7.3.1.1 defines `created`, `modified`, `expires`, `ttl`, and `retrieved` | `Registration` assigns the server-owned members and gives `ttl` precedence over a supplied `expires` |
| Expiry | Discovery 7.3.1.2 defines registration expiry and recommends purging expired registrations | Reads reject expired entries; consumer-invoked bounded expiry defaults to purge and may explicitly transition an active entry once into retained expired state |
| Validation | Discovery 7.3.2.1.6 requires validation of submitted Thing Descriptions | Every write must pass the core Thing Description 1.1 validator |
| Introduction | Discovery 6.2 allows `/.well-known/wot` and requires the directory's own Thing Description there when used | `introduction/1` returns that value without entry repository access |
| Events | Discovery 7.3.2.2 optionally defines three lifecycle events over SSE | `Event.from_mutation/2` derives transport-neutral type and data; the consumer owns publication and delivery |
| Search | Discovery 7.3.2.3.1 JSONPath and 7.3.2.3.2 XPath are informative; 7.3.2.3.3 SPARQL is optional | No search profile is implemented |

Section numbers cite the W3C WoT Discovery Recommendation dated 2023-12-05.

The implementation does not own HTTP. A transport host maps values to the exact
Discovery endpoints, methods, media types, Link headers, and Problem Details.

## 5. Public values

### 5.1 Service

`Wotex.Directory.Service` is immutable configuration for one directory
instance:

```elixir
Wotex.Directory.Service.new(
  repository: {RepositoryModule, repository_state},
  authorization: {AuthorizationModule, authorization_state},
  clock: {ClockModule, clock_state},
  identifier: {IdentifierModule, identifier_state},
  introduction: directory_thing_description,
  default_page_limit: 50,
  max_page_limit: 200,
  default_expiry_batch_limit: 100,
  max_expiry_batch_limit: 1_000,
  expiry_strategy: :purge,
  max_patch_depth: 64,
  max_patch_nodes: 100_000,
  thing_description_options: []
)
```

Every dependency is explicit. Construction validates callback availability and
bounds, and returns `{:ok, service}` or a typed error. It performs no I/O.

Bound names use the family limit vocabulary. `max_page_limit`,
`max_expiry_batch_limit`, `max_patch_depth`, and `max_patch_nodes` are package
bounds; `thing_description_options` accepts only the core limits `:max_bytes`,
`:max_depth`, `:max_nodes`, `:max_string_bytes`, and `:max_collection_size` and
forwards them unchanged to the core facade. Every bound must be a positive
integer. An absent bound uses the documented default; an invalid bound is
rejected with `invalid_service` and is never silently replaced by a default.

### 5.2 Request context

`Wotex.Directory.Context` carries:

- an opaque, non-nil `principal` for authorization;
- opaque `authorization` context; and
- opaque `repository` context.

The library assigns no meaning to consumer scope identifiers. A consumer may
bind a repository state to one security boundary or interpret the opaque
context in its adapter.

### 5.3 Registration information

`Wotex.Directory.Registration` represents the Discovery terms:

- `created`: server-assigned `DateTime`;
- `modified`: server-assigned `DateTime`;
- `expires`: optional absolute `DateTime`;
- `ttl`: optional unsigned 32-bit lifetime in seconds; and
- `retrieved`: optional server-assigned retrieval `DateTime` on returned values.

When `ttl` is present, `expires` is calculated as `modified + ttl` and a client
assignment to `expires` is ignored. `created`, `modified`, and `retrieved` are
read-only. Stored entries must have `retrieved: nil`. Keep the fractional
part and precision of `modified` when adding a whole number of seconds.
Reject expiry outside the supported clock range. The last instant
before the deadline remains active. Equality is due.

Registration information is embedded under `registration` only when producing
an enriched Thing Description. That value includes the exact Discovery context
`https://www.w3.org/2022/wot/discovery` without removing existing contexts.

### 5.4 Entry

`Wotex.Directory.Entry` contains:

- `identifier`: the Thing Description identifier;
- `thing_description`: a validated core Thing Description value;
- `registration`: registration information;
- `version`: a positive optimistic-concurrency integer; and
- `state`: `active` or `expired`.

The identifier must equal the core Thing Description `id`. Directory version
and state are package mechanics and are not emitted as W3C terms.

### 5.5 Mutation

`Wotex.Directory.Mutation` identifies the operation outcome:

- operation: `register`, `replace`, `patch`, or `delete`;
- status: `created`, `replaced`, `patched`, or `deleted`; and
- the affected entry value.

The value is transport-neutral. In particular, it does not contain an HTTP
status or route.

### 5.6 Event

`Wotex.Directory.Event.from_mutation/2` projects a successful mutation into
one of the Discovery lifecycle event types:

- a created registration becomes `thing_created`;
- named registration replacement, complete replacement, and patch become
  `thing_updated`; and
- deletion becomes `thing_deleted`.

The default event data is the enriched Thing Description for create and update
events. `payload: :identifier` returns the minimum Partial TD containing only
`id`. Deletion always returns that minimum form. The value deliberately has no
SSE event ID: durable ordering, IDs, replay, filtering, authorization, and
transport encoding belong to the consumer that publishes the optional Events
API.

### 5.7 Query, cursor, and page

`Wotex.Directory.Query` contains:

- profile: `listing`;
- positive `limit`;
- format: `array` or `collection`; and
- an optional opaque `cursor` copied from a preceding page.

The query exposes no offset. Continuation is a keyset over identifiers, so page
validity never depends on offset arithmetic over an active view that time
alone can change.

`Wotex.Directory.Cursor` is that continuation value. Its encoded form is an
opaque string for clients and transport hosts; the package owns the encoding
and hands the repository the decoded value, which binds:

- `collection_revision`: the revision that issued the cursor; and
- `last_identifier`: the last identifier of the page it continues.

`Wotex.Directory.Page` contains ordered `entries`, an optional `next_cursor`,
and a non-empty `collection_revision`. A repository builds it with
`Page.new/1` from `entries`, `collection_revision`, and `more?`; the package
derives `next_cursor` from the revision and the last listed identifier, so a
page that reports more entries is never empty. `Page.next_query/2` carries the
same limit and format forward with that cursor.

Continuation rules:

- a repository selects entries whose identifier is greater than
  `last_identifier`, in ascending Unicode code point order;
- the revision binds the repository mutation generation, which every insert,
  replace, delete, and entry-changing expiry batch advances exactly once;
- a repository that is asked to continue a revision that is no longer current
  returns `collection_changed` and must not page into a different mutation
  generation; and
- membership that changed only because an entry reached absolute expiry does
  not advance the revision. Keyset continuation stays correct across that
  change: the expired entry is absent from the following page.

The package validates every returned page: bounded size, ascending unique
identifier order, activity at the injected time, revision equality with the
supplied cursor, identifiers strictly after the cursor, and the derivation of
`next_cursor`.

### 5.8 Introduction

`Wotex.Directory.Introduction` contains:

- path: `/.well-known/wot`;
- media type: `application/td+json`; and
- the validated Thing Description of the directory itself.

It contains no directory entry and no authorization or repository context.

## 6. Consumer ports

Port state is supplied in `Service` and passed back unchanged. Callbacks must
not depend on application-global configuration.

### 6.1 Repository

```elixir
fetch(state, identifier, repository_context)
insert(state, entry, repository_context)
replace(state, entry, expected_version, repository_context)
delete(state, identifier, expected_version, repository_context)
list(state, query, cursor, active_at, repository_context)
expire_due(state, cutoff, limit, strategy, repository_context)
```

Each callback is one unit of work. The package never wraps two callbacks in one
logical transaction, never retries a callback, and never compensates a
partially applied callback.

Repository requirements:

- `fetch` reads one committed entry. A read that races a concurrent mutation
  may observe either committed value; the package revalidates the entry and
  applies its own version precondition afterwards.
- `insert` is an atomic conditional create. It reports `already_exists` instead
  of overwriting an existing identifier, so two concurrent creators cannot both
  succeed.
- `replace` and `delete` compare `expected_version` and apply the change in one
  atomic step, reporting `conflict` on mismatch and `not_found` on absence.
- `list` observes one committed snapshot for the page it returns, excludes
  entries expired at `active_at`, orders by identifier in ascending Unicode
  code point order, returns no more than `limit` entries, selects only
  identifiers greater than `cursor.last_identifier` when a cursor is supplied,
  and reports `collection_changed` when the cursor's revision is no longer the
  current mutation generation. It never mixes two orderings inside one page.
- `expire_due` selects and changes its bounded batch in one transaction.
  `retain` selects only due active entries, changes each selected entry to
  `expired`, and advances each selected entry's version once. `purge` removes
  due active entries and due entries previously retained as expired.
- Every successful mutation advances the collection revision exactly once,
  independently of the number of affected entries. An expiry batch that changed
  no entry leaves the revision unchanged, and wall-clock expiry alone never
  advances it.
- Adapter errors never cause the library to retry implicitly.
- A consumer that requires a stronger guarantee, such as read-your-writes
  across two operations or an outbox committed with a mutation, owns that
  transaction boundary in its adapter.

### 6.2 Authorization

```elixir
authorize(state, principal, operation, target, authorization_context)
```

The operation is one of `register`, `get`, `replace`, `patch`, `delete`, `list`,
or `expire`. The target is `collection` or `{:entry, identifier}`.

Authorization runs before repository access for the target. Denial returns the
same typed error whether or not an entry exists. Introduction is deliberately
outside this port and returns only the directory's own Thing Description.

### 6.3 Clock

```elixir
now(state)
```

The callback returns `{:ok, DateTime.t()}`. All timestamps and expiry decisions
use this clock. A replacement, patch, or named registration update rejects a
time earlier than the stored `modified` time as `clock_regression`.
Retrieval and listing reject the same regression before assigning
`retrieved`. An incomplete clock result is a `clock_failure`.

`Wotex.Directory.Clock.System` is the one port implementation the package
ships. It is a stateless UTC system clock returning `DateTime.utc_now/0`, and
it is an explicit opt-in default: a consumer selects it by configuring
`clock: {Wotex.Directory.Clock.System, nil}`. Nothing selects it implicitly,
no application configuration can install it, and a consumer that owns time
supplies its own module instead. Because a system clock can be adjusted
backwards, a mutation whose time precedes stored registration history is
rejected as `clock_regression` rather than accepted.

### 6.4 Identifier

```elixir
generate(state)
```

The callback returns an absolute IRI string for an anonymous registration. The
library rejects an empty, relative, or invalid value before repository access.
Collision is reported explicitly; the library does not hide it behind a random
retry count.

## 7. Operation contracts

### 7.1 Register

`register(service, thing_description, context, options \\ [])`:

1. validates the public request shape;
2. authorizes `register` on the collection;
3. validates and normalizes the Thing Description through the core facade;
4. extracts and validates Discovery registration input;
5. obtains the current time from the clock;
6. obtains and inserts an identifier when the Thing Description is anonymous;
7. authorizes a named registration target before any repository fetch;
8. fetches a named identifier to select create or replacement semantics;
9. preserves `created`, assigns `modified`, recalculates relative expiry, and
   advances the version on replacement; and
10. invokes one conditional repository mutation.

The result status is `created` or `replaced`. Registration never creates a
canonical Thing outside the directory.

Steps 8 and 10 are two repository calls, not one transaction. A named
registration that observes no entry and then loses the create race to a
concurrent registration is reported as `conflict`. The package does not retry
it, does not require an upsert callback, and never reports a create as a
replacement. The caller may repeat the identical request; the repeated request
observes the winning entry and takes the deterministic replacement path with
its own version precondition. An adapter must therefore implement `insert` as
an atomic conditional create, the guarantee a unique key already provides in an
ETS table, in SQLite, and in Ecto, rather than as an unconditional write.

### 7.2 Get

`get(service, identifier, context)` authorizes before fetch. Missing entries
return `not_found`. An entry whose state is expired or whose `expires` value is
not later than the injected current time returns `expired`. A successful value
sets only the returned registration's `retrieved` time.

### 7.3 Replace

`replace(service, identifier, thing_description, context, options \\ [])`
requires an existing active entry. The incoming Thing Description identifier
must equal the target. The complete value is core-validated before a conditional
repository replacement. The optional `if_version` precondition is checked both
against the fetched entry and atomically by the repository.

### 7.4 Patch

`patch(service, identifier, merge_patch, context, options \\ [])` requires a
JSON-compatible map. It:

1. authorizes and fetches the active entry;
2. renders its enriched JSON-compatible map;
3. rejects client writes to `registration.created`, `registration.modified`,
   or `registration.retrieved`;
4. applies RFC 7396 recursively within configured depth and node bounds;
5. extracts the resulting registration information;
6. rebuilds and validates the base Thing Description through the core facade;
7. rejects identifier removal or mismatch;
8. assigns server timestamps and relative expiry; and
9. conditionally replaces the observed version.

No repository write occurs if merge, registration, identifier, or core
validation fails.

### 7.5 Delete

`delete(service, identifier, context, options \\ [])` authorizes, fetches, and
conditionally deletes the observed or supplied version. It never deletes a
Thing outside the directory.

### 7.6 List and query

`list(service, context, options \\ [])` builds the supported listing query.
`query(service, query, context)` executes an already constructed query. Both
authorize the collection, read the clock, and invoke one repository list call.

A supplied cursor is decoded before authorization; an undecodable cursor is an
`invalid_request` and reaches no port. The library validates page size, result
count, entry state, identifier order, keyset monotonicity against the supplied
cursor, the derived next cursor, and revision equality. Returned entries receive
one shared `retrieved` timestamp without altering persisted values. Each
repository-defined revision is opaque to the library and remains unchanged
across its page chain. A mutation that advances the revision ends the chain with
`collection_changed`; an entry that reaches expiry between calls is absent from
the following page.

### 7.7 Expire

`expire(service, context, options \\ [])` authorizes `expire`, obtains the clock
time, validates the bounded batch limit and selected strategy, and invokes one
`expire_due` repository operation. It starts no timer, process, or job. The
consumer schedules and supervises calls. Retention transitions a due active
entry once; a later retention batch does not select it again. Purge may remove a
previously retained expired entry. A no-op batch leaves collection revision
unchanged.

### 7.8 Introduction

`introduction(service)` returns the configured Introduction value. It invokes no
authorization, repository, clock, or identifier callback. A transport host may
serve the value at the standardized path.

### 7.9 Repository result checks

Reject malformed query and cursor values before invoking a port.
At the repository boundary, first check the number and order of
entries in a page or expiry batch. Inspect at most the permitted
number of entries and the presence of a further element. Refuse an
improper tail, duplicate or descending identifier before validating
individual Thing Descriptions. Check every admitted entry using the
public core validation contract, including entries a repository built
with `Page.new/1`. For insert and replace the package validates the
entry before writing. Accept only that exact immutable value in the
reply. Numerical equality between different JSON number representations
does not establish identical values. A response timestamp in storage, an incomplete
entry or registration, or a malformed page cannot become a successful
read, expiry result, Mutation or Event. Use `invalid_page` for a
malformed page and `repository_failure` for malformed fetch, write
or expiry replies. An otherwise valid continuation under a different
generation still yields `collection_changed`.

This bound applies after the callback returns. The consumer controls
the cost of constructing a reply, including the repository's own use
of `Page.new/1`. No validation path authorizes a second callback.

## 8. Error contract

Every public failure is `{:error, %Wotex.Directory.Error{}}`. No public
function returns a bare atom or a bare `{:error, atom}` reason. The value has
the family error shape:

- `code`: the stable failure code below;
- `phase`: the stage that refused the request;
- `path`: a JSON Pointer rooted at `/` into the submitted document, or `nil`
  when no submitted member is at fault;
- `message`: the deterministic message for `code`; and
- `details`: a map that always carries the directory `operation` and carries
  `identifier` when one entry is concerned.

`code`, `phase`, and `message` are enforced keys. The directory `operation` is
one of `service`, `register`, `get`, `replace`, `patch`, `delete`, `event`,
`list`, `expire`, or `introduction`.

The stable `phase` set is:

| Phase | Meaning |
|---|---|
| `configuration` | Service or Introduction construction |
| `validation` | Public request, context, registration, or Thing Description admission |
| `authorization` | Authorization port denial or failure |
| `clock` | Clock port failure or registration-history regression |
| `identifier` | Identifier port failure or invalid generated IRI |
| `repository` | Repository port failure, absence, or version conflict |
| `listing` | Query, cursor, page, and collection-revision admission |
| `patch` | Bounded RFC 7396 merge-patch admission |
| `expiry` | Activity evaluation against the injected clock |

The stable `code` set is:

| Code | Meaning |
|---|---|
| `invalid_service` | A required port, callback, bound, or Introduction value is invalid |
| `invalid_context` | Principal or context value is invalid |
| `invalid_request` | Identifier, options, registration input, patch, or query is invalid |
| `invalid_thing_description` | Core Thing Description validation failed |
| `identifier_mismatch` | Target and Thing Description identifiers differ |
| `not_found` | Repository reports no entry |
| `expired` | Entry is not active at the injected clock time |
| `forbidden` | Authorization denied without existence disclosure |
| `conflict` | Insert collision or optimistic version conflict |
| `collection_changed` | A later page cannot honor the requested mutation generation or active-membership snapshot |
| `unsupported_query_profile` | Query asks for an unimplemented profile |
| `invalid_page` | Repository returned an invalid page contract |
| `authorization_failure` | Authorization adapter failed rather than denied |
| `repository_failure` | Repository adapter returned an unknown failure or an invalid result |
| `clock_failure` | Clock adapter failed or returned an invalid value |
| `clock_regression` | Mutation or retrieval time precedes stored registration history |
| `identifier_failure` | Identifier adapter failed or returned an invalid IRI |

Messages are deterministic and exclude Thing Description bodies, principals,
port states, credentials, and unknown adapter terms. `path` names a member
position and never carries a member value. `details` carries only package
vocabulary: the directory operation, an entry identifier, an expected version,
a rejected configuration field, or a structural merge-patch `reason`. HTTP
consumers map these codes to Problem Details without changing library
behavior.

`Wotex.Directory.MergePatch.apply/3` is public and therefore also returns this
value. Its refusals use `invalid_request` in phase `patch`, the JSON Pointer of
the offending patch member, and a `reason` detail of `invalid_json_value`,
`max_depth_exceeded`, or `max_nodes_exceeded`.

## 9. Security invariants

- No entry repository access precedes authorization for that target.
- Introduction cannot enumerate or retrieve entries.
- Thing Description bodies and principals do not appear in error messages.
- Invalid or identifier-mismatched Thing Descriptions never reach a write port.
- Patch work is bounded by depth and node count before persistence.
- List and expiry work is bounded by consumer-configured maxima.
- Optimistic versions prevent silent lost updates across independent callers.
- Retained expiry is a one-way active-to-expired transition and cannot create
  unbounded version or revision churn on repeated sweeps.
- The library stores security-scheme declarations as part of the Thing
  Description value but never accepts or resolves credentials.
- Loading the package performs no I/O and starts no process.

## 10. Compatibility

The 0.x line may change public types only with a specification, tests, and a
minor version change. Once 1.0 is released:

- adding optional struct fields or error detail keys is backward-compatible;
- adding a required port callback, changing callback result shapes, removing an
  error code, or changing operation ordering is breaking;
- supporting a new query profile requires a separate specification and is not a
  patch release; and
- a new W3C target revision requires explicit vectors and a compatibility
  decision rather than silent reinterpretation.

Version 1.1.1 corrects relative expiry and validates repository replies
within the existing limits. Public signatures, port order, cursor bytes
and error vocabulary stay the same. A whole-second expiry previously
derived from a fractional `modified` value may be too early. Consumers
with persisted relative registrations must reconcile those values
against the original `modified` and `ttl` under their storage policy
before upgrading. The library never rewrites storage during a read or
reactivates an expired record.

## 11. Acceptance evidence

| Requirement | Executable evidence |
|---|---|
| No application callback or load-time process | application contract test |
| Consumer ports and callback validation | service tests |
| Named and anonymous registration | directory registration tests |
| Lost named-registration create race | registration race test |
| Update semantics and optimistic conflict | replacement and conflict tests |
| Retrieval and `retrieved` metadata | retrieval tests |
| RFC 7396 plus validation-before-write | merge patch and patch tests |
| Stable deletion semantics | deletion tests |
| Bounded, ordered, cursor-bound listing | query, cursor, page, mutation-change, and expiry-drift tests |
| Fractional TTL, clock regression on reads, stored response metadata, malformed and oversized batches | `test/wotex/directory/batch_validation_test.exs` and `test/wotex/directory/registration_test.exs` |
| Explicit unsupported search | query-profile test |
| Relative, absolute, retained, purged, and no-op expiry | registration and expiry tests |
| Introduction isolation | Introduction test |
| Deterministic redacted errors | error tests |
| Six repository callbacks across independent test consumers | reusable repository contract suite; see the [repository port evidence contract](../plans/repository-port-evidence.md) |
| Context separation, atomic callback contention, and revision transitions | the same suite against separate Agent maps and an ETS compare-and-swap implementation |
| Public-operation interleavings, interrupted callers, and commit acknowledgement loss | reusable public-operation contract suite against both test consumers; see the [repository port evidence contract](../plans/repository-port-evidence.md#public-operation-interleaving-evidence) |
| Resumed listing across committed mutations and expiry-only drift | public-operation mutation matrix, multi-page expiry, empty continuation, and held page-snapshot scenarios |
| Public archive contents and archive-only consumption | `mix package`: exact archives, locked isolated compilation, no application callback, public repository contract and positive/negative operation sequence |
| Independent reference-consumer operations and explicit authority | five reference scenarios plus the repository and interleaving suites against both consumer implementations using the same exact archives; see the [repository port evidence contract](../plans/repository-port-evidence.md#independent-reference-consumer-evidence) |
| Clause coverage, public compatibility and release-evidence inputs | [claim and compatibility matrix](../plans/claim-compatibility-matrix.md); behavioral compatibility tests in source and archive; explicit release-evidence manifest with source, runtime, lock and artifact digests |
| Public package bytes and excluded local state | [package-exclusion acceptance](../plans/repository-port-evidence.md#package-exclusion-acceptance): one build in an external sentinel-bearing mirror, exact member hashes, absent sentinel paths/content, then consumption of that archive |

## 12. Primary sources

- W3C WoT Discovery Recommendation, 2023-12-05:
  <https://www.w3.org/TR/2023/REC-wot-discovery-20231205/>
- W3C WoT Thing Description 1.1 Recommendation, 2023-12-05:
  <https://www.w3.org/TR/2023/REC-wot-thing-description11-20231205/>
- RFC 7396, JSON Merge Patch: <https://www.rfc-editor.org/rfc/rfc7396>
- RFC 3339, date and time on the Internet:
  <https://www.rfc-editor.org/rfc/rfc3339>
- RFC 8288, Web Linking: <https://www.rfc-editor.org/rfc/rfc8288>

Retrieval and interpretation details are recorded in
`docs/packages/wotex-directory/provenance/w3c-sources.md`.
