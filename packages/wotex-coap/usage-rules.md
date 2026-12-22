# Wotex CoAP usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-coap/specs/catalogue.yaml)
says which parts are implemented.

## Connections

- Choose UDP, DTLS or OSCORE yourself. The package never falls back to a less secure
  one.
- Pass a numeric IP address and a timeout.
- Close each session with `disconnect/1`.
- Open a separate session for each subscription.

## Requests

- Use `get/3`, `post/4`, `put/4` and `delete/3`. They check the request before sending.
- Check `code` in the reply. A CoAP error response still arrives as `{:ok, message}`.
- Do not retry a write whose error has `effect: :unknown`.
- `discover/2` only lists links. Decide for yourself which ones to follow.

## Subscriptions

- Match messages on `subscription.reference`.
- Handle `{:error, error}`: it means that the subscription has ended.
- Cancel with the same session and subscription value that you started with.

## Security

- Create credentials with `Wotex.CoAP.Security.new/1`, and do not log their source.
- Never copy, restore or share an OSCORE `context_store`.
- Build the OSCORE program explicitly. Compiling or loading the package does not
  download or start anything.

## Meaning

- A reply shows that the device answered. It does not prove that something physical
  happened.
