---
spec:
  id: WMB.10
  title: "Consumer-owned register process-codec execution"
  status: accepted
  version: 1.3.2
  owner: wotex-modbus
  updated: 2026-12-20
---

# WMB.10 Consumer-owned register process-codec execution

This optional owner executes the WMB.09 contract through WRT.06
`process-codec@1.0.0`. It does not own a TCP connection, change Form mapping,
install an executable or authorize a device operation. Runtime retains its
pure codec/value boundary; the consumer provisions a qualified execution driver.
The ordinary library and trusted BEAM decoder remain available independently.

## P01 — Public startup and executor

`Wotex.Modbus.RegisterCodec.Host.child_spec/1` returns a temporary child
specification. Its start argument hides configuration from inspection.
`Host.start_link/1` accepts a closed atom-keyed map with exactly `plan`,
`context`, `driver`, `current_inputs`, `now`, `owner`. Plan and startup Context
are supplied explicitly; owner is a local consumer pid. Driver is the explicit
trusted `{module, config}` implementing `Wotex.Modbus.RegisterCodec.Driver`.
Current_inputs is a zero-arity callback returning current WRT.04 Inputs; now
returns an integer or valid DateTime matching the original deadline kind.
Callbacks are consumer-owned and must return promptly. No descriptor field
chooses code, an actor, an executable path or a clock.

Before creating the Host, check that the canonical hello fits the frame
limit and the matching ready fits both frame and stdout queue limits,
including LF. An impossible handshake returns `enforcement_unavailable`
at admission without calling open, write or close.

Startup returns `{:ok, pid}` promptly after static validation and begins opening
asynchronously. `Host.await_ready/1` returns `:ok` or Implementation.Error;
one startup waiter is admitted. `Host.stop/1` requests bounded cleanup and
returns `:ok` or Implementation.Error. At most one stop waiter is retained.
No automatic restart or fallback is scheduled. The consumer may override the
temporary restart policy explicitly and must then allocate a fresh generation.

Since version 1.0.4 the Host reserves one readiness call and one stop call per Host
before mailbox submission. A concurrent call of the same kind now
returns `overloaded` even if an earlier call is still waiting in the
mailbox of a ready Host. The two controls never take a data slot or
each other's slot. Controls accept only a live local Host. Invalid
arguments return `invalid_configuration`. A missing Host or a local
process without the control endpoint returns `codec_unavailable`
without receiving a control request.

The first reservation fixes the caller and operation. Allow at most one
notification per reservation. If the caller dies between reservation
and notification, the next contender of that kind signals the original
reservation and returns `overloaded`. It cannot inherit the reply. There
is no background polling for an abandoned reservation.

A readiness reservation ends when the Host reports ready or terminates.
After notification, a stop commits to one drain even if the caller exits.
Its reservation stays occupied until the Host exits. Readiness during
drain returns `instance_draining`. An old notification cannot affect a
new reservation. A Host exit before a correlated reply returns
`codec_unavailable` and confirms no resource release.

Host implements `Codec.Executor.decode/4`; the consumer supplies `{Host, pid}`
to the Runtime facade. The exact WMB.09 contract/schema, configuration and
native process binding are required. A Call must contain the same Plan as the
owner. Different generations fail `stale_generation`; other substitutions fail
`correlation_failed`. Before reserving capacity or sending any payload,
`Host.decode/4` checks the Call and the C03 byte and metadata bounds with
`Wotex.Runtime.Codec.validate_request/3`. Reject malformed Calls, oversized
input and invalid metadata locally. A direct invalid metadata argument now
returns `invalid_metadata` at admission. It leaves the generation and next
sequence intact. The owner still verifies its exact Plan and current admission.
Construction/loading starts no driver or native program. Explicit startup is
the only open boundary; decode never opens a replacement.

## P02 — Consumer driver contract

The consumer starts one driver actor per host before configuring Host. The
trusted driver module has four callbacks, with no library-provided default:

| Callback | Result and obligation |
|---|---|
| `profile(config)` | Pure `{:ok, %{pid: local_pid, artifact: native_reference, enforcement: enforcement_record, codec_contract: contract_reference}}` or `{:error, :enforcement_unavailable}`. References must exactly match the admitted registration; all five WRT.04 guarantees are required. A declaration alone does not establish those facts. |
| `open(host, owner, channel, plan, limits, config)` | Prompt `:ok` or `{:error, fixed_code}`. Atomically claim the otherwise unused driver, monitor host and consumer owner before acquiring resources, reverify the exact admitted immutable deployment/target closure and attach native custody/enforcement before spawn. Opening is asynchronous. |
| `write(channel, binary, config)` | Prompt `:ok` or `{:error, fixed_code}`; nonblocking bounded submission for this channel only. No retry. |
| `close(channel, cleanup_ms, config)` | Prompt `:ok` or `{:error, fixed_code}`; asynchronous bounded close, escalation and confirmed descendant reaping. An unknown/refused channel must never close another owner's resources. |

Callback failure codes are only `artifact_unverified`, `enforcement_unavailable`,
`startup_failed`, `codec_unavailable`, `overloaded`, `cleanup_unconfirmed`.
Exceptions, exits, throws and malformed returns become fixed errors; no foreign
text is retained. The channel is a fresh internal reference, not public authority.
Limits contain the effective C03 ceilings in a string-keyed map, including one
active/zero queued requests. Native paths, environment, argv, working directory,
immutable deployment, exact loader/dependency closure, memory, privilege denial,
stdout mailbox/backlog bounds and escaped-descendant cleanup are the driver's
qualified target contract. This library does not relabel a Port or process group
as that enforcement. Missing required proof refuses opening.

The driver sends only these messages to the supplied host:

| Message | Meaning |
|---|---|
| `{:wotex_modbus_codec, channel, :opened}` | Exact deployment verified; owner custody/enforcement attached; child started. Sent once, before stdout. |
| `{:wotex_modbus_codec, channel, {:stdout, binary}}` | Protocol-only bytes within the effective bounded delivery/backlog contract. |
| `{:wotex_modbus_codec, channel, {:stderr, binary}}` | Raw bytes to count and discard; never log/render. |
| `{:wotex_modbus_codec, channel, :exited}` | Child exit/EOF, not proof of descendant cleanup. |
| `{:wotex_modbus_codec, channel, {:failed, fixed_code}}` | Asynchronous driver refusal/failure. |
| `{:wotex_modbus_codec, channel, {:closed, :confirmed_local \| :unconfirmed}}` | Cleanup result after close. Confirmed means actual owned tree/resources released within the single budget. |

Driver and host death cannot depend on a Host terminate callback executing.
The independently owned driver/custodian must release partially opened native
resources on host or owner death, including while opening is blocked. Host
monitors the configured driver; its death makes cleanup unconfirmed unless an
independently qualified custodian provides the configured driver result.
Messages from another channel are discarded before parsing.

Match the installed monitor reference and process identity on owner,
driver and pending caller loss. Recheck the participants after admission
and clock callbacks, before opening, dispatching or accepting a reply.
An earlier queued reply cannot outlive its owner. Owner or caller loss
must still allow one bounded cleanup of an already claimed driver.
Loss before claim calls neither open nor close.

## P03 — Exchange, deadlines and cleanup

After opened and fresh admission, Host sends exactly one WRT.06 hello. It
accepts exactly the matching ready, including generation, descriptor/contract,
configuration hash and effective decode budget. Early, wrong or duplicate ready,
unsolicited output, multiple replies, substituted seq/request id, malformed
frames and extra fields terminate the generation. Fragmented frames are
supported. A complete reply followed by further partial output in the same
delivery is already unsolicited and fails before returning success.

Startup/decode/cleanup budgets are the minimum of C03 and admitted limits;
startup/decode also respect the original Context deadline. Equality is expired;
clock-kind mismatch/backwards movement refuses execution. Budgets include
framing, dispatch and output admission. Only relative budgets cross the process
boundary. The original local deadline is checked at reply acceptance, after
current-admission revalidation and output construction. Current policy must
continue to supply all required enforcement guarantees.

For each phase, enforce the supplied clock and a local monotonic elapsed
cutoff. Check the last accepted sample as well as the start of the phase.
Reject even a one-microsecond DateTime regression. In particular, ready
cannot precede the clock sample used to send hello.
Keep the shorter cutoff from each supplied sample, including the sample
before driver claim and the one before hello. Arm the timer against that
cutoff even while the driver is silent. A stationary supplied clock
cannot extend a phase. Check the elapsed
cutoff at acceptance even if a reply reached the mailbox before the timer.
An expired ready or decode returns `deadline_exceeded` after confirmed
cleanup. A late cleanup confirmation returns `cleanup_unconfirmed`.

Version 1.0.5 charges startup from Host initialization after static
validation. Time spent waiting for the first clock sample counts against
the startup ceiling. Before reading current inputs, intersect the local
cutoff with the remaining Context budget at that sample. Do not charge
the same time twice. After admission, check both clocks again before
claiming the driver. Refuse even a valid admission once either budget
expires or the supplied clock moves backwards. Failure before claim
calls neither open nor close. A readiness caller whose notification has
not yet reached the Host observes `codec_unavailable` on Host exit.
Callbacks must still return promptly. The Host cannot interrupt them.

Start the cleanup cutoff before sampling the release clock or sending
stop. Pass the driver the remaining whole milliseconds rounded up. If the
budget is already exhausted, still request cleanup once with the minimum
one millisecond. That request cannot extend the host cutoff or establish
timely release.

One request is active, none queued. Reserve the data slot before submitting
the payload to the Host mailbox. An overlapping call must return `overloaded`
without waiting for a suspended owner or a reply already in that mailbox.
Each Host has its own slot. A lost reservation holder cannot transfer the
reservation to a competing decode. If loss occurs before the caller monitor
is installed, the next contender signals retirement and submits no data.
At most one such notification reaches the Host for that reservation, even
if the contenders exit before it resumes. A live holder or a stale signal
cannot retire a later request. Stop and startup waiters use separate
control paths.

Charge elapsed time from reservation against the request ceiling. At
dispatch, intersect that cutoff with the caller's remaining budget sampled
on the supplied clock before reading current admission inputs. After
admission, recheck both clocks, retain the new sample for reply checks
and shorten the cutoff to the tighter remaining budget. Do not subtract
the same wait from both clocks. Encode only the remaining milliseconds
rounded up, and check the elapsed cutoff again after framing.
A request outside the resulting window must reach no driver.

Use the WRT.06 request encoder with the original raw input. A line that
cannot fit returns `invalid_input` at admission before Base64 expansion.
Retain the latest accepted clock sample, release the data slot and leave
the next sequence unchanged. Use single-response framing for ready and
decode replies. A framing fault terminates the generation.

A successful result MUST be a WMB.09 decimal for the exact request.
Retain at most eight copied register bytes until the reply or retirement.
An unsupported metadata object or incorrect width can yield a refusal
only. Check the inverse projection of each canonical decimal against
the original registers. For a nonzero coefficient, append its exponent
minus the configured scale in zero digits. Reject a negative count or
an excess over the remaining digit capacity before padding. For zero,
use all zero digits independent of scale. Restore leading zeros to the
declared width, reserving one sign nibble for a signed value (C for
positive or zero, D for negative). Reject negative unsigned values.
Compare under both configured orderings. A different type or mismatch
is a `protocol_fault` and requires cleanup before the waiter returns.
Never call the trusted decoder as a fallback or include register bytes
in inspection, status, errors or telemetry.

Sequences start at one, increase without reuse and retire
before exhaustion can wrap. The pending caller is monitored; its death retires
the stateless generation. Old channel output cannot enter a new instance.
Four deterministic codec refusals leave the instance ready; host/protocol,
deadline, owner or admission failures initiate cleanup. A valid late reply is
never accepted or evaluated by the BEAM decoder.

Stop/drain rejects new work, sends the WRT.06 stop frame once when started and
requests driver cleanup once. Startup and request timers cannot reset cleanup.
Terminal results wait for confirmed cleanup; expiry/refusal/driver death returns
cleanup_unconfirmed. Caller timeout is not evidence of child death. Stdout after
drain is discarded, stderr is never retained, and no replacement is started.

## P04 — Acceptance and qualification

The functional reference workload is WMB.09's one-to-four register grammar,
all four byte/word orders, sign/scale extremes and deterministic refusals. The
replacement criterion is changing an explicitly installed decoder/driver without
changing the consuming Host/Runtime code, while preserving contract/JCS output
and generation isolation. This is an engineering reference, not a production
consumer cost claim or a benchmark. Data-only scalar ordering remains the
counterexample. Workload cost thresholds, independent-language/native closure
and OS enforcement evidence remain separately qualified programme requirements.

Tests must cover static and current-admission refusals before open, wrong/early/
duplicate handshake, fragment/coalescing faults, correlation substitution,
deadline equality/backwards clock, overload, sequence exhaustion, owner/request
caller/driver loss, failed/hung cleanup, two independently configured instances,
deterministic refusal and secret canaries in configuration/input/output/stderr.
Scripted driver evidence proves the owner contract, not real native enforcement.
Qualified native evidence must additionally use exact installed archives and
executable/guardian/loader artifacts, demonstrate memory and escaped-descendant
limits, and pass the portable programme's independent implementation gates.

## P05 — Installed Host exchange

A fresh temporary Hex registry must serve the exact candidate core, Runtime
and Modbus archives to an isolated Mix consumer. Verify every candidate's
outer members, checksum and complete inner file inventory against its
declared package inputs before extraction. Check every installed member
against that inventory before compilation and after the consumer exits.
Record the three archive digests and the isolated consumer lock digest.

Version 1.0.6 adds an optional replay of a trusted build on another
toolchain. The default still builds each archive locally. To supply all
three instead, run the checker from the repository root with the
absolute path to an existing directory and three independently recorded
lowercase SHA-256 digests in core, Runtime, Modbus order.

```sh
mix pkg wotex-modbus run --no-start bin/check_archive.exs --emit-exchange \
  --candidates "$directory" "$core_sha256" "$runtime_sha256" "$modbus_sha256"
```

The directory contains `wotex-0.1.0.tar`, `wotex_runtime-0.1.0.tar` and
`wotex_modbus-0.1.0.tar`. Require regular files of one byte to 16 MiB
each. Reject a linked directory or file, missing or malformed pins and
a mismatch before extraction or registry startup. Copy the checked
bytes into the private registry workspace. Never consult a different
directory or rebuild a refused input. All inventory, checksum, lock,
installation and exchange checks still apply. The optional
`--emit-exchange` flag precedes `--candidates` when used.

Pins identify trusted local test inputs. They confer no trust in a
publisher and authorize no executable. Two packages with identical
source bytes but different archive bytes require separate pins and
separate installation records.

In that consumer, check all three application module lists, loaded BEAM
paths and source roots against the installation. None of the three
applications may start. Before and after the exchange, compare the actual
module identities. Supply one synthetic driver per Host with explicit
admission, clocks and generation. Capture the full requests and replies
for the two [reference exchanges](WMB.11-independent-register-codecs.md).
Check each successful value and deterministic refusal through the Runtime
facade. Observe both Host exits and the release of both scripted resources
before retaining the exchange.

The capture is an offline software fixture. Keep its exact bytes, including
the original remaining budgets and LF framing. A capture contains no
paths, credentials or executable selection. Never use its synthetic
registration or enforcement evidence to launch a process. A failure at
any stage leaves no completed exchange receipt.

## P06 — Activation, revocation and recovery in the installed consumer

Use the P05 installation and the scripted driver in
[the owner check](../../../../packages/wotex-modbus/test/support/archive_owner.exs).
Keep this exercise separate from the byte-stream replay. The consumer
must check the selected contract and ABI, target, artifact digest and
current permission on every activation. A retained version is a candidate
for a fresh decision. Its previous approval cannot restart the Host.

1. Supply current inputs with security status `denied`. Require
   `:security_denied` on revalidation. Separately, return approved inputs
   at exactly 5,100 ms for a start at 100 ms with a 5,000 ms budget.
   In both cases observe normal Host exit without a driver claim or
   acquired resources.
2. With a fresh approval, send one decode at sequence 1. Revoke
   permission before delivering a correctly correlated result. Suspend
   the Host and queue that result. A second decode must return
   `:overloaded` while only the reply is queued. On resumption require
   `:security_denied` for the first call, no decoded value, no second
   decode on the wire, Host exit and release of the driver's resources.
3. After confirmed release, explicitly approve generation 2. Require
   readiness and one decode with fragmented delivery. Check the returned
   generation and the exact decimal coefficient `"1234"` and exponent
   `-2`. Reserve one readiness and one stop call while suspended. Require
   all 63 further calls of each kind to fail with `:overloaded` before
   resumption, then complete both reservations with one stop and one
   cleanup. Confirm no retained resources.

4. With a fresh third generation and a 700-byte frame limit, refuse a
   65,536-byte request locally. Verify that the next valid request still
   uses sequence 1. A correlated reply with coefficient `"1235"` for
   input `0x1234` at scale -2 must yield `protocol_fault`. Require Host
   exit and driver release with no retry.

These checks observe the consumer's synthetic policy, messages and
driver state. P04 still requires target-specific evidence for real
executable identity, enforcement and cleanup. Recovery never grants
permission to open a device, resend a write or change canonical state.

## P07 — Restricted Linux reference custody

The optional Linux AArch64 check uses the two static, trusted R04
programs and their matching custodian. It cannot run an arbitrary binary.
Keep it outside the library, ordinary tests, TCP peer and unqualified
stdio replay. It requires a disposable, offline Linux environment with a
private mount and PID namespace, a reaping init, no device access, a
read-only root, user and group 65532, no capabilities, a baseline seccomp
filter and no new privileges. The operator owns the backing store. Allow
no writer to that store throughout verification, use and retirement.

Adopt the exact [R04 assembly](WMB.11-independent-register-codecs.md)
from a separate build workspace. Mount its `assembly.json`, `closure.json`
and intact verified `payload/` as a single read-only volume at
`/opt/register`. Use root ownership, 0755 directories and programs,
0644 records and a single link for each file. Run from the repository root
with the SHA-256 of the approved assembly record supplied independently
from the mounted files.

```sh
elixir packages/wotex-modbus/test/interop/register/check_custody.exs \
  --assembly-sha256 "$APPROVED_ASSEMBLY"
```

Check the pin, target, regular files, modes, complete inventories, hashes,
legal and component records, exact three-program static closure and
read-only mounts before launch. Refuse missing evidence, unexpected
members, nested mounts or writable deployments. Repeat after use.
Check the account and restrictions at both verification and handoff.
Use an empty environment and the payload directory. Only the two literal
selectors `cpp` and `rust` reach the custodian.

Before starting either program and after observing both programs exit,
check the deployment from the verification process under the same user
ID. Require a successful exclusive create and writable open in private
scratch space. Require denied creation in each directory from `/` through
`/opt/register/payload` and denied append access to every regular file
in the deployment. Open files without writing data. Only permission and
read-only filesystem refusals count. An executable busy during use does
not prove immutability. Recheck the approved inventory after the probes.

The custodian owns one child. Divide the process
[address space](https://man7.org/linux/man-pages/man2/getrlimit.2.html)
ceiling into 16 MiB for the custodian and 48 MiB for the decoder.
Disable core dumps. Attach a
[parent-death signal](https://man7.org/linux/man-pages/man2/PR_SET_PDEATHSIG.2const.html)
before exec and recheck the parent. Leave only stdio and a one-use
acknowledgement pipe. Each static program must install its
[syscall filter](https://man7.org/linux/man-pages/man2/seccomp.2.html)
before processing input. Require failed attempts to exceed memory,
map executable memory, open a file, open a socket, start a session,
execute another image and create a child. Deny new processes and
threads throughout decoding. Check these denials in the actual
program before signalling readiness and closing the fourth descriptor.

Use four-byte big-endian packet lengths only between driver and
custodian. A five-byte opening packet carries `O` and the unsigned
big-endian decoder PID. Thereafter use one WRT.06 line per packet.
The decoder still sees plain LF-terminated bytes. Process one exchange
at a time, bound each line including LF to 131,072 bytes and allow
no stderr. Watch for owner loss even during blocked writes. Bound
startup including hello to five seconds and later exchanges to one
second. The Host enforces any earlier deadline. An idle one-byte
zero packet requests immediate retirement. Early additional input
during a pending exchange also retires the child.

Watch a descriptor at most once in a single poll. In particular, waiting
for a reply must suspend the separate check for unsolicited output on
that same pipe. Otherwise a valid response arriving between the two
observations can appear only in the second entry and cause retirement.
Keep owner loss, competing input and diagnostics observable during
blocked transfers. Reject hangup on the owner even with buffered input.

After the canonical stop, allow at most 50 one-millisecond waits
before escalation. On loss or fault kill and wait for the exact child.
Status 0 requires clean stop with empty remaining pipes. Status 64
refuses before fork. Status 65 records retirement after reaping.
Other exits, missing status and late confirmations cannot establish
timely release. Never infer cleanup from a broken pipe. Independently
check both PIDs after stop, abort, loss of the owner, custodian or
child, a suspended child, an oversized frame and an extra frame.
These are trusted software checks only. P04 still requires the live
installed Host and independent cost and adoption evidence.

## P08 — Live installed comparison

Use only the P07 deployment and a fresh P05 consumer with all three
candidate pins. Run the normal archive, installation, policy and
exchange checks first. Run the live check in a new VM from the
installed consumer, with the three candidate applications stopped.
Build no dependency or native program inside this second invocation.

```sh
mix pkg wotex-modbus run --no-start bin/check_archive.exs \
  --linux-register "$DECISION" "$DECISION_SHA256" \
  --candidates "$DIRECTORY" "$CORE_SHA256" "$RUNTIME_SHA256" "$MODBUS_SHA256"
```

The operator supplies a separate absolute path to a regular JSON file
of 1 to 131,072 bytes and the independently approved lowercase SHA-256
of those exact bytes. Copy only verified bytes to the private consumer.
This engineering check cannot issue approvals, resolve advisories,
accept exceptions or qualify a release. No switch enables live
execution in the library, ordinary archive check or R03 replay.

The decision is a closed object. The
[reader](../../../../packages/wotex-modbus/test/interop/installed_register/approval.exs)
and [registration](../../../../packages/wotex-modbus/test/interop/installed_register/admission.exs)
define the checked forms.

| Field | Required input |
|---|---|
| `schema`, `scope` | `wotex.register-check-approval@1`, `isolated-register-check` |
| `assembly_sha256` | Independent P07 pin for `assembly.json` |
| `archive_sha256` | Exact checked digests keyed by `wotex`, `wotex_runtime`, `wotex_modbus` |
| `workload_sha256` | SHA-256 of the fixed [workload](../../../../packages/wotex-modbus/test/interop/installed_register/workload.json) |
| `descriptor_sha256` | The two WRT.04 descriptor digests keyed by `cpp` and `rust` |
| `valid_until_ms` | Exclusive UTC Unix millisecond horizon |
| `disposition`, `release`, `exceptions` | `isolated-software-check-only`, `blocked`, empty list |
| `advisories` | OSV batch query entries, one per locked crate, JSON header and Ubuntu source in the component inventory. Each carries `database`, `observed_ms`, `query` and `result`, retaining source matches and modification times. |

Independently pin both descriptor values. Use the same WMB.09 contract
and configuration schema, immutable assembly identities, stateless
message-boundary replacement and no permission grants. The entry points
are `register-cpp` and `register-rust`. Require all five guarantees,
zero stderr and the other P07 and C03 ceilings. A verified deployment
includes the exact closure, legal record, component inventory and
operator disposition. No synthetic P05 or P06 registration crosses
into the live check.

Start one private driver actor per Host. Monitor the owner before
claim and the Host before acquisition. Reserve the channel and a single
request slot before mailbox submission. A stop has its own slot.
Observe the immutable deployment again and call
`Plan.revalidate_native/3` with current inputs immediately before
opening the fixed custodian. Check both actors again after verification.
Use nonblocking submissions and never retry. Await actual reaping or
report unconfirmed cleanup within the remaining Host budget.

Refuse a mismatched pin, archive, descriptor, revoked decision, late
result or stale generation. Exercise loss during opening, pending
revocation, concurrent owners, blocked input, lost callers and loss
of the owner, Host and driver. Observe the actual native processes
gone. A refused candidate must leave the active route usable. Before
changing the route, require a ready new generation and accepted
`Lifecycle.replace/3`. Drain the old generation, verify local cleanup
and reject its old Plan. Also exercise sequential replacement after
confirmed retirement. Match the complete installed module inventory
before and after replacement.

Compare the scalar control and the registered BEAM, C++ and Rust
paths using the pinned workload. Use all 128 combinations of width,
ordering, sign and scale. For each combination issue the seven cases
twice at concurrency one. Match literal decimal values and refusal
codes for all three decoders. Record unsupported scalar widths and
invalid nibbles accepted as ordinary integers. A scalar has no
packed-decimal validation obligation.

Record startup and per-call elapsed times, decode throughput, native
resident high-water marks and the shared VM high-water mark. The
native measure sums separately sampled custodian and child maxima
before stop. It need not be a simultaneous peak. Include archive,
installed module, lock, assembly, deployment, approval, descriptor
and workload identities. Retain the result only after the entire
consumer and post-installation checks succeed. Preserve the first failure
if a subsequent stop also fails. Report any unconfirmed cleanup separately.
Costs on an isolated
test runner cannot establish an independent consumer's threshold.
