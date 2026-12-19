# Wotex BLE usage rules

These rules describe the completed WBL.01–WBL.07 contract and the explicit
WBL.08 write-mode interface. The package catalogue records implementation status
separately.

- Use the first-party persistent BlueZ client with an explicit peer, bus,
  native executable and guardian identity. Choose owned or borrowed link
  lifecycle explicitly. Keep the local owner and initiating caller alive
  through startup. A BlueZ close timeout leaves cleanup unconfirmed.
  Loading the package starts no transport.
- Select CoreBluetooth explicitly on macOS with its own Peer, fresh generation,
  system pairing policy and verified native artifacts. Keep the owner and
  caller alive through discovery. Choose permission-request policy explicitly
  and keep private peripheral identifiers out of portable profiles.
  Retain discovered route tokens when UUIDs repeat. Supervise explicit notification
  receivers, preserve `corebluetooth_value_update` metadata and cancel with the
  same session. Cancellation may close the generation while a point operation
  occupies native control. Sleep/wake ends the generation; explicitly reopen with
  a fresh generation and current policy after resume.
- Discover a bounded connected-peer snapshot and retain its generation. Do not
  infer a characteristic from display names, UUID alone or discovery order,
  and reject stale discovery addresses.
- Perform typed reads and acknowledged writes with explicit value type, byte
  order and deadline. Keep the owner and active caller alive. A lost
  connection can leave the write effect unknown. A write has no automatic
  readback or retry.
- Select `write_mode: :without_response` explicitly for a persistent BlueZ
  command. Preserve its native queue evidence and Runtime `:accepted` status;
  it supplies no ATT acknowledgement, readback or physical completion. Unsupported
  mode/backend or missing current MTU refuses without mode substitution.
- Route every pairing decision through the supplied `Wotex.BLE.Agent`. Reject
  unsupported methods, policy timeout or policy failure, and keep challenge
  values out of ordinary request and error data.
- Supervise notification subscriptions, preserve distinct Value changes and
  close with the matching sender and generation. Do not synthesize an initial
  read or claim exactly-once delivery.
- A BlueZ acknowledgement or bond does not authorize another operation or prove
  a physical effect. The consumer owns policy, credentials and canonical state.
