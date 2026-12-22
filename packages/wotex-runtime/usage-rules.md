# Wotex Runtime usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-runtime/specs/catalogue.yaml)
says which parts are implemented.

## Calling Things

- Build `ConsumedThing` from a checked Thing Description, binding profiles and
  transports. There is no default transport.
- Give every request an ID and a deadline.
- Return credentials only from your `Wotex.Runtime.Credentials` module. Never put them
  in a Thing Description, context, result, log or error.
- A matching Form means that the call is possible, not that it is allowed.
- A successful result does not prove that a device acted.
- Do not retry a write or Action unless repeating it is safe.

## Subscriptions

- Start the returned child specification under your own supervisor.
- Limit the receiver's mailbox with `max_queue_length` and `overflow`.
- Expect gaps. Runtime does not store or replay missed values.

## Offering Things

- Check the caller, their permission and the input before calling
  `ExposedThing.dispatch/5`.
- An unknown route calls no handler. Return its error to the caller.

## Installed components

These apply only if you use `Wotex.Runtime.Implementation`.

- Check admission again with current inputs immediately before running a component.
- Before starting native code, call `Plan.revalidate_native/3` with what the driver
  actually found on disk, and do not change those files while it runs.
- Handle `Lifecycle.replace/3` and new requests one at a time. Use each generation
  number once, even after a restart.
- Send requests only to an instance that is ready. Work already accepted stays with the
  old one, which must be confirmed stopped before its replacement uses the same store.
- Never repeat a write whose outcome is unknown, even after cleanup succeeds.
- Verify updates and store version numbers yourself. Compare versions and publish the
  approved receipt as one step, and keep the previous record if an update fails.

## Decoders

These apply only if you use `Wotex.Runtime.Codec`.

- In an executor, call `Codec.validate_request/3` before passing data to another
  process. Check admission and remaining time again before sending and before accepting
  the reply.
- With `Codec.Wire`, encode with the remaining time before advancing the sequence
  number. Use `feed_one/2` when you expect one reply. After a framing error, stop that
  decoder.
- Give each `Codec.Beam` decoder its own local `Task.Supervisor` with
  `max_children: 1`. It is not a sandbox, so use it only for code you trust.
- Use a clock that never goes backwards, and return quickly from clock and admission
  callbacks: their time counts and cannot be interrupted.
- An executor error names the current descriptor and instance, or neither.
