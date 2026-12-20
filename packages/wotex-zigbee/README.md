# Wotex Zigbee

Wotex Zigbee 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

Wotex Zigbee provides an explicit host boundary for a TI ZNP network
co-processor. It frames Monitor/Test serial traffic, negotiates the exact
firmware version, sends a small admitted set of ZDO and AF requests, and
delivers bounded asynchronous indications. It also encodes finite ZCL global
attribute reads, writes and reporting configuration, and decodes their
responses and attribute reports.

The package does not form a Zigbee network, keep network keys, or infer a
device's physical state. Consumers supply hardware identity, network custody,
device profiles, policy and supervision. No process or serial port starts when
the package is loaded.

## Supported host profile

- TI CC26x2 SDK 2.30.00.34 ZNP interface and bundled Monitor/Test API
  SWRA198 revision 1.14, with 115200 baud, 8-N-1, optional RTS/CTS.
- Exact five-byte `SYS_VERSION` admission before a handle is returned.
- `ZDO_IEEE_ADDR_REQ`, `ZDO_NODE_DESC_REQ`, `ZDO_ACTIVE_EP_REQ`,
  `ZDO_SIMPLE_DESC_REQ` and `AF_DATA_REQUEST` with
  bounded payloads and one outstanding synchronous request.
- Separate asynchronous ZDO, AF confirmation and AF incoming events. Active
  endpoint, IEEE identity, node and simple descriptor replies decode into
  typed, finite values pinned to the selected Monitor/Test revision.
  A successful synchronous reply proves NCP acceptance, not delivery.
- ZCL global Read Attributes encoding and bounded Read Attributes Response
  and Report Attributes decoding for catalogued scalar and short string types.
  Revision 8 non-values remain null with their original bytes; full-range
  numeric attribute definitions require explicit decoder policy.
- Inert ordinary Write Attributes, Configure Reporting and Read Reporting
  Configuration requests with bounded scalar values and explicit intervals.
  Source-matched responses preserve per-record outcomes and raw evidence.
- `Wotex.Zigbee.interview/3` matches expected IEEE identity, node and endpoint
  descriptors, then reads selected Basic attributes under one overall deadline.
  Discovery uses the ordinary endpoint subset of ZigBee document 05-3474-21
  and Basic read selection follows ZCL document 07-5123 revision 8.
  Ordered results retain partial issues and distinct NCP/APS/ZCL observations.
- `Wotex.Zigbee.DataRequest` keeps EUI-64 identity and caller correlation with
  a bounded AF request. Only the current route and ZNP-defined fields are
  transmitted.
- `Wotex.Zigbee.Routes` explicitly adopts complete interviews into a bounded
  consumer-owned IEEE ledger. Guarded AF sends and source resolution check
  epoch, custody expiry and route; rejoin and conflicts stay visible.
- Explicit `ZDO_BIND_REQ` and `ZDO_UNBIND_REQ` workflows check current source
  custody and retain NCP admission separately from a matched source/status
  callback. IEEE and group destinations use the exact SDK's fixed MT layout.
- Explicit `UTIL_GET_DEVICE_INFO` and `ZDO_EXT_NWK_INFO` inspection retains
  coordinator identity, capability/state bytes, associated routes and
  PAN/extended PAN, parent and channel metadata under one owner deadline.
- Explicit local permit-join/closure uses fresh expected-network readings and
  a consumer credential custody port, with finite authorization and duration.
  NCP admission and separately queued joining-state indications stay distinct.
- Explicit channel migration checks network and peer custody, authorizes through
  the consumer port, and retains target-channel metadata and per-peer Basic
  observations with partial outcomes. Dispatch ends the owner after observation.

- Explicit key rotation uses separately authorized update and switch phases,
  a one-use private key writer, three metadata snapshots and per-peer Basic
  observations. Activation remains unconfirmed pending independent evidence.

`Wotex.Zigbee.Serial.CircuitsUART` is the included macOS/Linux serial adapter.
It uses `Circuits.UART` and requires the coordinator's USB serial number,
vendor ID and product ID. It refuses missing or ambiguous identities and
rechecks the selected port after opening. Nerves targets can use the same
adapter when their serial driver and USB metadata are available. The consumer
still supplies and qualifies the exact NCP firmware; no firmware ships here.

```elixir
{:ok, config} =
  Wotex.Zigbee.Config.new(
    serial: Wotex.Zigbee.Serial.CircuitsUART,
    device_id: "coordinator-usb-serial-number",
    expected_version: {2, 0, 3, 2, 0},
    serial_options: [vendor_id: 0x0451, product_id: 0x16A8]
  )

{:ok, handle} = Wotex.Zigbee.open(config)
{:ok, admission} = Wotex.Zigbee.active_endpoints(handle, 0x1234, 1_000)
{:ok, %{events: events, dropped: dropped}} = Wotex.Zigbee.drain_events(handle, 32)
:ok = Wotex.Zigbee.close(handle)
```

The identity, USB IDs and version tuple above are illustrative. Configure the
exact values of the selected device and firmware. The network address in the
example is a transient route, not durable device identity. The adapter does
not create a network or reconnect automatically after USB loss.

The example uses version-only admission. To require a particular image,
construct `{:ok, pin} = Wotex.Zigbee.Firmware.new(verifier_pid, sha256)` and
include `firmware: pin` in the configuration. Supply the approved image's
32 raw digest bytes. An independent local consumer process receives
`{:zigbee_firmware, challenge}` after each successful version exchange.
Use a trusted measurement of the actual device and reply within the original
startup deadline. A verifier can refuse with
`Wotex.Zigbee.Firmware.reply(challenge, :unavailable)`.

```elixir
observation = %{device_id: observed_id, version: observed_version, sha256: measured_digest}
:ok = Wotex.Zigbee.Firmware.reply(challenge, {:ok, observation})
```

`Wotex.Zigbee.firmware/1` returns the live epoch's startup identity. A
`nil` digest means version-only admission. Matching the configured tuple
does not measure an image. Qualify the measurement procedure separately.

For AF traffic, construct `Wotex.Zigbee.DataRequest` with an interviewed
eight-byte peer IEEE address, current `route_address`, endpoints, cluster,
transaction, opaque `correlation_id` and finite `data`. Pass it to
`Wotex.Zigbee.send_routed_data/4` with the current adopted route table; keep
the request to correlate later indications. An immediate reply reports NCP
admission only. Keys do not belong in this request. `send_data/3` remains
available when the consumer separately enforces route custody.

`Wotex.Zigbee.ieee_address/3` and `node_descriptor/3` query a known unicast
route under a finite timeout. Drain their later typed Events separately from
NCP admission and correlate them under the consumer's interview policy.
IEEE bytes and descriptor claims do not authenticate a device. The owner
refuses undeclared or modified command frames before serial I/O and invalidates
its epoch on a malformed synchronous response.

For a full bounded inspection, construct `Wotex.Zigbee.Interview` with
`peer_ieee`, `route_address` and an already registered `source_endpoint`, then
call `Wotex.Zigbee.interview/3`. The default admits at most 16 advertised
endpoints and selects ZCLVersion, ManufacturerName, ModelIdentifier and
ClusterRevision from profile `0x0104` endpoints with Basic in the input
cluster list. The owner requests each ordinary endpoint (1 through 240)
once. It retains duplicates and flags a descending list, an invalid
application endpoint (0 or 255) or a special assignment (241 through 254)
as partial. The result retains per-record errors. Unrelated indications
remain in the ordinary event queue. Inspection never retries, joins or
configures the device.

After reviewing a complete result, use `Wotex.Zigbee.Routes.new/2` with its
`owner_epoch` and `Routes.adopt/4` with the result, monotonic milliseconds and
a finite lifetime. The lifetime begins at the identity observation, not at
adoption. Retain the latest returned table, including the third element of
`{:error, error, table}` when adoption quarantines a route conflict. A newer
interview can replace the same IEEE's route. Forgetting one conflicting peer
does not make another claim current.

`Routes.resolve/3` returns the unchanged Event alongside its current peer
record. It checks owner epoch, expiry and observation ordering; it does not
authenticate a report or upgrade the NCP security flag. When replacing an
owner, call `Routes.rebind/2` and obtain a fresh interview before using retained
routes. Supply the current table to guarded sends: old immutable snapshots
cannot observe later consumer decisions. Custody expiry does not declare a
sleepy device offline.

`Wotex.Zigbee.ZCL.decode_attributes/3` distinguishes failed read status,
standard non-value (`:null`), ordinary value and unsupported type. It retains
original bytes for successful records. Its third argument selects numeric
attribute IDs whose adopted cluster/manufacturer definition uses the full
range, including the otherwise reserved encoding. Keep that policy explicit;
the codec does not infer device semantics. Unsupported widths retain the
remaining opaque payload without guessing later record boundaries.

For an explicitly authorized write or reporting change, use
`Wotex.Zigbee.ZCL.Configuration.write_attributes/4`,
`configure_reporting/4` or `read_reporting/4`. Each returns an inert request
with `payload` for a `DataRequest`. Retain both values, send through the
current route table, and use `Configuration.observe/5` with the later source
Event and monotonic milliseconds. It checks payload, custody, endpoints,
cluster and ZCL header context and returns ordered peer-reported outcomes.
Retain actual dispatch, NCP admission and APS confirmation separately. The
consumer owns a finite correlation window and distinct transaction/sequence
context; matching alone does not establish dispatch or prevent replay.

Configure-send records specify `report_direction: :send`, `id`, `type`,
`min_interval_s` and `max_interval_s`, plus integer `change` for analog types.
Configure-receive records specify `report_direction: :receive`, `id` and
`timeout_s`. Maximum `0xFFFF` disables reporting; minimum `0xFFFF` with maximum
zero restores defaults. Both modes require analog change zero. Ordinary
maximum zero retains change-based reporting. Binding destinations, cluster
limits and battery policy belong to the consumer. A Default Response leaves
records unconfirmed, even with success status. Inspect partial issues before
accepting outcomes; construction and observation never retry or bind.

An interview needs a route with no earlier ZDO query in that owner epoch.
The owner retains at most 128 queried routes and retires Basic transaction
and sequence bytes from a 256-byte window. Reuse or exhaustion is explicit;
consumers may negotiate a new serial owner without resetting the network.
Timeout after dispatch or caller death closes the owner. Serial adapter
callbacks must return within the operation budget; the owner cannot preempt
a blocking callback. Consumer table ownership, authorization and physical
firmware/endpoint qualification remain separate.

Startup shares one deadline across serial open, version write and negotiation.
A late port is closed before requesting the version, and a late reply cannot
produce a handle. A shorter `Owner.ready/2` wait can shorten that budget.
Caller-owned opening retains the original deadline and caller monitor through
handle handoff and links before delivering the handle. Normal or abnormal
caller exit closes that owner; copying the handle does not transfer its
lifetime. Use `Wotex.Zigbee.child_spec/2` for consumer supervision. Linked
adapter loss also fails pending operations and attempts cleanup once.
Negotiating caller loss ends ownership. Open/write/close callback faults
become redacted errors. An acquired port receives one close attempt; explicit
close reports a serial error when the adapter does not acknowledge cleanup.
An adapter that fails before returning a port owns its own acquired resources.

For consumer-approved queued downlinks, create `Wotex.Zigbee.Downlinks.new/2`
for the current owner epoch and enqueue a complete `DataRequest` with
monotonic time and finite lifetime. Retain every returned queue. Overflow
refuses new entries; use `expire/2` to remove expired requests explicitly.
When qualified consumer policy permits a delivery attempt, `take/5` selects
a bounded peer FIFO against current custody and returns ready, expired and
refused entries separately. Retain its queue before calling
`Wotex.Zigbee.send_queued_data/4` with a ready receipt and current route table.
The receiver preserves the supplied absolute deadline through mailbox waits.
Retain NCP/APS/ZCL outcomes separately and allocate fresh correlation context.
Selection never infers check-in, wakefulness, delivery or offline status and
never retries or retargets a request.

`Wotex.Zigbee.ZCL.PollControl` recognizes a finite revision 8 Check-in and
builds explicit Check-in Response, Fast Poll Stop and long/short poll interval
commands. The arguments are quarterseconds; `quarterseconds_to_ms/1` converts
them exactly. Zero Check-in Response timeout selects the server's default;
it does not grant an unlimited host window. Put authorized command bytes in a
`DataRequest` separately. `observe_checkin/3` retains the source Event under
current custody and bounds the host response window from its observation.
The window and any Default Response prove no wakefulness or delivery.
Qualify binding destinations, optional server limits and battery policy;
construction and observation never send a response automatically.

For expected packet cadence, arm a `Wotex.Zigbee.Freshness.Policy.report/1`
or `checkin/1` in a `Wotex.Zigbee.Freshness` table for the current owner epoch.
Supply raw IEEE identity, remote/local endpoints, a qualified
`expected_interval_ms` and optional `grace_ms`; reports also select cluster,
attribute ID, type and header context. Reports can use `:on_change`; either
stream can use `:disabled`, with zero grace and no periodic deadline. Observe
actual source-checked Events with `Freshness.observe/4`, then evaluate
`snapshot/2` using explicit monotonic milliseconds. Retain every returned
table, including snapshots. Delayed consumption uses the owner's original
observation time. Nulls renew packet cadence while retaining unavailable data;
duplicate, wrong-type and opaque records do not renew it. A late window proves
no offline state, wakefulness or physical Property truth. Explicit owner
rebind clears current receipts, preserves bounded history and requires fresh
custody. Cadence inspection neither polls nor attempts a queued delivery.

After authorizing and qualifying a binding destination, construct
`Wotex.Zigbee.Binding.new/1` with explicit `operation: :bind` or `:unbind`,
raw eight-byte `peer_ieee`, current `route_address`, `source_endpoint`,
`cluster`, `target` and opaque `correlation_id`. The target is
`{:ieee, raw_eight_bytes, endpoint}` or `{:group, group_id}`. Pass the inert
request and current route table to `Wotex.Zigbee.change_binding/4`.
`Wotex.Zigbee.Binding.Result` retains the request, NCP admission and matched
peer Event under one deadline bounded by custody expiry. An early callback
cannot override NCP rejection. A peer status proves no future report delivery,
power-policy suitability or physical effect; this callback carries no security
flag or echoed binding fields.

The exact SDK parser uses a 23-byte MT request in both modes, including six
zero address-padding bytes and endpoint zero for groups. This resolves a
disagreement in the revision 1.14 document's variable-width usage grid.
The defined callbacks omit the ZDO transaction byte, so each route/operation
pair is retired on dispatch or valid callback observation for the owner epoch.
At most 256 pairs are retained; reuse fails with `correlation_exhausted` and
new pairs at capacity fail with `overload`. A fresh owner and fresh source
custody are required for reuse. This host fence does not establish radio
freshness. Timeout or caller loss after dispatch closes the owner without
resetting the network. Interview, reporting and Check-in observation never
create a binding automatically.

Call `Wotex.Zigbee.inspect_network/2` for a bounded pair of coordinator/device
and network metadata readings. `Wotex.Zigbee.Network.Snapshot` preserves each
complete payload, decoded value and owner observation time. The first reading
includes raw coordinator IEEE, short address, capability bits, device state
and at most 64 associated routes. The second includes short address, state,
PAN/extended PAN, parent addresses and channel using the exact SDK layout.
Unknown bits, reserved/uninitialized values and duplicate routes stay visible.

`:observed` means both replies were obtained within the deadline; `:matching`
or `:changed` compares their short address and device state. These sequential
readings supply no atomic network image, credential or counter continuity,
commissioning admission or reachability proof. A failed device status stops
inspection with a partial result. Timeout or loss retains available readings
and closes the owner after dispatch. Unrelated AREQs remain in the bounded
queue. Inspection reads no keys, opens no joining and changes no configuration.

`Wotex.Zigbee.permit_join/4` is the explicit local joining seam. Construct
`Wotex.Zigbee.PermitJoin` with the expected coordinator IEEE, extended PAN,
PAN, channel, duration, TCSignificance byte and host correlation. Zero requests
closure; 1–254 seconds requests a finite window. Remote/broadcast targets and
255 are unsupported. The owner reads fresh metadata before every request,
checks that expected network and calls an explicit `Wotex.Zigbee.Credentials`
adapter through its opaque consumer-owned handle. The consumer qualifies
resident keys/counters, Trust Center policy, install-code support and any
insecure enrollment fallback. Keys and counters are never returned to this API.

The credential adapter's finite monotonic horizon reserves the requested
duration before dispatch and can shorten the original deadline. It must return
within the supplied budget. Known expiry, denial or mismatch before the joining
write leaves the owner usable; loss or timeout with an outstanding command
ends its epoch. `Wotex.Zigbee.PermitJoin.Result` retains available readings and
NCP admission. Drain management responses and local duration-change indications
separately, preserving their owner time/sequence and dropped-event count.
Those fields carry no request token, so a prior response cannot confirm a
later close. Admission alone proves no open/closed window or secure enrollment;
physical timing, closure and security remain qualification requirements.

`Wotex.Zigbee.migrate_channel/5` is the explicit channel-change seam. Supply
`Wotex.Zigbee.ChannelMigration` with the expected network, a different channel,
a qualified settling delay, one per-peer observation budget and 1–32 peers.
Each selected peer declares raw IEEE, current route and local/Basic server
endpoints. Supply the current `Wotex.Zigbee.Routes` table and an explicit
credential custody port. The adapter must qualify firmware network-manager
support, current update-ID headroom and administrative pacing, resident
security and the delay against the installed broadcast delivery timer.

The owner checks fresh network metadata, authorizes, sends one broadcast with
a local copy, waits once and checks the target local channel. It then reads
Basic ZCLVersion once per selected peer with fresh AF/ZCL tokens. The horizon
reserves settling time for dispatch and bounds observations. Source/header
matching, NCP admission, APS confirmation and ZCL records remain separate in
`Wotex.Zigbee.ChannelMigration.Result`. A missing application response may
remain partial while a later peer responds; an unanswered SREQ closes the
epoch because its reply has no independent correlation token.

`observed_cohort` covers only the requested cohort. It proves no whole-network
migration, independently verified peer radio channel, sleepy-device delivery
or key/counter continuity. The SDK's reply reports the local-copy send status;
it proves no broadcast delivery, even when nonzero. Any administrative
dispatch ends the owner after observations. Reopen and adopt fresh custody
before further traffic. The workflow performs no rollback, retry, rekey,
factory reset or mass re-enrollment.

`Wotex.Zigbee.rotate_key/5` takes the handle, credential port, current route
table, an inert `Wotex.Zigbee.KeyRotation` request and finite timeout. Build
that request with expected coordinator IEEE/extended PAN/PAN/channel, current
sequence `0..254`, integer next sequence `current + 1`, qualified
`distribution_ms` and `settle_ms` (`1..30,000` each), per-peer timeout
(`1..60,000`), `1..32` peers in the migration shape and host correlation.
The consumer qualifies the exact firmware/build flags, active sequence,
fresh key, security/distribution policy, counters, pacing and both delays.

The credential adapter authorizes `:update` and `:switch` separately against
fresh network metadata. Its optional `with_network_key/4` obtains the new key
privately and invokes the supplied one-use writer synchronously in the owner
process, then returns `:ok` only after successful dispatch. The writer takes
16 nonzero/non-FF octets, cannot dispatch twice or survive callback return,
and rejects foreign processes. No key enters public requests/results or owner
state; transient serial bytes still require private adapter handling.
Authorization-only adapters refuse key rotation. Callback faults are redacted.

One update, distribution delay, fresh inspection/authorization, switch,
settling delay and fresh inspection precede per-peer Basic observations.
Dispatch reserves the qualified delays within the shortened caller/custody/
authorization budget. `KeyRotation.Result` preserves three snapshots, both
admissions and every selected peer. The SDK may change its local alternate key
or schedule a switch despite send failure. Any key-write attempt closes this
owner after available observations; no retry, rollback or counter reset occurs.
`observed_cohort_after_switch` covers Basic responses only. `activation` remains
`:unconfirmed` because neither metadata nor those responses identify the active
key or establish counter continuity. Qualify activation independently, then
reopen and adopt fresh custody before further traffic.

### Offline backup and restore

There is no built-in TI restore procedure. The reviewed SDK saves key/counter
items separately, can defer saving, and applies a build-dependent restart
increment. Those operations establish no atomic snapshot, current counter
high-water or exclusion of another live coordinator. Raw NV reads/writes,
address mutation and reset cannot bypass the ordinary command boundary.
A supported backend needs an exact qualified firmware/build and complete
private-state, isolation and counter procedure; a valid checksum is insufficient.
The [persistence review](../../docs/packages/wotex-zigbee/decisions/pinned-sdk-persistence.md)
records the source inputs and remaining evidence.

`Wotex.Zigbee.Continuity` supplies the transaction checks for a separately
qualified consumer adapter. This offline profile requires the same hardware
model and revision, installed firmware and security policy, closed joining,
install codes and unique link keys for up to 256 peers. Use a consumer
custody process. Obtain an independent, operation-specific permission for
each attempt and close the serial owners before reserving either device.

```elixir
alias Wotex.Zigbee.Continuity
alias Wotex.Zigbee.Continuity.{Profile, Store}

{:ok, source} = Profile.new(expected_profile)
{:ok, store} = Store.new(adapter, private_handle)

case Continuity.backup(store, source, permission, 5_000) do
  {:ok, %{outcome: :stored, release: :confirmed, backup: locator}} -> {:stored, locator}
  {:ok, receipt} -> {:reconcile_offline, receipt}
  {:error, error} -> {:invalid, error}
end
```

Store the locator separately from the privately sealed image. Supply the
exact current locator and target profile to
`Wotex.Zigbee.Continuity.restore/5`. Only the target serial identity may
differ. The adapter must independently fence both devices, authenticate the
snapshot and keep durable high-water records. It must commit the same stage
once and reread the actual offline state. A successful restore consumes the
locator. No automatic import, activation, retry or rollback occurs.

If continuity is lost, obtain separate authorization for
`Wotex.Zigbee.Continuity.rekey_and_reenroll/5`. This recovery requires a
different extended PAN, fresh network key and empty peer inventory.
Re-enrollment is still pending. Never automatically open joining or resume
traffic on either coordinator. Reconcile ambiguous outcomes under isolation.

## Development

Run commands from the repository root:

```console
mix pkg wotex-zigbee test test/wotex/zigbee/owner_test.exs
mix check.fast --package wotex-zigbee
mix pkg wotex-zigbee check --no-retry
mix bench --package wotex-zigbee
```

The [specification catalogue](../../docs/packages/wotex-zigbee/specs/catalogue.yaml)
records the implemented and outstanding portions of WZG.01–WZG.03. The
[completion plan](../../docs/packages/wotex-zigbee/plans/wotex-zigbee-completion.md)
describes the remaining network and hardware evidence.

## License

Apache-2.0. The package archive includes the license text.
