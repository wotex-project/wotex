# Wotex BACnet usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-bacnet/specs/catalogue.yaml)
says which parts are implemented.

## Connecting

- Choose the client yourself. `Wotex.BACnet.IPv4` starts its own BACnet stack and limits
  incoming traffic.
- With `Wotex.BACnet.BACstack`, start and stop the BACstack client yourself, turn off its
  retries and state how it limits incoming traffic.
- Open one session for each device.

## Reading and writing

- Give the object, Property, array index, priority and timeout yourself where they matter.
- Give every value that you write its BACnet type.
- Never repeat a write automatically after a timeout. Read the value first.
- An acknowledgement means that the device accepted the write, not that anything moved.

## Finding devices

- Treat an answer to `who_is/3` as a claim. Check the address before you connect.
- An answer never changes where the current session sends requests.

## Subscriptions

- Give a lifetime, and choose whether to renew it.
- Supervise the receiving process and handle the error message that ends a subscription.
- Use `profile(:ip_cov)` only with a client that limits incoming traffic.

## Not supported

- Do not use this package for BACnet/SC, MS/TP or BBMD.
