# Wotex BLE usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-ble/specs/catalogue.yaml)
says which parts are implemented.

## Connections

- Choose the client yourself: `Wotex.BLE.BlueZ` on Linux or `Wotex.BLE.CoreBluetooth`
  on macOS.
- Pass the path and SHA-256 of both native programs from your build.
- Choose `connection: :owned` or `:borrowed` on Linux.
- Keep the calling process and the `owner` alive until `connect/1` returns.
- After `:cleanup_timeout`, assume that the native program may still hold the device.
- On macOS, use a new `generation` for every connection, including after sleep. Keep
  peripheral identifiers out of anything you share.

## Finding characteristics

- Find a characteristic with `discover/2`, and use its address only in that session.
- Do not choose one by name or position. Check the service too, because a UUID can appear
  more than once.

## Reading and writing

- State the `value_type`, and `byte_order` when it is not little-endian.
- After an `effect: :unknown` error, read the value before writing again. The package
  does not retry or read back.
- Use `write_mode: :without_response` only when you mean to. Its result says that the
  write was queued, not that it arrived.

## Subscriptions

- Match messages on `subscription.reference`, and cancel with the same session.
- Do not expect an initial value, and do not drop repeated equal values.
- On macOS, cancelling during another operation may close the whole session.

## Pairing

- Answer every pairing question in your `Wotex.BLE.Agent`. Reject what you do not
  recognize.
- Never log PINs or passkeys.
- A paired device is not automatically allowed to do anything.
