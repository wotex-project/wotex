# Wotex Matter usage rules

These rules describe the controller and finite exposed bridge profile under
the completed Matter specification and delivery contract.
The package catalogue records implementation status separately.

- Start the first-party native controller only with explicit executable,
  fabric, node, trust, credential and controller-storage configuration. The
  package ships no controller binary and starts none on dependency load.
  When setting the local UDP `listen_port`, reserve a distinct port in
  1 through 65535 for each live controller. Omission keeps SDK allocation.
- Use typed endpoint, cluster, attribute, Event and command paths. Do not infer
  topology from display labels; obtain bounded topology from descriptor reads.
- Use the specified attribute read/write, command invoke, batch path read,
  Event read and endpoint-discovery operations with exact per-path results.
- Keep commissioning and commissioning-window operations separate from Form
  execution. Redact onboarding material and never commission as a side effect
  of a failed interaction.
- Supervise attribute and Event subscriptions. Resubscription is opt-in, and
  continuity plus persisted controller state remain consumer-owned.
- Treat commissioning, writes and commands as non-idempotent unless stronger
  device evidence exists. A successful Matter status is not proof of physical
  effect or authority for another operation.
- Give the bridge its own owner, pinned executable, private configuration,
  credentials, store and network ports. Qualify the clocks and minimum rate
  for each deployment. Preserve endpoint identities and retire removed IDs.
- Export only approved Things. Reject self-discovery and cyclic routes
  through other bridges. Authorize each principal, fabric, path and operation
  before ExposedThing dispatch. Reassess authority after recommissioning.
- Submit approved observations explicitly from the connection owner and
  check their receipts. Never feed reports back into commands. If a
  submitted mutation loses its channel, keep the outcome unknown and
  reconcile with fresh evidence before authorizing another operation.
