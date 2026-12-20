# WUD.01 — Bounded datagram transport

Version: 0.9.0-target. The catalogue records implementation status and
physical interoperability evidence separately.

## Boundary

**WUD-01.** UDP is a transport, not a WoT interaction binding. This package owns endpoint/configuration values, explicit socket ownership, bounded send/receive and lifecycle errors. It does not own application packet codecs, discovery matching, request correlation, retry semantics, canonical observations or authorization. It needs no home/device vocabulary or dependency on a consumer.

The implementation should use existing OTP socket facilities behind a small explicit port. Do not implement a second IP stack or force another protocol package to replace its native transport. Extraction requires demonstrated reuse and lifecycle benefits, not just two protocols using UDP.

## Values and lifecycle

**WUD-02.** Endpoint values carry address family, literal address, port and IPv6 scope when required. Configuration names local address/interface, broadcast permission, multicast groups/interfaces, hop limits, buffer ceilings, receive credits and deadlines. Pure constructors read no environment, clock, DNS or network state.

An explicitly started owner opens a socket and supplies an opaque handle with an owner epoch. Calls on a stopped/replaced owner fail as stale; operating-system descriptor reuse cannot reactivate an old handle. Shutdown cancels delivery and releases memberships exactly once. A consumer chooses its supervision tree and any naming.

**WUD-03.** Resolve names outside pure values under the caller's deadline/network policy. Unicast, IPv4 broadcast and IPv4/IPv6 multicast are distinct capabilities; IPv6 has no broadcast. Unsupported socket/interface options fail visibly, never fall back to a broader route. Broadcast/multicast is disabled unless selected. Interface changes terminate or explicitly rebind the owner; they do not silently widen its egress scope.

## Bounds and truncation

**WUD-04.** Bound datagram bytes, queued bytes, mailbox deliveries, receive credits, concurrent sends and elapsed operation time. Use passive reads or finite active credits, not unconstrained active delivery. The consumer gets explicit overflow/loss information; a drop is not a successful reply. Defaults must be documented and tested in the eventual package, not inherited accidentally from the OS.

[OTP gen_udp](https://www.erlang.org/doc/apps/kernel/gen_udp.html) documents finite active modes and potential silent truncation when buffers are too small. Therefore the backend must either detect/report truncation using a qualified API or allocate a sufficient bounded receive buffer for the admitted datagram envelope and reject over-limit data before protocol delivery. Never feed a truncated message to a decoder as if it were a complete valid packet. OS kernel drops remain observable only to the extent supported; do not fabricate a complete loss count.

## Delivery and security

**WUD-05.** Send success means the local stack accepted bytes, not remote delivery or physical action. No retries, acknowledgements, encryption or packet deduplication are invented at this layer. Source addresses are untrusted metadata. Consumers apply protocol correlation and identity policy. Rate budgets and reflection/amplification prevention apply to broadcast/multicast use; unsolicited packets cannot trigger unbounded responses.

## Error and compatibility contract

Typed errors distinguish invalid endpoint/configuration, unsupported feature, permission failure, owner loss, deadline, oversize/truncation, overload and OS error class without leaking payloads. Future public callback names and values must be versioned before implementation. A generic transport is not automatically a `Wotex.Runtime.Transport`; the protocol mapping supplies that adapter where needed.

## Development API 0.1.0

The first public seam has `Wotex.UDP.Endpoint.bind/3`, `unicast/3`,
`broadcast/2` and `multicast/3`; `Wotex.UDP.Config.new/1`; and
`Wotex.UDP.open/1`, `child_spec/2`, `handle/1`, `local/1`, `send/4`, `recv/2`,
`recv_batch/3`, `join/3`, `leave/3` and `close/1`. Constructors return
`{:ok, value}` or a typed error. Socket calls return `:ok`, `{:ok, value}` or
`{:error, %Wotex.UDP.Error{}}`. `Wotex.UDP.Handle` is opaque; the epoch is
validated by the owner. This API is a development contract, not an
interoperability or release claim.

The process calling `Wotex.UDP.open/1` owns the socket for its lifetime.
Monitor the opener before socket acquisition and link after successful
admission. Exit of the opener, including normal return, retires the socket
and queue. A copied handle cannot transfer this lifetime. Check opener
liveness at dispatch and when resuming a select, even if the wakeup or
socket notification precedes the monitor message. Borrowers waiting on
the retired owner receive `owner_lost`. Use `child_spec/2` for a socket
whose lifetime belongs to a supervisor.

Configuration construction reads at most the fourteen distinct option keys and
one failing entry. Unknown or repeated keys, malformed tails and missing or
extra configuration fields return `invalid_config`. Opening checks the full
configuration before starting an owner. Endpoint and configuration predicates
return false on malformed input. IPv4 accepts only integer zero for its scope.
If a socket address declares a family, it must agree with the address tuple.

### Destination kinds

The IPv4 multicast range takes precedence over the package's conservative
broadcast rule. Every address from 224.0.0.0 through 239.255.255.255,
including a group ending in `.255`, requires `Endpoint.multicast/3`.
See [RFC 1112 §4](https://www.rfc-editor.org/rfc/rfc1112.html#section-4).
Other IPv4 destinations ending in `.255` require `Endpoint.broadcast/2`.
The package has no subnet mask and cannot infer a network's other directed
broadcast addresses. Consumers must check their interface and subnet policy.

For an [IPv4-mapped IPv6 address](https://www.rfc-editor.org/rfc/rfc4291.html#section-2.5.5.2)
with prefix `::ffff:0:0/96`, check the final 32 bits against the IPv4
unicast rules. Refuse the unspecified IPv4 address, multicast groups and
addresses ending in `.255` with `invalid_endpoint`. Use a native IPv4
destination and explicit permission for group or broadcast sends.
A valid mapped unicast keeps its full IPv6 tuple and family. This check
does not enable dual-stack operation or change the socket's routing options.

Revalidate destination kinds before admitting sends. A modified struct
must fail the same check as the constructor. A source retained as a bind
address gives no permission to reply.

### Multicast interfaces

`multicast: true` requires `multicast_interface:` in `Wotex.UDP.Config.new/1`.
An IPv4 socket takes a concrete unicast interface address; an IPv6 socket takes
an integer interface index from 1 to 2,147,483,647. A missing value, wildcard
address, index zero, wrong family or interface option without multicast
permission returns `invalid_config`. The owner sets the corresponding OTP
[`multicast_if` socket option](https://www.erlang.org/docs/27/apps/kernel/socket.html#socket_option/0)
before binding. An unavailable or unsupported option fails
open with a typed OS error and closes the new socket; no default-route fallback
is attempted. This is explicit multicast egress selection, not an operating-system
network sandbox or proof of physical network delivery.

Receive membership remains a separate explicit `join/3` or `leave/3` operation.
IPv4 memberships reject wildcard, multicast and broadcast interface addresses;
IPv6 memberships reject index zero and out-of-range indices. A scoped IPv6 group
must match the membership index, and a scoped IPv6 send destination must match
the configured egress index. Mismatches return `invalid_endpoint` before I/O.
Membership changes do not change the configured egress interface. A consumer
reopens the owner to select another egress interface. OTP rejection of an
unavailable socket option returns `unsupported_feature`; it does not substitute
another API or interface. IPv6 egress selection and IPv6 receive membership
are independently supported cells and require their own host evidence.

For Linux wildcard and multicast group binds, disable delivery based on
another socket's memberships before binding, even when multicast is off.
Set [IP_MULTICAST_ALL](https://man7.org/linux/man-pages/man2/ip_multicast_all.2const.html)
or IPV6_MULTICAST_ALL to zero using
[OTP native options](https://www.erlang.org/docs/27/apps/kernel/socket.html#setopt_native/3).
The [IPv4](https://github.com/torvalds/linux/blob/v7.2/include/uapi/linux/in.h#L167)
and [IPv6](https://github.com/torvalds/linux/blob/v7.2/include/uapi/linux/in6.h#L182)
option numbers apply only to Linux. If the kernel refuses an option,
opening fails with a typed error and releases the socket.

The [Linux IPv6 group check](https://github.com/torvalds/linux/blob/v7.2/net/ipv6/mcast.c#L628-L646)
can accept the same group on a different link. On both families a packet
can remain queued across leave. For Linux wildcard and group binds enable
IPv4 `pktinfo` or IPv6 `recvpktinfo` before binding and use
[recvmsg](https://www.erlang.org/docs/27/apps/kernel/socket.html#recvmsg/5)
with a 128-byte control buffer and the existing payload ceiling plus one.
Track at most 256 distinct group address and interface index pairs per
socket in a private owner table. The membership excludes the UDP port. A join at
capacity returns `overload` before changing the socket. Only a successful
kernel operation changes the table. Leaving releases a slot. Closing or
losing the owner releases the table.

For these IPv4 binds, resolve the selected local address to one name and
positive interface index at join and leave. Reject an absent or ambiguous
address with `eaddrnotavail` and propagate OS lookup failures. Do not select
an alternative address. Retain the original membership address. An alias
on the same link cannot leave its membership. This lookup applies only
to an explicit membership change. It supplies no continuing link identity
or protection from concurrent route changes.

Require one complete family-specific packet information record with a
positive incoming interface index. In the
[OTP IPv4 control value](https://www.erlang.org/docs/27/apps/kernel/socket.html#t:ip_pktinfo/0),
use `addr` and `ifindex`. The [Linux packet information structure](https://man7.org/linux/man-pages/man2/in_pktinfo.2type.html)
can identify a different interface for the preferred reply address
(`spec_dst`). Never substitute that address or the sender for the incoming
index. Reject missing, truncated or ambiguous control information
as `unsupported_feature` and truncated payloads as `datagram_too_large`.
Unicast requires no group membership. For multicast, compare the destination
group and incoming index at read time with the socket's active pairs. Never
infer a join from the sender or the egress option. An unmatched delivery
returns `membership_mismatch` without payload or address. It consumes one
datagram, discards a partial batch and starts no further receive. A packet
already queued when the membership ends must pass the same check. A rejoin
before reading cannot distinguish old traffic on the same pair. Close and
replace the owner to require a fresh queue. A packet filtered by the kernel
produces no application observation. An otherwise
empty receive still times out. This Linux rule makes no claim about filtering
on other hosts.

### Passive receive and request limits

The passive receive mode has no unsolicited mailbox deliveries.
`max_batch_datagrams` is the per-call receive credit. The kernel receive
buffer is requested in bytes and may be adjusted by the OS. Operation calls
atomically publish their complete request and reserve both the call slot and
binary send bytes in one owner-owned ETS record. Defaults admit 32 pending
operations and 65,536 send bytes; a full budget returns `overload`. There is no
separate reservation-before-message interval. The owner retains each published
request until it completes, is canceled or is rejected under its original
absolute deadline. Owner death automatically deletes the queue; a stale handle
cannot publish into a replacement owner.

Only one coalesced wakeup is admitted for the current owner notification alias.
The owner also sweeps the queue every ten milliseconds, so death or suspension
after publication and before notification cannot strand a call or byte budget.
Each sweep retires the previous alias before publishing the next one and drops
its already queued wakeup. Delayed old notifications cannot accumulate across
sweeps or replay work. No request payload enters the owner mailbox. Claims and
releases operate on complete request identities; duplicate release is inert.
The queue is an internal per-owner resource, with no global name or registry.

Handle retrieval reads a single immutable process-local metadata record on a
local owner; it queues no owner call and remains available while operation
admission is saturated. An arbitrary process or malformed selector returns
`invalid_handle`; a dead owner returns `owner_lost`. Receiving boundaries compare
all opaque handle fields with that record before reserving admission. A changed
epoch returns `stale_handle`; substituted limits/queue identity or extra fields return
`invalid_handle` and cannot modify the live queue. Equality includes numeric
type. All seven operations check the live handle before validating arguments,
so a substituted limit cannot change the result of a payload size check.
`Handle.max_datagram_bytes/1` also compares the full handle to the live
owner record. A changed, stale or stopped handle returns `:error`.

Socket waits use OTP's asynchronous select API with one active operation.
The owner monitors each caller when it claims the published request. Caller
loss cancels an active select or removes queued work, releasing its exact call
and byte reservation. Queued deadlines continue to expire while another
operation waits. Positive deadline equality is expired at dispatch and delivery;
a zero-timeout operation polls the socket without starting an asynchronous wait.
It is refused with `timeout` when another request is pending (or `overload`
when an admission ceiling is full). An idle poll receives a handoff allowance
of at most 100 milliseconds, capped by `max_timeout_ms`, with the same deadline
checks before I/O and delivery. This bounds scheduler handoff without waiting
for socket readiness. The caller's reply alias is retired on completion,
owner loss or timeout, so late replies do not enter its mailbox. An expired
batch returns only datagrams already accepted within its original deadline.
Oversize or socket failures discard the partial batch.

An admitted close cancels the active select, rejects admitted pending calls
with `closed`, and closes the socket before replying. Close shares the finite
call budget and may return `overload` when that budget is full. Supervisor stop
or owner death also closes the owned socket. Admitted close keeps its admission
fence until owner exit deletes the queue; it does not reopen the queue between
socket closure and shutdown. The caller confirms owner exit under its original
bounded handoff deadline before returning an executed close result. An expired
close request releases its fence and leaves the owner available. A canceled or
retired socket notification cannot resume another request or owner. Canceling a send never
replays bytes or proves remote nondelivery. Windows completion-based asynchronous
backends are explicitly refused by this implementation.

The local suite exercises a 100-cycle active receive cancellation workload,
queued caller loss, live queued expiry, close during a batch, two-owner
isolation, owner death and port reuse. It also covers atomic publication without
notification, dead publishers, duplicate identities, repeated release, zero-timeout
admission and retired reply aliases in a live caller. The isolated Linux case below measures one socket's kernel drops.
Physical interface churn remains unqualified.

### Retirement on multicast route loss

If an admitted multicast send returns `enodev`, `enxio`, `enetdown`,
`enetunreach` or `eaddrnotavail`, retire the entire owner epoch. These
are conservative stop conditions. They do not prove an interface changed.
Apply the same rule to a matching asynchronous send abort. A stale
notification, an invalid destination, disabled multicast or a failed
unicast does not trigger this rule.

Fence admission in one operation before responding to the failed send.
Cancel the other accepted operations, including requests published ahead of
their wakeup, with `closed`. Close the socket and its memberships once.
Before returning the send's classified socket error, wait for the owner to
exit under the existing bounded handoff deadline. A missed deadline remains
a timeout. No queued send, membership or permission moves to a replacement.

The default child specification uses `:temporary`. A consumer may supply
an explicit restart policy. The consumer owns interface discovery and must
close or stop the owner when it observes a route or identity change, including
changes that the OS never reports through a send. Revalidate the interface
and open a fresh owner before using the replacement. No background interface
polling or inferred route selection is performed.

### Group send limits

Each socket shares one sliding window across broadcast and multicast,
regardless of destination, port, address family or caller. Apply two
independent positive integer limits in `Wotex.UDP.Config.new/1`.

| Option | Default | Inclusive bounds |
| --- | ---: | --- |
| `max_group_sends_per_second` | 32 | 1 to 256 |
| `max_group_bytes_per_second` | 65,536 | `max_datagram_bytes` to 4,194,304 |

Immediately before the initial socket send, count admitted attempts in
the previous 1,000,000 monotonic microseconds. Exclude an attempt exactly
one second old. Charge one attempt and the payload size in bytes, including
a count of one for an empty datagram. Permit equality. If either limit
would be exceeded, return `overload` for `send` without payload, waiting,
retry, debit or socket I/O. Endpoint, size, permission and deadline
refusals before dispatch spend no allowance. A continuation uses the
original debit. No socket result refunds it.

The owner may retain at most 256 timestamp and size pairs for this window.
Closing or losing the owner discards them. Unicast traffic and membership
operations do not use this allowance. The transport sends no automatic
responses. Consumers must classify subnet broadcasts before selecting a
destination, verify requesters and bound replies and aggregate traffic
across sockets, including replacements.

### Installed loopback consumer

The checker compares the names and bytes of all archive members to the package
sources. By default it builds the archive locally. For cross-platform runs,
pass `--archive ABSOLUTE_PATH --sha256 DIGEST` to `bin/check_archive.exs`.
Use the lowercase SHA-256 from the producer. The checker must verify the
selected bytes before parsing, check the Hex checksum and copy only regular
members whose full inventory and contents match the checkout. An incomplete
selection, a relative path, a changed digest or changed contents must fail
without a local rebuild. The digest identifies the supplied bytes. The
consumer chooses which producer to trust.

The checker builds the consumer offline with its own dependency and build
directories. The consumer verifies the extracted source and compiled paths,
passive load and absence of coverage tools before using the public API.

Exercise the [destination rules](#destination-kinds) in this installation.
Try changing a group's kind and replacing a mapped unicast address.
Require `invalid_endpoint` before size rejection for an oversized body.
Use only loopback for the subsequent permitted exchange.

The independent peer uses the OTP inet driver on both loopback families.
Only the test peer interprets its binary frames. The consumer checks complete
source addresses, distinct senders, batch credit and empty payloads. At a
64-byte ceiling it checks 63 and 64 bytes, then 65, 512 and 8,192 bytes.
A rejected packet must leave the following datagram intact. Closing and
rebinding must give the new owner its own permissions and memberships.

On IPv4 loopback, set the shared limits to two attempts and three bytes.
Send three bytes, refuse a further byte, send an empty datagram and refuse
a second empty one. Deliver a unicast on the same socket. The independent
peer must receive exactly those three admitted packets from the bound
source address and port.

The slow receiver requests a 2,048-byte socket buffer and four frames per
batch. It waits until the peer has attempted 512 numbered 512-byte packets.
The report counts local acceptance, complete observations, the difference
between those counts and the owner mailbox length before draining. An
unobserved identifier cannot locate a loss or establish a kernel drop count.
No particular number of delivered packets beyond one is required.

### Isolated Linux socket accounting

To measure WUD-T4 on little-endian Linux, use an isolated loopback network
and place `--linux-drops` before any archive arguments. The consumer must
match exactly one IPv4 loopback endpoint in `/proc/self/net/udp` before
the burst and after draining. Require the same socket inode at both reads.
The [Linux 7.2 UDP table](https://github.com/torvalds/linux/blob/v7.2/net/ipv4/udp.c#L3069-L3086)
prints a socket drop counter in the final column. The difference must be
positive and account for exactly the locally accepted packets absent from
the complete observations. A missing counter or an incompatible table fails
the selected check. This measures a socket on one host. It cannot attribute
other transport losses or establish wireless delivery.

The regular installed consumer needs no kernel table access. The production
library never reads this table.

### Isolated Linux interface replacement

Use a disposable Linux network namespace containing only loopback, the
`ip` utility, support for dummy devices, IPv6 link-local addresses and the
ability to administer only that namespace. Run the separate installed
consumer from the repository root with a pinned archive and digest.

```sh
mix pkg wotex-udp run --no-start bin/check_archive.exs \\
  --linux-interfaces --archive "$ARCHIVE" --sha256 "$DIGEST"
```

This selection must never trigger a local archive build. It adds nineteen
cases to the ten ordinary installed checks. Each starts with only loopback.
Eighteen create two dummy interfaces and retire them before returning.
Five exercise IPv4 and IPv6 link shutdown and deletion plus IPv4 address removal.
Use the independent inet driver to observe the initial multicast bytes
and source. Queue the next multicast and a unicast to a separate live
loopback peer while the owner is suspended. Verify both slots are occupied
before resuming the owner.

The multicast must fail with a classified route error. Require owner exit,
a closed unicast and neither packet at either receiver. Require a stale
owner refusal, fresh membership, reuse of the local port and exact bytes
from the second interface under a new owner. Run the kernel drop case
separately. Virtual link changes establish no physical interface behavior.

Keep a separate receiver joined on both links during nine additional cases.
Test wildcard and group binds for IPv4 and IPv6 with multicast enabled and
disabled, plus an IPv6 wildcard watching the IPv4 traffic. Independently
check each sender's bytes, port and address. Require no delivery before join,
after leave, while disabled or on an unselected link. Verify rejoin and
simultaneous wildcard memberships, including leaving only one link.
Four further cases queue a multicast before leaving the group, for both
families on wildcard and group binds. Wildcard binds first queue a valid
loopback unicast. Require a payload-free mismatch, discard of the partial
batch, an empty subsequent poll and successful fresh delivery after rejoin.
The remaining IPv6 wildcard case uses loopback alone to check empty and
exact-limit unicast data, one-byte and larger overflows, partial batch
discard, polling, timeout and pending receive cancellation.

### Isolated Linux permissions and delivery between hosts

Use separate disposable Linux network namespaces. Both optional selections
require an absolute archive path and its SHA-256 digest. Each also runs the
ten ordinary installed checks. Never change host capabilities, interfaces,
routes or sysctls for these tests.

For the permission cases, use a namespace with only loopback, no effective
capabilities and `net.ipv4.ip_unprivileged_port_start=1024`. Set this value
when creating the namespace. Require an independent UDP bind and the
installed owner to fail with `eacces` on port 1023 for both loopback
families. The package must report `permission` during `open`, leave the
opener's links and UDP socket inventory unchanged and allow a fresh
ephemeral bind. Require twelve passes.

```sh
mix pkg wotex-udp run --no-start bin/check_archive.exs \
  --linux-permissions --archive "$ARCHIVE" --sha256 "$DIGEST"
```

For the link cases, connect exactly two namespaces to a private virtual
bridge with no external route or forwarding. Both need `ip` with JSON
output, loopback and one interface named `eth0`, no effective capabilities
and only the connected IPv4 and IPv6 routes plus IPv6 link-local routing.
Use these fixed addresses and prefixes.

| Role | IPv4 | IPv6 |
| --- | --- | --- |
| Installed consumer | `192.0.2.10/24` | `2001:db8:1::10/64` |
| Independent Python 3 peer | `192.0.2.11/24` | `2001:db8:1::11/64` |

Start the peer in its namespace. After it prints `ready`, start the
consumer in the other namespace. Each command runs from its checkout root.

```sh
python3 -I -B packages/wotex-udp/test/support/link_peer.py
```

```sh
mix pkg wotex-udp run --no-start bin/check_archive.exs \
  --linux-links --archive "$ARCHIVE" --sha256 "$DIGEST"
```

Require fifteen consumer passes and five distinct peer observations within
the peer's 60-second receive window. Both processes must exit successfully.
The consumer binds port 49190 on the indicated local address. Cases 1 and
2 target IPv4 and IPv6 unicast on port 49191. Case 3 targets the IPv4
broadcast `192.0.2.255` on port 49192. Cases 4 and 5 target `239.253.0.9`
and `ff02::109` on port 49193 with an explicit egress interface. The latter
three cases first require refusal from a separate owner without permission.
Give each allowed socket one group attempt per second. After each of the
three group sends, require `overload` on an immediate empty send. For
IPv4 enable both kinds and change from broadcast to multicast or the
reverse for this second attempt. For IPv6 repeat the scoped destination.
The peer must see no extra requests during the five exchanges or the
following 100 milliseconds.

The peer validates the source and all 64 request bytes before responding.
Each request contains ASCII `WTU`, the one-byte case number and bytes 0
through 59. Each response sequence goes once from unicast port 49191 to
the fixed client. It contains a 64-byte reply beginning with 255, the case
number, 0 and 1 followed by the same 60 bytes, an empty datagram, the same
reply with one extra zero and a final one-byte case number. Require the
exact reply, empty data, a payload-free oversize error on the batch path,
then the correct final datagram and an empty poll. Source addresses and
ports must match on every delivered packet. Tear down the peer and both
namespaces after each run. These experiments qualify only the isolated
virtual link and its selected kernel.

## Evidence

The [group rate results](../provenance/group-rate-2026-12.md) cover
the shared one-second limits, the independent link peer and the
installed permission, interface, kernel drop and loopback checks.

The [isolated link results](../provenance/isolated-links-2026-12.md)
compare queued multicast before and after the membership check. They record
denied binds, exchanges with a Python peer and all three pinned builds.

The [destination results](../provenance/destination-selection-2026-12.md)
compare both constructors before and after the change and check owner
refusals against fresh and pinned builds.

The [membership results](../provenance/multicast-membership-2026-12.md)
cover both pinned builds, eight pre-join failures in the earlier build
and six Linux runs of the expanded interface checks.
The [route-loss results](../provenance/interface-replacement-2026-12.md)
record six installed runs with dummy interfaces, the earlier archive's
five failed assertions and ordinary runs on three toolchains.
The [cross-platform results](../provenance/cross-platform-datagrams-2026-12.md)
cover both pinned archives on macOS and in a Linux ARM64 guest. They include
a per-socket drop count for the isolated Linux burst.
The earlier [installed macOS record](../provenance/installed-datagrams-2026-12.md)
identifies the package commit, archive bytes, toolchains and loopback counts.

WUD-T1: pure constructors have no I/O. WUD-T2: real IPv4/IPv6 loopback preserves message boundaries, including empty datagrams. WUD-T3: oversized/truncated packets never reach an application as valid. WUD-T4: active-credit exhaustion, slow receiver and flood remain bounded. WUD-T5: owner crash, stale handle, cancellation and port reuse. WUD-T6: broadcast/multicast permission, membership cleanup, scope and interface churn. WUD-T7: independent binary-protocol consumer on macOS and Linux/ARM, with source identity and byte traces. Loopback evidence is not proof of physical WLAN behavior.

| Case | Local executable evidence | Remaining evidence |
| --- | --- | --- |
| WUD-T1 to WUD-T3 | `packages/wotex-udp/test/wotex/udp/transport_test.exs`, `boundary_test.exs` and extracted binary and oversize checks | Additional kernels and physical interfaces |
| WUD-T4 | Finite passive receive, batch and 100-caller atomic publication/byte overload flood in `transport_test.exs` plus an independent passive receive burst with an isolated Linux drop count | Kernel attribution outside the selected Linux guest |
| WUD-T5 | Supervised owner, owner crash, stale epoch, caller-loss and close cancellation, expired queued work, publication-before-wake caller/owner loss and port reuse in `transport_test.exs` | Physical/platform cohort |
| WUD-T6 | Shared rolling count and byte limits in `group_rate_test.exs`, installed packet checks, opt-in, explicit IPv4/IPv6 egress options, wildcard/scope negatives, membership and port reuse checks and independent loopback multicast peer in `transport_test.exs`, `boundary_test.exs`, `membership_test.exs` and installed Linux interface, permission and link cases under `packages/wotex-udp/test/support/` | Physical interface churn and other platform permission checks |
| WUD-T7 | Independent Erlang UDP peer with complete byte packets in `transport_test.exs`; installed IPv4 and IPv6 peer in `packages/wotex-udp/test/support/archive_consumer.exs` via `bin/check_archive.exs`, plus `link_consumer.exs` and the independent `link_peer.py` | Physical network delivery |
