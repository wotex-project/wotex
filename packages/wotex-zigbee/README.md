# Wotex Zigbee

Talk to a Texas Instruments Zigbee coordinator from Elixir: discover devices,
read and write attributes, and receive reports.

Your coordinator is a USB stick or module running TI's ZNP firmware. It handles
the radio; this package speaks its serial protocol and gives you typed requests,
results and events. It supports the CC26x2 SDK 2.30.00.34 interface.

> [!NOTE]
> The code is tested against a scripted serial peer. It has not yet been
> qualified with a physical coordinator or device. The
> [completion plan](../../docs/packages/wotex-zigbee/plans/wotex-zigbee-completion.md)
> lists what remains.

Wotex Zigbee 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

## Connect to a coordinator

```elixir
{:ok, config} =
  Wotex.Zigbee.Config.new(
    serial: Wotex.Zigbee.Serial.CircuitsUART,
    device_id: "coordinator-usb-serial-number",
    expected_version: {2, 0, 3, 2, 0},
    serial_options: [vendor_id: 0x0451, product_id: 0x16A8]
  )

{:ok, handle} = Wotex.Zigbee.open(config)
{:ok, _} = Wotex.Zigbee.active_endpoints(handle, 0x1234, 1_000)
{:ok, %{events: events, dropped: 0}} = Wotex.Zigbee.drain_events(handle, 32)
:ok = Wotex.Zigbee.close(handle)
```

Replace the USB identity and version with your coordinator's. Opening fails if
either does not match, so a different stick plugged into the same port is never
used by mistake. `Wotex.Zigbee.Serial.CircuitsUART` works on macOS and Linux;
for other hardware, implement `Wotex.Zigbee.SerialPort`.

`open/1` links the coordinator process to the caller, and the connection closes
when the caller exits. In an application, supervise `Wotex.Zigbee.child_spec/2`
and get the handle with `Wotex.Zigbee.handle/1`.

The version check does not prove which firmware image is installed. If you need
that, pass a `Wotex.Zigbee.Firmware` pin and measure the device yourself.

## Replies and events

A Zigbee request finishes in stages, and each stage tells you something different:

| You receive | It means |
| --- | --- |
| `{:ok, reply}` from a call | The coordinator accepted the request |
| An `:aps_confirm` event | The coordinator reported the delivery status |
| An `:af_incoming` or `:zdo_*` event | A device answered or reported |

Collect events with `drain_events/2`. The queue holds 128 by default; when it
fills up, new events are dropped and counted in `dropped`. Check that count
before treating a series of reports as complete.

None of these events proves who sent a message or what the device physically
did. A reply saying "on" is the device's claim, not a measurement.

## Discover a device

Network addresses change when a device rejoins. The eight-byte IEEE address does
not, so identify devices by that. An interview checks the IEEE address behind a
network address, then reads the device's endpoints and basic attributes:

```elixir
alias Wotex.Zigbee.{Interview, Routes}

{:ok, request} =
  Interview.new(peer_ieee: peer_ieee, route_address: 0x1234, source_endpoint: 1)

{:ok, %{outcome: :complete} = result} = Wotex.Zigbee.interview(handle, request, 5_000)

now = System.monotonic_time(:millisecond)
{:ok, routes} = Routes.new(result.owner_epoch)
{:ok, routes} = Routes.adopt(routes, result, now, :timer.hours(1))
```

`Wotex.Zigbee.Routes` remembers which network address belongs to which device
and for how long. Keep the latest table that each function returns, including
the one in `{:error, error, routes}`, which records an address conflict. After
reconnecting, call `Routes.rebind/2` and interview the device again.

Interview a device before you send any other request to its address. An address
that was already queried or interviewed on this connection is refused with
`:correlation_exhausted`; reconnect to interview it again. `source_endpoint` must
already be registered on the coordinator.

## Read an attribute

```elixir
alias Wotex.Zigbee.{DataRequest, ZCL}

# ManufacturerName (0x0004) from the Basic cluster (0x0000)
{:ok, payload} = ZCL.read_attributes([0x0004], 7, :client_to_server)

{:ok, request} =
  DataRequest.new(
    peer_ieee: peer_ieee,
    route_address: 0x1234,
    source_endpoint: 1,
    destination_endpoint: 1,
    cluster: 0x0000,
    transaction: 1,
    correlation_id: "read-manufacturer",
    data: payload
  )

{:ok, _} = Wotex.Zigbee.send_routed_data(handle, routes, request, 1_000)
```

The answer arrives as an `:af_incoming` event. Pass it to `Routes.resolve/3` to
find the device, then decode `event.payload` with `ZCL.decode_attributes/3`.
Match the source, endpoint, cluster and sequence number to your request; the
package does not pair them for you. A `:null` value means that the device has no
valid reading.

## Other tasks

| To | Use |
| --- | --- |
| Write attributes or configure reporting | `Wotex.Zigbee.ZCL.Configuration` |
| Notice when expected reports stop | `Wotex.Zigbee.Freshness` |
| Queue messages for sleepy devices | `Wotex.Zigbee.Downlinks` |
| Answer a sleepy device's check-in | `Wotex.Zigbee.ZCL.PollControl` |
| Bind a cluster to a device or group | `Wotex.Zigbee.change_binding/4` |
| Read network and coordinator details | `Wotex.Zigbee.inspect_network/2` |

`Freshness` can tell you that a report is late. It cannot tell you that a device
is offline, because sleepy devices are quiet by design.

## Change the network

These operations affect every device on the network. Each one checks the current
network first and asks your `Wotex.Zigbee.Credentials` adapter for permission.

| To | Use | Afterwards |
| --- | --- | --- |
| Open or close joining, for up to 254 seconds | `permit_join/4` | The connection stays open |
| Move to another channel | `migrate_channel/5` | The connection closes |
| Replace the network key | `rotate_key/5` | The connection closes |

After moving channels or replacing the key, reconnect and interview your devices
again. The results cover only the devices you listed: a sleepy device that
missed the change can be left behind. A key rotation always reports `activation:
:unconfirmed`, because the coordinator cannot show which key is in use.

Your adapter holds the network key. The package never returns it, stores it or
includes it in a result.

## Back up and restore

> [!CAUTION]
> Restoring an old backup can reset the network's security counters, and running
> two coordinators from the same backup breaks the network. A valid checksum does
> not make a backup safe to restore.

TI provides no safe restore procedure for this firmware, so neither does this
package. `Wotex.Zigbee.Continuity` supplies the checks around a storage adapter
that you write and qualify for your exact firmware. If those checks fail, the
fallback is a new network key and joining every device again. Read
`Wotex.Zigbee.Continuity` and the
[persistence review](../../docs/packages/wotex-zigbee/decisions/pinned-sdk-persistence.md)
before you start.

## When something fails

- Every operation has a deadline, up to the `timeout_ms` you set in
  `Wotex.Zigbee.Config` (5,000 by default, 60,000 at most). If it expires after the
  request was sent, the connection closes, so a late answer cannot be mistaken
  for the next one.
- Unplugging the coordinator, or a coordinator reset, also closes the connection.
  Old handles then return `:stale_handle` or `:coordinator_lost`.
- The package never retries, reconnects, forms a network or resets the
  coordinator. Those decisions are yours.

## Development

Run commands from the repository root:

```console
mix pkg wotex-zigbee test test/wotex/zigbee/owner_test.exs
mix check.fast --package wotex-zigbee
mix pkg wotex-zigbee check --no-retry
mix bench --package wotex-zigbee
```

The [specification catalogue](../../docs/packages/wotex-zigbee/specs/catalogue.yaml)
records what is implemented; the specifications beside it define the exact
protocol behavior.

## License

Apache-2.0. The package archive includes the license text.
