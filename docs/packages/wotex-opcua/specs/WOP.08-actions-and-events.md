# WOP.08 — Runtime Actions and Event subscriptions

Version: 0.4.1. Updated: 2026-12-30. Status: implemented.
The Runtime profile and native client support Methods and Events. The
secure open62541 and independent Rust fixtures exercise both. The installed
consumer repeats the interaction cases from the Rust fixture. Each run
qualifies only its recorded inputs and results.

## Scope and ownership

Add an explicit `Wotex.OPCUA.profile(:interactions)` with id
`:opcua_interactions`, scheme `opc.tcp`, operations `:invokeaction`,
`:subscribeevent` and `:unsubscribeevent` and empty media-type list.
Keep [WOP.06](WOP.06-wotex-integration.md) unchanged for `:oneshot`
and `:session`. Keep Browse native. No inferred Method, default upgrade,
new Runtime callback or fallback to DataChange monitoring.

Use the public ConsumedThing calls `invoke_action/4` and
`event_subscription_child_spec/4`. The host chooses Things, approved
routes, service credentials, supervision and policy. Runtime selects the
Form. OPC UA owns mapping, secure Session activation, the native Call,
monitored item, report relay and deletion. An Event describes the server's
observation. It cannot certify a previous Action's effect.

## Inputs and bounds

**WOP08-01.** Add pure `Wotex.OPCUA.Interactions.new(td, routes)` returning
`{:ok, config}` or `{:error, %Wotex.OPCUA.Error{}}`. Require a validated
Thing Description 1.1 and 1–32 unique host routes. Use plain maps with
exact atom keys. Reject forged inputs, duplicates, unknown options and
unresolved variables. Preserve unrelated TD extensions without executing
them or fetching contexts.

Each route has `kind` (`:action` or `:event`), `name` (1–128 UTF-8 bytes),
`href` (resolved absolute URI up to 4,096 bytes) and `namespaces` (map
of up to 32 uint16 indices to unique URI strings of 1–512 bytes). Action
routes also require `object_id`, `inputs` and `outputs`. Use the WOP.03
single percent-encoded `id` and exact configured endpoint. Require an
explicit op for invocation and an explicit pair of start/stop operations
on the same Event Form. Omit `contentType` for this native subset.
Reject ambiguous matching Forms, credentials in URLs or any other query
parameter. Bind each nonzero namespace in the route to a configured URI.
Verify the server's NamespaceArray on each new Session before dispatch.
Refuse missing or changed bindings. Never reuse an earlier Session's index.

One config belongs to one consumer and TD revision. Match the exact
affordance kind, name, operation, preserved Form, resolved href and
profile at each handoff. Runtime requests omit the full Action description.
Resolve the owning Object during construction from the Action's
`uav:componentOf`, a one-element array containing the NodeId matching the
independently configured `object_id`. Never derive it from a browse path
or a caller argument. Use the Form id for the Method. Replace the consumer
and its config together when the TD changes.

**WOP08-02.** Each argument list contains 0–16 ordered pairs of unique
name (1–64 UTF-8 bytes) and exact type (`Boolean`, `Int32`, `UInt32` or
`Double`). Require the corresponding TD object DataSchema to match the
names and scalar kinds. Use native booleans, integers in the named range
and finite binary64 values respectively. Require a string-key input map
with every declared name exactly once and no extras. Absent input or
output schema denotes zero arguments on that side, represented by `nil`.
Reject null elements, arrays, implicit conversions and values outside the
declared bounds. Limit the encoded argument list to 16 KiB per direction.
Use list order on the wire, never map iteration order.

## Requirements and transitions

**WOP08-03.** Reuse the [secure native owner](WOP.07-native-executable.md),
explicit SignAndEncrypt configuration and WOP.06 credential separation.
Reject insecure policies, target mismatch, wrong profile and request
credentials before opening a Session. Keep trust and authentication
material out of routes and results. The host checks current permission
before submission. Use the tighter of the Runtime deadline and 5,000 ms
for startup and Call together. Revalidate time and owner before sending.
Emit a single `:call` with Method, Object and typed input Variants. Check
service, Method and per-argument statuses when supplied and the output
count, order and types. Return the named output map in the Runtime result,
with numeric status metadata. Preserve the request id. Reject malformed
successes. Close the owned Session on every path.

**WOP08-04.** Use the Event Form id as a notifier NodeId in a dedicated
persistent Session. Check SubscribeToEvents on the EventNotifier attribute.
Create one reporting monitored item for that attribute, with an EventFilter
selecting the following namespace-zero BaseEventType fields in order by
Value attribute. Use an empty where clause. No caller expressions.

| Field | Required server type and returned value |
| --- | --- |
| EventId | ByteString, 1–256 bytes, preserved binary |
| EventType, SourceNode | NodeId, checked WOP.03 representation with verified namespace |
| Time | DateTime, preserve the native signed 64-bit tick value |
| Message | LocalizedText, at most 64 locale bytes and 1,024 text bytes, preserve null versus empty |
| Severity | UInt16 from 1 through 1,000 |

Deliver a string-key map with exactly those six names. Validate creation
status, revised limits and every returned select result before publishing a
handle. Reject null required fields, incorrect order or types, failed
clauses and extra fields. Never turn StatusCode placeholders into payload.
Use the separately versioned `events@1` capability for Event monitoring.
It adds a `capability` field to the subscription request and response.
The report uses `events@1` as its event name and includes the zero-based
position and remote subscription id. A successful response may omit
filter results. A supplied result must confirm all six selections. Old
workers must refuse before creating an item. Keep the existing Property
frame decoder and protocol intact.

**WOP08-05.** Start within the tighter of 5,000 ms and the original
deadline. Request 500 ms publishing, Event sampling interval zero,
keepalive count 10, lifetime count 30 and queue size 16 with oldest
discarded. Check revised publishing in 100–1,000 ms, queue in 1–16
and unchanged counts. Apply the smaller local or transport limit.
Cap pending notifications including early arrivals at 16 and 64 KiB
total, with 4 KiB per projected Event. Bind Session generation,
subscription id, item handle, Publish sequence and position in the batch.
Wait for ownership before first delivery. Deliver in server order once
per notification. A skipped sequence, EventQueueOverflowEventType, full
relay or invalid frame signals continuity loss and retires the stream.
Keepalives carry no Event. A new subscription has no synthetic baseline.

**WOP08-06.** Validate the named argument map against the matching input
or output DataSchema on the exact Action. A value must satisfy both the
declared Variant type and the Thing Description. Apply `const`, `enum`,
inclusive and exclusive numeric bounds and `multipleOf` together. A
`oneOf` value must satisfy exactly one branch along with its enclosing
constraints. Apply the same rules to a branch's `type`, `required`
names and declared properties. Keep the four scalar wire types and
the existing exact argument list. Unrelated annotations do not execute.

For a finite Double, apply decimal divisibility to the shortest
round-tripping decimal representation of the value and of the given
step. Use integer arithmetic without a tolerance. For example, `0.3`
fits `0.1` and `0.30000000000000004` does not. This comparison belongs
to the adapter. The Variant still carries a binary64 value.

Reject input that fails these checks with `invalid_arguments` before
Session acquisition. Reject invalid output with `invalid_response`
and unknown effect after the Call, even with a Good status. Do not retry
or expose a partial result. Existing routes with unconstrained operands
and zero-argument Methods keep their behavior.

## Failure and continuation

Before acquisition use structured `unsupported_operation`,
`unsupported_content_type`, `invalid_form_address`, `target_mismatch`
or `invalid_arguments` as applicable. Preserve native status and effect
classification. A missing or malformed response after handing off a Call
has unknown effect. Never retry a Call or silently reconnect a subscription.
On denial, deadline, cancellation, owner or receiver death, reject late
frames. Delete the exact item and subscription and close the Session
within a separate 2,000 ms cleanup allowance. Refuse foreign handles
without touching a live item. A missing deletion acknowledgement leaves
remote deletion unconfirmed. Verify local worker exit independently.

## Entry and acceptance

Freeze TD examples, route and native capability schemas, event and error
vectors in `priv/fixtures/interactions/` before coding. Prove native
support for the selected EventFilter with the pinned SDK and independent
peer. Define separate outcomes for unsupported peer features. Keep an
unexecuted peer case open. Use the existing C and Rust fixture owners.

The Rust peer accepts ordered Int32 operands. It emits two distinct event
ids, with a call serial and a position, and two fixed DateTime tick values.
The fixture preserves zero Event sampling and omits the initial DataChange
placeholder for Event items. A delayed no-argument reply exercises loss
after server entry. Compare the independent entry count and Runtime error
class. The adapter retains the effect classification internally. Runtime
exposes only the redacted cause. Verify both active server items and local
custody ports before and after each termination.

| Case | Requirements | Stimulus and falsifier | Evidence |
| --- | --- | --- | --- |
| WOP08-T1 | 01–03 | Substitute the owner, namespace, op or target. Keep the old profiles selected in a control. Count zero Calls on refusal and no session for locally invalid inputs. | Mapping and Runtime |
| WOP08-T2 | 02–03 | Invoke a noncommutative two-argument Method with reversed input key insertion. Compare server arguments and named output. Exercise zero arguments, integer bounds, wrong types and bad statuses. | Secure peers |
| WOP08-T3 | 03 | Drop the reply after server entry. Require unknown effect, one invocation, no retry and no leaked credentials or process. | Fault peer |
| WOP08-T4 | 04–05 | Trigger two server Events with different ids in one Publish. Compare each field independently. Update a Property separately and require no Event from it. | Secure peers |
| WOP08-T5 | 04–05 | Reject a filter, overflow a queue, skip a sequence, repeat a batch, and send an early or late frame. Assert ordered bounded delivery or explicit loss, never fabricated data. | Native and Runtime |
| WOP08-T6 | 01, 05 | Start two subscriptions. Cancel, lose a receiver and kill an owner separately. Count remaining server items and owned workers. Check replacement and old-handle refusal. | Installed consumer |
| WOP08-T7 | 02–03, 06 | Test exact integer bounds, Boolean constants, decimal steps and overlapping alternatives. Count zero connections on refused input. In the independent server and installed consumer, refuse an in-range Int32 outside the TD limit and a Good output outside its declared limit. Verify server counts and resource cleanup. | Runtime and installed consumer |

## Sources and decisions

The [Thing Description 1.1 Recommendation of 5 December 2023](https://www.w3.org/TR/2023/REC-wot-thing-description11-20231205/#dataschema)
defines the DataSchema terms. This adapter enforces them for its selected
argument objects and scalar fields. It does not interpret arbitrary JSON
Schema extensions.

Use [WOP.02](WOP.02-protocol.md) and its OPC 10000 Parts 4 and 6
revision 1.05.07, [EventFilter section 7.22.3](https://reference.opcfoundation.org/specs/OPC-10000-4/7.22.3)
and [OPC 10101 v1.00 sections 6.2 and 7.1.3](https://reference.opcfoundation.org/specs/OPC-10101/full).
The bounded mapping, native media policy and Event Form selection are
WoTEx profile decisions. Record package, commit, peer locks, native build,
capability version, server traces and results under the
[qualification procedure](../plans/qualification.md).
