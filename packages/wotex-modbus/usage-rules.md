# Wotex Modbus usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-modbus/specs/catalogue.yaml)
says which parts are implemented.

## Connections

- Pass a numeric IP address, port, unit ID and timeout.
- Close each session with `disconnect/1`, and do not use its socket directly.
- Keep Modbus on a protected network. The protocol has no login or encryption.

## Requests

- Count from 0 in `Wotex.Modbus` functions and in `Wotex.Modbus.Command`. Forms count
  from 1 unless `modv:zeroBasedAddressing` is `true`.
- State the number type, byte order and word order. Registers do not say what they hold.
- Never retry a write automatically. After `effect: :unknown`, read the value first.
- A successful reply does not prove that the equipment acted.
- Schedule polling in your application.

## Packed decimals

- Give `Wotex.Modbus.RegisterCodec` the width, byte order, word order, sign and scale.
  It does not guess.
- Register it with `Wotex.Runtime.Codec` yourself.

## Decoding in another program

These apply only to `Wotex.Modbus.RegisterCodec.Host`.

- Start one supervised Host for each driver, with the approved Plan.
- Call `Host.await_ready/1` before decoding. Return quickly from clock and policy
  callbacks, because their time counts.
- Send one request at a time through `Wotex.Runtime.Codec.decode/5`. A second one gets
  `overloaded`; it does not wait.
- Frame limits include the final newline.
- After a `protocol_fault`, start a new Host. If cleanup could not be confirmed, do not
  reuse its resource.
- The driver must isolate the program. The Host and the reference decoders do not.
