# Wotex Runtime usage rules

These rules describe the completed contract defined by WRT.01–WRT.06 and its
completion contract. The package catalogue records implementation status
separately.

- Construct `Wotex.Runtime.ConsumedThing` and `Wotex.Runtime.ExposedThing` from
  a validated Thing Description, an explicit binding profile and an explicit
  transport.
- Supply request identity, absolute deadline and credentials through the
  documented context boundary. Never retain credentials in a Thing
  Description, Form, request, result, telemetry event or public error.
- Treat Form and binding-profile selection as deterministic compatibility
  matching, not authorization or endpoint policy.
- Keep inbound policy and schema admission outside ExposedThing dispatch. An
  invalid route must invoke no handler, and handler failures remain explicit.
- Treat a successful exchange as a protocol result, not canonical Property
  truth, proof of an Action effect or authority for another operation.
- Supervise subscription child specifications, bound receiver overload and
  close handles through the specified lifecycle. Runtime provides no durable
  recovery or exactly-once remote cleanup.
- For optional implementations, supply the installed registration, exact
  deployment, current policy and consumer-owned generation. Revalidate each
  admission against fresh inputs before execution. Fence the old generation
  until its resource cleanup is confirmed. Keep an uncertain write or Action
  outcome separate from that cleanup and never replay it automatically.
- Serialize `Lifecycle.replace/3` with request admission. Reserve each new
  generation once, including across restarts. Route only ready instances
  and retain the original generation for work already accepted.
- Before a native start, compare the driver's independent observations and
  the owner's pinned plan with `Plan.revalidate_native/3`. Keep the verified
  deployment immutable through execution.
- Keep update verification and durable version state in the consumer.
  Serialize the final version check with publication of the approved
  receipt. Keep the last complete record readable during a failed update.
- In an executor, check `Codec.validate_request/3` before passing the bytes,
  metadata or Call to another process. Check current admission and the
  remaining budget again before dispatch and reply acceptance.
- For a process codec, pass the remaining budget and raw bytes to
  `Codec.Wire.encode_request/5` before advancing the sequence. Use
  `Codec.Wire.feed_one/2` for one expected reply. Stop the generation on a
  framing error and check correlation before accepting a complete reply.
- Run each trusted BEAM decoder under its own local Task.Supervisor with
  one child. Supply a nondecreasing clock of one kind throughout each
  call. Return promptly from clock and admission callbacks. Both consume
  the initial request budget and the caller cannot interrupt them.
  Include only the current descriptor and instance identities in
  executor errors, or omit both. A typed decoder result grants no authority.
