---
spec:
  id: WBL.05
  title: "Standalone central and protocol workflows"
  status: accepted
  version: 1.2.2
  owner: wotex-ble
  updated: 2026-12-20
---

# WBL.05 Standalone central and protocol workflows

WBL-P01
accepts the pure peer, target, UUID and value-codec boundary. WBL-P02 accepts the
persistent native connection and paged discovery APIs. WBL-P03 accepts explicit
pairing Agent decisions and cleanup. WBL-P04 accepts acknowledged read/write
procedures. WBL-P05 accepts native notification and indication ownership.
WBL-P06 accepts explicit Runtime mapping and live native health. WBL-P07 accepts
the isolated virtual-controller native workflow. WBL-P07a and P08 accept the
complete consumer integration and lifecycle source contracts.
Requires [WBL.01](WBL.01-library-contract.md) and
[WBL.04](WBL.04-software-contract.md). The baseline remains documented in
[WBL.03](WBL.03-implemented-profile.md).

## WBL-N01 — A usable native central

The release floor is a first-party Linux GATT central that works without a
Thing Description, Wotex Runtime or a consumer-authored transport. The package
owns the typed public client and persistent BlueZ bridge; BlueZ owns the radio
protocol stack. Custom Client implementations are an extension seam and cannot
substitute for completing the supplied backend. No operation starts at dependency
load. The consumer explicitly supplies the peer, bus, supervision and pairing
policy. WoT mapping delegates to these same operations and owns no second session.

All functions below are on `Wotex.BLE` unless qualified. Public target additions
are documented here before implementation; existing `connect/1`, `send/2` and
`disconnect/1` retain their compatible baseline cells. A successful local
`disconnect/1` closes the owned library generation; it does not attest immediate
controller disconnection. S02 distinguishes the 1000 ms local ownership grace
from the pinned BlueZ daemon's delayed link drain, tested separately in N03.

| API | Exact contract |
| --- | --- |
| `Peer.new(%{adapter: path, address: text, address_type: type})` | `{:ok, %Peer{}}` or Error; adapter is an absolute D-Bus object path, address is six colon-separated hex octets normalized uppercase, type is `:public` or `:random`; reject names and unspecified type |
| `connect(client: BlueZ, lifecycle: :persistent, peer: peer, connection: mode, bus_address: address, owner: pid, timeout: ms, executable: sdk, executable_sha256: sdk_hash, guardian: custody, guardian_sha256: custody_hash)` | `{:ok, %Session{}}` only after S02 ownership and ServicesResolved; explicit private/system bus address, no environment fallback; `mode` is `:owned` or `:borrowed`; both absolute executable paths and their hashes are mandatory under WBL.07 |
| `discover(session, options)` | `{:ok, %{generation: integer, characteristics: [Characteristic.t()], cursor: binary_or_nil}}`; options allow `cursor` and `limit` (default 64, 1..64) only; bounded connected-peer snapshot, no radio scan |
| `read(session, address, options)` | `{:ok, value}` or Error; options `value_type` (default `:bytes`), `byte_order` (default `:little`), `timeout`; raw bytes preserved when no codec selected |
| `write(session, address, value, options)` | Default/`:with_response` returns `{:ok, :written}` only after acknowledged WriteValue; explicit `:without_response` returns WBL.08 native queue evidence; same value codecs, no readback or mode fallback |
| `pair(session, request)` | `{:ok, %{paired: true}}` after the explicit Agent policy and Device1.Pair completion; S02 policy/request fields, no implicit pairing from reads |
| `subscribe(session, request)` | S04 request plus optional explicit `value_type`/`byte_order`; `{:ok, %Subscription{}}` only after StartNotify succeeds |
| `unsubscribe(session, subscription)` | C05 idempotent local closure, same sender StopNotify and listener cleanup |
| `health_check(session)` | `{:ok, %{connected: true, services_resolved: true}}` only from the persistent peer query; baseline one-shot remains probe-required |

`Characteristic.t()` has `service_uuid`, `characteristic_uuid`, `service_path`,
`object_path`, `handle` (integer or nil when absent), `flags` (bounded strings)
and `generation`. Sort the snapshot by service path then characteristic path;
keep unknown flags as bounded strings, never create atoms. Address resolution
requires UUID associations even when an object path is supplied. `Address.new/1`
adds optional `object_path` and `generation`; a generation from discovery must
match. An absent handle is not handle zero. Cursors are 32 lowercase hexadecimal
characters, bound to the session and discovery generation. The native owner retains
at most 1,024 issued tokens. Requests for the same generation and offset reuse the
same token. Admission at capacity evicts the lowest retained generation, then its
lowest offset; current-generation tokens are never evicted. Known tokens from a
retired or invalidated generation fail `:stale_discovery`. Unknown, evicted and
foreign tokens fail `:invalid_cursor` before D-Bus I/O. Any GATT topology change
invalidates the current generation immediately. After either terminal cursor error,
the caller restarts discovery without a cursor. There is no automatic continuation
against a different snapshot.

Value codecs are the finite S01 set; `Value.encode(value, type, options)` and
`Value.decode(bytes, type, options)` return `{:ok, result}` or Error. `:boolean`
accepts only true/false and one 0/1 byte; wrong length, out-of-range numbers and
unknown codec options fail `:invalid_value` before D-Bus admission. A 16-bit UUID
is normalized to its Bluetooth base form, but never selects an application codec.

The P01 evidence executes WBL-F01..F05, F09 and F10 with exact corpus
expectations. It also covers peer address types, ATT handle and generation
edges, malformed D-Bus paths, all integer widths, finite IEEE values and signed
zero, non-finite inputs, Boolean byte strictness, invalid UTF-8, opaque bytes
and the 512/513-byte boundary. It does not establish a live GATT association.

The P02 evidence executes `connect/1`, `discover/2` and `disconnect/1` through
the persistent native owner. It covers typed pages, stable ordering, duplicate
UUID instances, explicit disambiguation, live peer/service association, the
1..64 page limit, 1,024-token ledger, stale/foreign/evicted cursors, snapshot
races and owner death. Borrowed links remain untouched; owned links issue one
Connect and one cleanup Disconnect through the same sender. Read, write, pair,
subscribe and Runtime behavior are accepted only by their later work packages.

The P03 evidence executes `pair/2` with all admitted prompt and decision shapes.
It validates the exact peer, challenge ID, remaining deadline, PIN/passkey bounds
and compatible decision before a native reply. Callback rejection, crash,
timeout, owner loss, foreign prompts and wrong challenge IDs fail closed. Native
registration, Pair and unregistration use one sender; cleanup leaves no Agent
export, pending call or policy worker and never calls CancelPairing, RemoveDevice
or RequestDefaultAgent. Pairing does not claim characteristic authorization,
MITM protection or a newly created bond.

The P04 evidence executes `read/3` and `write/4` through the same persistent
native owner and target association used by discovery. It covers exact byte
envelopes and codecs, 0/512/513-byte boundaries, read/write flags, ambiguous,
stale and mismatched targets, the finite BlueZ error-name table and malformed
responses. Write succeeds only after the request-only WriteValue reply. Local
rejection and queued expiry have no effect; a dispatched write without a valid
acknowledgement has unknown effect and is never retried. The virtual-controller
case independently reads back the acknowledged value.

The P05 evidence executes `subscribe/2` and `unsubscribe/2` through monitored
stream owners. It covers exact characteristic/mode selection, early and repeated
Value changes, typed conversion, sender/path/generation binding, receiver death
or overflow, terminal controls, foreign/stale handles, 64 active streams and
1,000 completed lifetimes without retained tombstones. Cancellation uses the
original sender and StopNotify; a stalled cleanup closes only that sender. The
virtual-controller cases deliver two equal notify values and two confirmed
indicate values, then preserve an independent session when the first closes.

The P06 evidence maps only explicit `:oneshot` and `:gatt` profiles. Known value,
byte-order and stream-mode extensions are validated in context before native
acquisition; unsupported media and security requirements fail rather than being
ignored. Runtime read/write/observe/subscribe calls retain result identity,
typed values, bound routes and one owner deadline. Stream loss, receiver death,
overflow and changed stop Forms release the original native relay. Persistent
health revalidates the original peer and live Connected/ServicesResolved state;
the static capability map does not attest peer state.

Pairing request fields are `capability`, `agent: {module, config}` and optional
`timeout`. The explicit trusted module implements
`Wotex.BLE.Agent.decide(Challenge.t(), config)`. Challenge fields are `id`,
`peer`, `kind`, `value` and `deadline_ms`; kind is `:confirm_passkey`,
`:request_passkey`, `:request_pin`, `:authorize_pairing`, `:authorize_service`,
`:display_passkey` or `:display_pin`. `value` is the integer for confirmation, `%{passkey: integer, entered: 0..6}`
for passkey display, PIN text for PIN display, canonical UUID for service
authorization, and nil for the remaining kinds. Inspect redacts it.
Decision is `:accept | :reject | {:passkey, 0..999999} | {:pin, binary}`; PIN is
1..16 printable ASCII bytes. Only a matching request kind accepts a value reply;
confirmation/authorization/display kinds require an explicit accept/reject.
Unsupported Agent methods or decisions reject pairing. Invoke the policy in a
monitored, deadline-bound worker so it cannot block bridge EOF or cancellation.
A crash/timeout rejects, unregisters this Agent and returns `:pairing_rejected`.
Display acknowledgement is not a claim of user confirmation or MITM security.

Cancellation follows S02's owned-sender rule: reject the pending Agent prompt,
unregister only this Agent, and close this session generation if Pair is still
unresolved. Device1.CancelPairing is excluded because the pinned implementation
can unpair after raced completion. BlueZ may disconnect an initially borrowed
peer when a pending Pair sender disappears; this is a consequence of the explicit
pairing operation, not permission for ordinary borrowed cleanup to disconnect.
No cancellation removes an existing bond or guarantees that Pair had no effect.

Stable D-Bus name mapping is part of the public contract: `NotConnected` becomes
`:disconnected`, `NotPermitted` becomes `:not_permitted`, `NotAuthorized` becomes
`:not_authorized`, `NotSupported` becomes `:not_supported`, `InProgress` becomes
`:busy`, `InvalidValueLength` becomes `:invalid_value_length`, `InvalidOffset`
becomes `:invalid_offset`, and `ImproperlyConfigured` becomes
`:improperly_configured`. `Failed` and unknown names become `:remote_error`.
A policy denial from the selected bus itself becomes `:not_authorized`
with empty details under [B04](WBL.07-native-backend.md#wbl-b04-native-bluez-owner).
A service returning the bus error name gets `:remote_error` with
empty details. Neither response permits a retry or grants authority.
BlueZ names carry the bounded `org.bluez.Error.` prefix in error details; arbitrary
message strings are discarded. S03 fixes the optional wire `error.name` field,
128-byte ASCII identifier limit, and sole public projection `details.dbus_name`. The local phase controls effect: validation
failure is `:none`; submitted write timeout/disconnect is `:unknown`, with no
library retry. Pairing Agent cancellation uses `:pairing_rejected`; connection
loss remains `:disconnected` even during pairing.

## WBL-N02 — Protocol workflow semantics

| Behavior | Required contract | Proof owner |
| --- | --- | --- |
| Service/characteristic addressing and acknowledged procedures | Typed API with live GATT association validation | P01/P02/P04, F01–F05, V03/V05 |
| Notification and indication | Separate peer characteristics, one persistent sender and bounded receiver lifetime | P05/P07, F06–F08, V07–V09/V11 |
| Deterministic fault fixtures | Injected boundary tests and a separate actual BlueZ virtual-controller GATT lane | P07 |
| Slash-delimited topic | Pure `Address.from_topic/1` returning `{:ok, Address.t()}` for exactly two valid UUIDs; otherwise `:invalid_address` | P01, F05 |
| Health/capabilities | Selected-backend operations and actual peer-state query; no exactly-once or application-effect claim | P06/P08 |

BlueZ's cached Value can change after a read as well as a notification or
indication. Therefore every delivered S04 value carries `source:
:bluez_value_change`, requested/effective mode and the bound characteristic
identity. The public stream makes no packet-origin guarantee. Equal consecutive
signals remain two reports; a concurrent read is not a reason to suppress a
signal heuristically. The implementation emits no synthetic initial read. A
read-caused change must not be relabelled as proof of an ATT notification.
This limitation follows the pinned
[GattCharacteristic1 Value and StartNotify API](https://raw.githubusercontent.com/bluez/bluez/2123ab772fbe97d1369fc9e179ea87c3469cf98f/doc/org.bluez.GattCharacteristic.rst).

## WBL-N03 — Required complete software workflow

The P07 fixture starts two virtual LE controllers, private bluetoothd and D-Bus
with no physical HCI device. The peripheral exposes a private test service with
read/write, notify-only and indicate-only characteristics, plus two duplicate
UUID instances. Public API tests must discover and disambiguate them, read exact
bytes `3412`, decode `:uint16` as 4660, acknowledged-write `7856`, and independently
read back 22136. Test data is a package fixture, not a SIG profile claim.

Subscribe to notify-only and indicate-only targets in separate tests. The peer
changes `01` twice; retain both reports, with exact path and source metadata.
Cancellation must leave zero sessions owned by that sender, while a second
independent sender remains subscribed. Indication confirmation is observed at
the virtual peer/BlueZ boundary; the BEAM wrapper never manufactures it. A wrong
path/sender and an old generation deliver zero reports. Add read-caused Value
changes to prove the metadata limitation above. A GATT denial and disconnect
must fail rather than return the last cached value.

Pairing tests use a disposable peer and an explicit decision callback: accept,
reject, timeout and wrong challenge ID. Inspect Agent registration count and
native session count after owner death. Complete this workflow through the
native API first, then the equivalent supported WoT cells. Neither a scripted
D-Bus response nor an ExUnit fake replaces the virtual-controller lane. Pins
remain BlueZ `2123ab772fbe97d1369fc9e179ea87c3469cf98f` and libdbus 1.16.6 from .13. The independent fixture provider is the
compiled GDBus/GIO C++ peer from .13; it never supplies client IPC responses.

The P07 receipt records three consecutive 16/16 runs in each supported BEAM
lane. Each run boots the disposable two-controller guest, executes the public
native and Runtime GATT cases plus lifecycle stress, and finishes with no owned
container, sender, Agent or notification session. Exact read, acknowledged write
and readback values, duplicate instance selection, pairing outcomes, repeated
notify/indicate delivery, indication confirmation, receiver cleanup and owned
link drain are observed at their independent fixture boundaries. This accepts
N03 on Linux ARM64; it does not claim RF behavior or an x86_64 guest run.

## WBL-N04 — Concrete corpus and executable acceptance

[contract-v1.json](../../../../packages/wotex-ble/priv/fixtures/contract-v1.json) is fixture format `1.0.0` with
status `executed`. Its ten cases have asserting owners in the pure and private-bus
native lanes. The broader Vxx rows in .10 remain scenario families; neither a
scenario row nor parseable JSON counts as an executed test.

Each case has a unique `id`, `requirements`, `kind`, `operation`, `input`, and
`expectation`. The expectation uses `operator: "exact"` over a normalized
observation. Pure runners call the named public operation with only `input`;
expectations must never be handed to the implementation or its client adapter.
`bytes_hex` represents exact bytes with lowercase even-length hexadecimal.
Atoms become their names, tuples become arrays, maps have string keys, struct
module names are omitted, and integers retain full precision. A success projects
to `{"ok": value}`; an error projects only the listed stable `code`, `field`
when specified, and `effect`. Unlisted error fields are not asserted by that
fixture; C04 separately requires their type, boundedness and redaction. Byte
values inside output use `{"bytes_hex": "..."}`, never guessed UTF-8.

Lifecycle cases inject the ordered input `events` at explicit relative `at_ms`
using a controllable clock and a scripted backend. An event at the same time
runs in list order. Symbolic handles such as `bus-1`/`sub-1` identify distinct
resources in this test only. In BLE lifecycle inputs, `sender` identifies the
BlueZ service's signal source, while `client_sender` identifies the distinct
application connection that calls StartNotify and StopNotify. Trace and compare
these roles independently. The observation consists of ordered deliveries,
terminal results and backend call/resource counters listed in the expectation.
The runner must inspect real owner state and recorded backend calls to produce
that observation; it must not reproduce the expected state machine inside the
assertion. The trace is an injected contract test, not interoperability evidence.

Add `test/wotex/ble/contract_fixture_test.exs` during P01 and bind each pure
case as its API becomes available; add lifecycle cases in their owning package.
A case without an implementation remains explicitly unexecuted and prevents
accepting its package. Do not check in an always-skipped test or count an ID in
a comment as proof. Final evidence records case ID, fixture SHA-256, executable
test path, command, source revision and result. The selected runner must fail on
unknown fixture format/operation, missing assertion, mismatched output or absent
required peer. Native software workflows below require separate real peer tests.
