# Wotex Zigbee usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-zigbee/specs/catalogue.yaml) says which
parts are implemented.

## Connection

- Configure the coordinator's USB identity and full five-byte firmware version.
  To require one firmware image, add a `Wotex.Zigbee.Firmware` pin and measure
  the device outside the process that is opening the connection.
- Give one process exclusive use of the serial device. `Wotex.Zigbee.open/1` ties
  the connection to its caller; for a shared connection, supervise
  `Wotex.Zigbee.child_spec/2`.
- After a timeout, coordinator reset or USB loss, open a new connection. Old
  handles stay invalid.
- A `Wotex.Zigbee.SerialPort` adapter must release its resources if opening fails,
  and report disconnection. Treat a failed close as cleanup that did not finish.

## Results and events

- `{:ok, reply}` means the coordinator accepted the request. It says nothing about
  delivery, the device's answer or a physical effect.
- Match later events by source, endpoint, cluster, sequence and transaction.
  Check `dropped` before treating a series of events as complete.
- Treat frames, manufacturer names and security flags as untrusted input.
- Keep `:null` values, read failures and undecoded bytes; do not turn them into
  zero or false. Pass full-range attribute IDs to `ZCL.decode_attributes/3` only
  when the cluster definition uses the full range for integers.
- Decode bitmaps as flags in the cluster definition. Preserve unknown bits
  and enum codes. Apply the declared multiplier, divisor and unit before
  comparing a meter total with a previous reading.

## Devices and routes

- Identify devices by IEEE address. A network address is temporary.
- Interview a device before querying its address, and check `outcome` and each
  step's `issues` before adopting the result with `Wotex.Zigbee.Routes`.
- Always keep the latest table returned by `Routes`, `Downlinks` and `Freshness`,
  including the table in an error. Rebind them after reconnecting.
- Send with `send_routed_data/4`, or `send_queued_data/4` for queued messages, so
  that the route is checked at the moment of sending.
- An expired route or late report does not mean that the device is offline.

## Writes, reporting and binding

- Authorize every write, reporting change and binding in your application first.
- Store the request as well as the response, and use
  `Wotex.Zigbee.ZCL.Configuration.observe/5` to match them. A Default Response
  leaves the outcome unconfirmed.
- To disable reporting, set the maximum interval to `0xFFFF`. To restore defaults,
  set the minimum to `0xFFFF` and the maximum to `0`. Both need a change of `0`.
- `Wotex.Zigbee.ZCL.PollControl` uses quarter-seconds, and zero has a different
  meaning in each command.
- A binding can be changed once per device address and operation on each
  connection. The device's reply does not prove that reports will arrive.

## Network changes

- Implement `Wotex.Zigbee.Credentials` to approve each request for a limited time.
  Never put keys in a request, result, log or error.
- In `with_network_key/4`, call the supplied writer once, in the same process, and
  return only its status.
- `permit_join/4` accepts 1–254 seconds; `0` asks to close joining. Watch the
  joining events to learn what happened.
- After `migrate_channel/5` or `rotate_key/5`, reconnect and interview again.
  Failed sends can still have changed the coordinator, so never assume rollback.
- Peer responses after a key rotation do not show which key was used.

## Backup and restore

- Never run two coordinators from one backup, and never restore an old counter
  state.
- Close both connections, keep both devices isolated, and use a separate
  permission for each `Wotex.Zigbee.Continuity` operation.
- Check both `outcome` and `release`. Resolve an uncertain result by hand while
  the devices are offline; do not retry automatically.
- A restore consumes its backup locator.
- If continuity is lost, authorize `rekey_and_reenroll/5` separately.
