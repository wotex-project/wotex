# Wotex OPC UA usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-opcua/specs/catalogue.yaml)
says which parts are implemented.

## Connecting

- Build the client and guardian programs with the build task, and pass the path and
  SHA-256 of both.
- Configure the endpoint, security policy, certificates and login yourself. Never choose
  what to trust from a name that the server displays.
- Keep the session in a process that lives as long as you need it. It closes when that
  process ends.

## Reading, writing and calling

- Give every value that you write its OPC UA type.
- Do not choose a node by its display name; use its node ID.
- Do not repeat a failed write or call automatically. After a timeout or a lost
  connection, read the current value first.
- A Good status means that the server accepted the request, not that a machine moved.

## Browsing

- Use a persistent session to read long lists page by page.
- Read a page's continuation to the end or release it. It works only in the session that
  created it.

## Subscriptions

- Supervise the receiving process and handle the error message that ends a subscription.
- Unsubscribe before you close the session.

## Errors

- Match on the fields of `Wotex.OPCUA.Error`, not on its message.

## Actions and Events

- Select `:interactions` explicitly. Supply a validated Thing Description,
  approved Object and Method ids, ordered argument pairs and namespace URIs
  to `Wotex.OPCUA.Interactions.new/2`. Replace routes with the description.
- Check both the declared DataSchema and the exact Variant kind. A rejected
  input opens no Session. A result outside the output DataSchema leaves
  the effect unknown even after a Good status.
- Use a persistent SignAndEncrypt client. Never retry a Call with unknown
  effect. A notification alone cannot verify the effect.
- Supervise Event subscriptions, check sequence and position, and stop
  on continuity loss. Close each subscription before replacing it.
