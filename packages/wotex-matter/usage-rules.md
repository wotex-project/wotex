# Wotex Matter usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-matter/specs/catalogue.yaml)
says which parts are implemented.

## Controller

- Build the controller program yourself and pass its path and SHA-256. The package
  contains no program and starts none when it is loaded.
- Keep the storage directory. Create it once, then open it with
  `storage_mode: :open_existing`.
- Give each running controller its own `listen_port` from 1 to 65535, or leave it out and
  let the SDK choose.

## Reading and writing

- Address attributes, commands and events by number. Do not guess a device's structure
  from its name; use `discover_endpoints/3`.
- Check the result of each path in a batch. Some can fail while others succeed.
- Do not repeat a failed write or command automatically. With `effect: :unknown`, read
  the current state first.
- Status 0 means that the device accepted the request, not that it had a physical effect
  or that anything else is allowed.

## Adding devices

- Add a device only when a person or your own rules ask for it, never as a reaction to a
  failed read or write.
- Treat PINs, pairing codes and QR codes as passwords.

## Subscriptions

- Supervise the receiving process.
- Resubscribing is off unless you ask for it. Changes during an interruption are lost.

## Bridge

- Give the bridge its own owner, program, private configuration, credentials, storage and
  ports.
- Check the clocks and the minimum clock rate for each place where you run it.
- Keep endpoint numbers across restarts, and never reuse the number of a removed Thing.
- Offer only Things that you approved. Leave out the bridge itself and routes that return
  to it through another bridge.
- Check the caller, fabric, path and operation before you run a request. Check again
  after the bridge joins a new fabric.
- Report values from the process that owns the connection and check the receipts. Never
  turn a report into a command.
- If the connection is lost during a change, treat the result as unknown and read the
  current state before you allow another change.
