# WRT.06: Bounded, inert codec profile

Specification `WRT.06@1.5.1`. Package owner: `wotex_runtime`.
Contract: accepted optional specification; implementation status: `implemented`.
[Installed results](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-runtime/provenance/portable-implementation-2026-12.md#bounded-codecs)
identify the tested profiles and their limits.
This optional profile defines deterministic decoding of explicit bytes and
metadata into inert typed values. It is not a transport, device enrollment,
Property truth or Action authorization interface. Numerical budgets are
engineering ceilings to be qualified, not measured performance claims.

## C01 — Contract and capability boundary

A registered codec contract has an exact id/version/digest, input byte grammar,
closed metadata/configuration grammars, output value schema, success/refusal vectors,
and supported input-format revisions. The contract is local immutable data.
The generic profile does not define device-specific decoding. A binding MUST
reject an unregistered codec or mismatched schema/contract digest before decode.
Protocol owners define their projections through public documented APIs.

WRT.04 descriptors for this profile have `kind: codec`, API id `wotex.codec`
and API version `1.0.0`; `support` and `permissions` are empty; state is
`stateless`, `none`, `message_boundary`, `null`. The BEAM binding is
`beam-codec` version `1.0.0` with null artifact/entrypoint. The process binding
is `process-codec` version `1.0.0` with an admitted native executable artifact.
Native packaging remains target-specific; semantic portability is not binary
portability. An unknown binding, including `wasm-codec`, is refused.

Inputs are only bytes, validated metadata and non-secret admitted configuration.
Configuration is a flat object under the metadata grammar and limits below;
the registered codec contract binds the descriptor's configuration-schema
id/digest. Configuration identity is SHA-256 over its RFC 8785 JCS bytes.
BEAM receives that exact object; process codecs receive it once in `hello`.
No socket, process registry, executable path, clock, random source, credential,
store handle or device reference is passed into decoding. Implementations MUST
not perform I/O, fetch schemas, update durable state or grant authority. A
trusted BEAM callback is not technically sandboxed; it is accepted only under
the explicit trusted-code model. Untrusted native code requires a separately
specified and evidenced enforcement profile denying network/device/store and
ambient filesystem access; v1 does not supply such a sandbox.

The public target API below defines decoding, values and return shapes now.
The process grammar is also specified now; independent implementations must
prove they follow it. WoTEx is unreleased. Interface design does not wait for
post-release compatibility analysis or certification.

## Generic reader allocation

WPF.01–02 consume this public typed-value algebra without making
a device/sensor catalogue part of Runtime. The existing C02/C03 representation
and limits remain authoritative; reading a larger profile never widens a codec
call. Unrepresented floats, nonlinear math or required schema operations need
an explicit owning projection contract before code, not silent coercion. Stream
payload delivery under WST is separately bounded; bulk media/waveforms cannot
bypass this codec profile's byte/node budgets. Ordinary profile parsing and
protocol streaming require no DSP, decoder or surveillance engine by default.

## Generic JSON value decoding

The owned [exact JSON decoder](WRT.06-json-values-v1.md) specifies
`Wotex.Runtime.Codec.JSON.decode/1` and its `Decoder.decode/3` implementation.
It maps bounded RFC 8259 bytes into this unchanged C02 algebra without native
floats, refuses duplicate decoded keys and requires empty metadata/configuration.
It owns no transport, source freshness, registration or consumer semantics.

## Public target API

`Wotex.Runtime.Codec.decode/5` takes a WRT.04 Plan, input binary, metadata map,
WRT.01 Context, and explicit executor `{module, config}`. It returns
`{:ok, %Wotex.Runtime.Codec.Result{}}` or
`{:error, %Wotex.Runtime.Implementation.Error{}}`. The module is an explicitly
supplied trusted consumer atom, never resolved from descriptor text. Admission
checks and Call construction occur before one executor callback. The facade
revalidates the node and all result identities before returning success.
Malformed returns become `protocol_fault`; raised/exited/thrown callbacks become
`codec_unavailable` without foreign text. It never silently retries or starts
a native instance. Executor configuration references an explicitly owned host
or trusted decoder; it contains no reusable credentials.

`Wotex.Runtime.Codec.validate_request/3` takes the executor's input bytes,
metadata and Call, in that order. It returns `:ok` or
`{:error, %Wotex.Runtime.Implementation.Error{}}`. The pure check revalidates
the Call first, then the input binary and then flat metadata under C03.
Input and metadata failures return `invalid_input` and `invalid_metadata`
respectively at admission. A malformed Call with a missing field still fails
when its map has the expected cardinality.

Executors MUST validate those arguments on the submitting side before
sending data to a worker or process owner. A direct BEAM callback now uses
the same input and metadata errors as the facade, before checking consumer
configuration. No validation success establishes capacity, current permission,
readiness, generation ownership or timeliness. At dispatch and on reply the
executor still checks its own Plan, admission and budget.

The executor may omit either or both optional identity fields on an
`Implementation.Error`. When present, `descriptor_sha256` and `instance_key`
MUST match the admitted Call, including the consumer scope and generation.
A malformed error returns `protocol_fault` in the decode phase. A well-formed
error with a foreign identity returns `correlation_failed` in the output
phase, dropping the supplied details. The facade never retries.

The `Wotex.Runtime.Codec.Executor` behaviour has exactly `decode/4`:
`(input_binary, metadata_map, Call, consumer_config)` ->
`{:ok, Result} | {:error, Implementation.Error}`. It owns deadline observation,
current-admission revalidation, worker/host custody and C04 process exchange.
The pure decoder never receives those execution inputs. The
`Wotex.Runtime.Codec.Decoder` behaviour has exactly `decode/3`:
`(input_binary, metadata_map, configuration_map)` ->
`{:ok, node_map} | {:error, code}`; code is one of C04's four deterministic
codec refusals. This callback performs no effects under C01.

`Wotex.Runtime.Codec.Call.new/2` takes Plan and Context and returns a tagged
validated Call or Implementation.Error. Call has exactly `plan`, `context`.
The Plan's registration must have a non-null matching codec-contract reference,
and its descriptor must name the exact C01 API/binding tuple. Missing or wrong
registration/schema/contract is refused before any executor callback.

`Wotex.Runtime.Codec.Result.new/2` takes node map and validated Call and returns
a tagged Result or Implementation.Error. Result has exactly `value`,
`descriptor_sha256`, `deployment`, `contract_id`, `contract_sha256`,
`configuration_sha256`, `binding`, `instance_key`, `request_id`. Identity comes
from Call/Plan and the registration, never decoder output. Context contributes
request identity, not credentials. Foreign substituted fields fail correlation.

`Wotex.Runtime.Codec.Value.validate/1` returns `{:ok, node_map}` or a structured
error under C02/C03. `Value.encode/1` returns `{:ok, jcs_binary}` or that error
after validation and encoded-size admission. Both are pure and bounded; every
constructor revalidates forged structs. These are specified signatures and
layouts for implementation, not claims that exports already exist.

### Trusted BEAM executor

`Wotex.Runtime.Codec.Beam` implements `Codec.Executor.decode/4`. Its explicit
consumer configuration is a closed atom-keyed map with exactly `decoder`,
`contract`, `task_supervisor`, `current_inputs`, `now`. Decoder is the installed
trusted module implementing `Codec.Decoder`; contract is the exact registration
codec-contract reference. The consumer qualifies that module against that
immutable contract. Runtime does not load code from descriptor text or prove
module bytes from a reference. A mismatch is `schema_mismatch`.

Task_supervisor is an already running, local consumer-owned Task.Supervisor pid.
A remote supervisor is refused before worker startup; distribution loss cannot
prove remote task termination.
The consumer provisions one per instance with `max_children: 1`; this gives
atomic one-active/zero-queued admission. A second call returns `overloaded`.
Decoder tasks are temporary. The supervisor is never shared between instance keys.
Current_inputs is a zero-arity consumer callback returning current WRT.04
Inputs; now is a zero-arity consumer clock returning an integer monotonic
millisecond reading or a valid DateTime matching Context's deadline. With a
null deadline either clock kind is accepted. The executor revalidates current
admission before worker start and before accepting output. Clock mismatch or
backwards movement refuses execution; equality at the original deadline or
effective decode budget is expired. The budget is the minimum of remaining
Context time, 1,000 milliseconds and admitted request_ms.

Start charging the request ceiling on the VM monotonic clock before
the first consumer clock callback. At that sample intersect the ceiling
with the remaining Context time, then read current inputs. This charges
the first wait once even if the consumer clock advanced. Check the
absolute VM deadline after each initial callback and refuse expired work
with `deadline_exceeded` before submitting startup. Consumer callbacks
must return promptly. The caller cannot interrupt a blocked callback.

The worker checks the original VM timer after current-input and clock
callbacks, immediately before entering the decoder. A paused caller and
stationary supplied clock cannot renew that timer. The output sample
must be at least the worker entry sample, even if both are later than
the caller's initial sample. Preserve backwards DateTime movement down
to one microsecond. Refuse a regression with `deadline_exceeded` for
a value or a deterministic refusal. Equal successive readings are valid
while both the budget and the absolute deadline remain unexpired.

The executor starts one temporary task under that explicitly supplied
supervisor, passing only decoder module, bytes, metadata and admitted
configuration to the decoder. An ephemeral custodian monitors the caller before
task creation, attaches before decoding and kills the worker on owner loss.
Worker termination also closes that custodian. One VM timer MUST start before
submitting supervised startup and remain charged through output admission;
startup MUST NOT renew the decode wait. Supervised startup MUST run outside the
waiting caller/custodian so a stalled Task.Supervisor cannot block their deadline
or owner-loss handling. The worker MUST attach before decoding and revalidate
current admission and the original clock/budget immediately before decoder entry.
Owner death or timeout kills the task. The custodian MUST confirm termination of
both the startup actor and known worker before reporting confirmed cleanup.
A pending supervisor start is not proof that no child can be created. If it
cannot settle within the effective cleanup budget, cleanup is unconfirmed;
the startup actor is terminated and a subsequently created task MUST NOT enter
the decoder. Cleanup uses the minimum of 1,000 milliseconds and the admitted
`shutdown_ms`, including zero, without renewal. Only confirmed cleanup permits a
normal deadline/owner-loss failure; otherwise return `cleanup_unconfirmed`.
No VM or descendant isolation is claimed for trusted BEAM code. Tasks catch decoder exceptions, exits and throws before
they can become raw task crash diagnostics. Decoder failures use the four
deterministic refusal codes; malformed returns are `protocol_fault`. No retry
or fallback follows worker loss. Loading Beam starts neither supervisor nor
worker; decode is the explicit start boundary. The
[task custody record](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-runtime/provenance/codec-task-custody-2026-10.md) binds the local
startup/deadline/cleanup evidence and remaining qualification limits.

## C02 — Values and determinism

The output is one node in this closed recursive algebra. Objects have exactly
the listed keys. JSON numeric values are used only for bounded protocol counters
and decimal exponent; codec integers use canonical decimal strings.

| Node | Exact JSON shape and value grammar |
|---|---|
| Null | `{"type":"null"}` |
| Boolean | `{"type":"boolean","value":true}` or false |
| Text | `{"type":"text","value":"..."}`; valid UTF-8, no normalization |
| Bytes | `{"type":"bytes","base64":"..."}`; canonical Base64 |
| Signed integer | `{"type":"sint","value":"-12"}`; signed 64-bit, no plus, leading zeros or negative zero |
| Unsigned integer | `{"type":"uint","value":"12"}`; unsigned 64-bit, no leading zeros |
| Decimal | `{"type":"decimal","coefficient":"123","exponent":-2}`; coefficient canonical signed 64-bit string, no nonzero trailing decimal zero; exponent integer `-32768..32767`; zero is coefficient `"0"`, exponent 0 |
| List | `{"type":"list","items":[node,...]}`; order is meaningful |
| Object | `{"type":"object","entries":[{"key":"...","value":node},...]}`; keys unique, 1–128 UTF-8 bytes, ascending unsigned UTF-8 byte order |

Signed zero, NaN, infinity, ambiguous binary-float-to-decimal conversion and
values outside this algebra are refused `unsupported_value`. A protocol that
needs those values must explicitly define another versioned projection; generic
hosts do not guess, truncate or coerce. Decimal represents coefficient times
ten to exponent. Units and missingness come from the registered output schema;
null, absence, zero and empty bytes remain distinct. Consumers choose any
conversion into domain values or tensors under the owning schema.

For identical bytes, metadata, admitted configuration and contract revision,
decoding MUST return the same typed tree or same codec refusal code, independent
of clock, machine endian order, concurrency or invocation history. Scheduling
timeout, overload and process loss are host failures, not deterministic decode
refusals. No binary-float tolerance is implicit. Comparison uses the node's
RFC 8785 JCS bytes; object entries are already sorted by the rule above.
Implementation and request identity are compared separately from value bytes.

## C03 — Admission limits

| Resource | Maximum |
|---|---:|
| Decoded input bytes | 65,536 |
| Canonical metadata or configuration JSON bytes / fields, each | 4,096 / 16 |
| Metadata/configuration nesting | One flat object; each value string, boolean, null or signed safe JSON integer in `-9007199254740991..9007199254740991` |
| Metadata/configuration key / string-value UTF-8 bytes | 128 / 256 |
| Output JCS JSON bytes | 65,536 |
| Output node nesting / typed nodes | 8 / 1,024 |
| Items or entries in one typed collection | 256 |
| Text/bytes decoded size | 4,096 |
| Full wire JSON collection nesting / total JSON nodes | 24 / 4,096 |
| Full frame including LF | 131,072 bytes |
| Concurrent / queued decode requests per instance | 1 / 0 |
| Startup / decode / cleanup budgets | 5,000 / 1,000 / 1,000 milliseconds |
| Retained stdout queue / raw stderr | 262,144 / 4,096 bytes |
| Process memory under the declared enforcement profile | 67,108,864 bytes |

The effective limit is the minimum of these ceilings, descriptor limits and
consumer policy. Runtime admission validates byte lengths and flat metadata
before calling a codec. The decoder validates input structure before producing
output. The host revalidates output schema/algebra/size even when a trusted
callback returns a forged node. Parsing/encoding must stop before over-bound
allocation. Output typed-node depth starts at 1 for the root and increases at
each child node; full wire depth counts each JSON object/array starting at 1.

Use canonical RFC 4648 Base64 with standard alphabet, required final padding
and zero pad bits; whitespace and URL-safe variants fail. Maximum encoded
input length is 87,384 ASCII bytes, checked before decoded allocation.
Zero-length input is admitted by the generic profile; the codec contract may
refuse it. Process limits include its descendants. Unavailable required memory
or cleanup enforcement fails admission; a BEAM binding cannot advertise the
per-process memory ceiling as isolated VM enforcement. It must declare that
limitation in its trusted profile and refuse policy requiring hard isolation.

Budgets include framing, dispatch, decoding and output admission. The host
owns the local deadline, with equality expired. BEAM decoding runs in an
explicit consumer-owned bounded callback worker when cancellation is required;
WRT.01 synchronous transport calls remain in their caller. Workers receive no
transport credentials. No hidden startup or shared worker pool is introduced.

## C04 — Process framing and handshake

### Pure wire API

`Wotex.Runtime.Codec.Wire` owns the bounded C04 frame grammar and incremental
framing, without starting a process or managing a handshake. Protocol bindings
may call these public APIs; they still own direction, ready state, sequence and
request correlation, current admission, deadlines and native custody.

`Wire.validate/1` takes a frame map and returns `{:ok, frame_map}` or
`{:error, Implementation.Error}`. `Wire.encode/1` validates that map and returns
its JCS bytes followed by exactly one LF. `Wire.decode/1` takes one complete
LF-terminated binary and returns a validated frame or error. `hello`
configuration must match its declared JCS SHA-256; this is consistency checking,
not integrity or schema qualification. No module or process is resolved from
a wire field. Failures use fixed `protocol_fault`, phase `decode`, empty details.

`Wire.encode/2` accepts a validated frame shape and a byte ceiling in
`1..131072`. It validates the frame again and applies the ceiling to the
entire encoded line. Invalid ceilings and oversized frames fail with the
same protocol error as `encode/1`.

`Wire.encode_request(input, metadata, call, sequence, budget_ms)` returns
`{:ok, bytes}` for the canonical v1 decode line or a structured error. It
runs `Codec.validate_request/3`, requires the process-codec binding and
uses the Call's request id. The binding supplies the next positive safe
sequence and remaining positive time in whole milliseconds, no greater
than either 1,000 or the admitted request limit. The encoder reserves
`4 * ceil(input_length / 3)` bytes and the LF before encoding the empty
Base64 envelope. If the canonical envelope with escaped fields does not
fit the remaining frame budget, it MUST refuse before expanding the input.
This also holds for a consumer policy tighter than the descriptor.

Preserve errors from request validation. A BEAM Call returns
`incompatible_binding`, and an invalid sequence, budget or oversized
request returns `invalid_input` at admission. Errors contain no input,
metadata or request id. The host checks expiry and sequence exhaustion
separately. Local encoding neither consumes a sequence nor writes bytes.

`Wire.new/1` takes a closed atom-keyed map with exactly `frame_bytes` in
`1..131072` and `queue_bytes` in `1..262144`. It returns
`{:ok, %Wire{buffer: <<>>, frame_bytes: limit, queue_bytes: limit}}` or
`invalid_configuration` at admission. `Wire.feed/2` takes this value and a
binary chunk, returning `{:ok, [frame_map], new_wire}` or a fixed protocol error.
It supports fragmented UTF-8 and multiple complete frames in one chunk. It
checks buffer-plus-chunk against queue_bytes before concatenation, checks each
frame including LF against frame_bytes before parsing, and retains only the
last partial frame. Its retained binary must not pin the consumed prefix
or a larger backing allocation. A partial frame must leave room for its
required LF within both the frame and queue limits.
Every call revalidates forged state, including no complete frame in the buffer.
Inspection omits the buffered bytes. After an error the binding terminates the
instance rather than resuming the parser or resynchronizing foreign output.

`Wire.feed_one/2` takes the same arguments and returns the same shapes as
`feed/2` with at most one frame. Use it when awaiting exactly one ready
frame or reply. It checks the combined size against both ceilings before
concatenation and rejects any byte after the first LF, including a partial
second message, before decoding a second frame.

These pure functions establish syntax and static limits. Their success cannot establish
ready state, a timely reply, a valid generation or process resource enforcement.

### Wire grammar

The process uses stdin/stdout UTF-8 JSON lines, one object per LF-terminated
frame, no CRLF, BOM or blank line. No literal CR/LF appears inside the JSON
body; string content may use JSON escapes. Whitespace other than CR/LF is
allowed within JSON. Reject duplicate keys at every level, extra fields,
invalid Unicode, trailing bytes and floats. All protocol integers are safe
JSON integers whose tokens have no fraction or exponent. Partial reads and
coalesced frames must be supported with the same allocation limits.
Stdout is protocol-only; stderr is counted, discarded
and never rendered or exposed in errors. Excess output terminates the child.

All frames include `v: 1` and a `type` below, with exactly the specified keys.
Host instance id/generation follow WRT.05. Descriptor and contract hashes are
full lowercase SHA-256. Contract id is a WRT.04 contract token.

| Direction / type | Exact keys beyond `v`, `type` | Meaning |
|---|---|---|
| Host `hello` | `instance_id`, `generation`, `descriptor_sha256`, `contract_id`, `contract_sha256`, `decode_ms`, `configuration`, `configuration_sha256` | Send once after verified explicit spawn; `decode_ms` is effective maximum `1..1000`; configuration is the validated flat object |
| Child `ready` | Same keys as hello except `configuration` | Exact echo of registered identity/budget/configuration hash; not an integrity proof |
| Host `decode` | `seq`, `request_id`, `budget_ms`, `bytes`, `metadata` | `seq` starts at 1 and increments without reuse; request id 1–256 UTF-8 bytes; budget `1..decode_ms`; bytes has exactly `type: bytes`, `base64` |
| Child `result` | `seq`, `request_id`, `value` | One validated C02 node; correlated to the sole pending request |
| Child `refusal` | `seq`, `request_id`, `code` | One deterministic codec refusal: `invalid_input`, `unsupported_format`, `unsupported_value`, `output_limit` |
| Host `stop` | No extra keys | Cease operation and exit normally after closing resources |

`ready` must arrive within startup budget and before any decode. The child
MUST validate configuration schema/hash before decoding input;
invalid configuration fails startup with no ready frame. Protocol
negotiation MUST NOT downgrade an unsupported version. Wrong/missing/duplicate ready,
any early child result, unsolicited frame, duplicate reply, mismatched sequence
or request id is `protocol_fault`; terminate the instance. Host decode before
ready is `instance_not_ready`. A second concurrent call returns `overloaded`
without sending any frame. Sequence exhaustion retires the instance before
another request; no wrap is permitted.

The process lifetime itself fences generation: no result from an old Port can
be accepted through a new owner. On cancellation/timeout, terminate this
stateless generation and confirm descendant cleanup within budget; v1 has no
cancel frame, no late-reply cache and no implicit restart. A result arriving
after the local deadline is never successful. EOF before ready is
`startup_failed`; EOF while pending is `codec_unavailable`. On stop, accept no
new output; signal/escalate/reap under custody if the process does not exit.

For example, decode input byte `0x01` uses `{"type":"bytes","base64":"AQ=="}`.
A contract that interprets that byte as unsigned integer returns
`{"type":"uint","value":"1"}`. The generic host does not assume this
mapping; it is a required vector only if the registered contract declares it.
`AR==` is rejected for nonzero pad bits even though permissive Base64 decoders
may produce the same byte. A `uint` value of `"18446744073709551615"` is
admitted; `"18446744073709551616"` is refused, with no floating conversion.

## C05 — Results, errors and provenance

Success returns the validated node and non-secret identity: descriptor,
deployment/build/payload where applicable, codec contract/configuration
identity, binding version, instance/generation and caller request id.
Consumers decide whether to retain sensitive input/output; generic telemetry
contains lengths and fixed outcomes only. Raw bytes, metadata values, output,
stderr and exception messages MUST NOT appear in public errors or telemetry.

Host error codes are `invalid_input`, `unsupported_format`,
`unsupported_value`, `output_limit`, `invalid_metadata`, `schema_mismatch`,
`deadline_exceeded`, `overloaded`, `protocol_fault`, `codec_unavailable`,
`startup_failed` and `cleanup_unconfirmed`, plus WRT.04/05 refusals. Phases are
`admission`, `startup`, `decode`, `output` and `cleanup`. Codec refusals are
permanent for identical inputs; availability/budget failures are separately
classified and never silently retried. A refused codec does not fall back to
same-VM evaluation or a different decoder.

## C06 — Acceptance and future bindings

Trace both the calling process and the actual supervised decoder.
Include a positive control so the absence of an event is meaningful.
Exercise a successful value, a malformed result and an exception.
A marker in the input, metadata and configuration may reach the caller
as decoded data. It MUST NOT appear in inspection output, public errors
or Telemetry events. Compare the retained request, instance, descriptor,
configuration and contract identities separately.

The public algebra, Call/Result constructors, executor facade and trusted BEAM
executor are implemented. `test/wotex/runtime/codec_test.exs` checks canonical
values, bounds, pre-callback refusal, identity substitution and redaction.
`test/wotex/runtime/codec_beam_test.exs` exercises actual supervised workers,
owner death, timeout cleanup, overload and current-policy/late-reply refusal.
`Wire` implements the pure C04 grammar and incremental framing.
`test/wotex/runtime/codec_wire_test.exs` checks the repository-authored corpus
in `test/support/codec_wire_vectors.json`, malformed frames, UTF-8 fragmentation,
coalescing, backing binary storage, pre-expansion refusal, single responses
and exact size/depth/node limits. The isolated package consumer also
exercises this public seam.

The [installed Modbus comparison](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-modbus/provenance/installed-register-2026-12.md)
exercised the WMB.09 projection through a live handshake and exchange
with independent C++ and Rust decoders on Linux AArch64. Both used
enforced process and address-space limits. Each agreed with the
trusted BEAM decoder on all 1,792 calls per archive set. The result
leaves consumer cost acceptance and other targets open.

The generic `JSON` decoder is implemented under its owned specification.
`test/wotex/runtime/codec_json_test.exs` compares complete values/canonical bytes
against 57 independently generated literal JSON vectors, checks exact/one-over
bounds and exercises the ordinary registered BEAM path. The archive test in
`test/support/installed_codec.exs` registers the hash of the frozen vector
file as a local test contract. It checks every canonical value and refusal
on two supervised instances. At 65,537 input bytes the facade must refuse
before calling the executor, even though a direct call to the pure JSON
decoder has a different size refusal. This evidence covers a trusted local
decoder. Network publishers and independent native owners need separate
qualification.

Required evidence, stored under the package's `priv/` or `test/support/`:

| Requirement | Cases |
|---|---|
| C01 | Data-only mapping control versus codec; no I/O/credential APIs supplied; registration/schema mismatch; passive load and explicit worker/child start |
| C02 | Every node, 64-bit extrema, normalized decimals, missing/null/empty distinctions, Unicode byte ordering, repeated/cross-instance deterministic output; reject NaN/overflow/coercion |
| C03 | Equality and one-over cases for every size/depth/count/budget; expansion before allocation; wrong metadata; forged output; actual process-memory enforcement |
| C04 | Independent host and child implementations; fragmented/coalesced frames; malformed UTF-8, duplicate/extra keys, Base64 pad bits, wrong handshake, unsolicited/duplicate/late response; kill during partial write; sequence exhaustion |
| C05 | Secret canaries in input, output, configuration and stderr absent from public errors, inspection and telemetry; implementation identity retained |
| Lifecycle | Owner death, hung decoder, saturated output, escaped descendants, timeout cleanup, two simultaneous instances and stateless generation switch |

A future WASM or other portable binding must pin runtime release/digest,
artifact/ABI format, import allowlist, memory/fuel/interruption accounting,
compile-cache identity, native dependency closure and deterministic value rules.
It must pass the same codec success/refusal vectors plus denied-import and
runtime fault vectors. Benchmarking and physical target qualification occur
only in explicitly invoked lanes. A successful native codec does not establish
WebAssembly support or binary portability.

[WRT.04](WRT.04-implementation-admission.md) governs trust/admission and
[WRT.05](WRT.05-implementation-lifecycle.md) governs generations/replacement.
The [delivery programme](https://github.com/wotex-project/wotex/blob/main/docs/architecture/portable-delivery-plan.md)
defines the go/stop decisions. No protocol package or runtime dependency is
added by this specification alone.
