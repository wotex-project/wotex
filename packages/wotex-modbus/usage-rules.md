# Wotex Modbus usage rules

These rules describe the completed WMB.01–WMB.11 contract. The package
catalogue records implementation status separately.

- Open the owned Modbus TCP connection with an explicit numeric host, port,
  unit identifier and finite deadline. Do not share its socket outside the
  package.
- Use only functions 1, 2, 3, 4, 5, 6, 15 and 16 through validated commands.
  Specify zero-based offset, quantity or values and keep the command's unit
  identifier authoritative.
- Serialize exchanges through the owned connection so MBAP transaction
  identifiers and responses remain correlated and bounded.
- Specify scalar kind, register width, byte order and word order for conversion;
  raw registers contain no semantic type information.
- For the optional packed-decimal projection, register the exact
  `Wotex.Modbus.RegisterCodec` contract and configuration schema. Supply width,
  byte/word order, sign convention and scale explicitly. Decoded values are
  inert; the projection grants no connection or write authority.
- For process decoding, start one supervised Host per qualified driver.
  Supply the exact admitted Plan. Clock and policy callbacks consume the
  startup budget and must return promptly. Wait for ready before decoding.
  Submit bounded bytes and flat metadata through
  `Wotex.Runtime.Codec.decode/5` one request at a time. Overlapping calls
  return `overloaded` without queuing. Readiness and stop each admit one
  outstanding call per Host. A submitted stop survives caller exit. Keep the grant
  fenced on unconfirmed cleanup.
  Size both handshake frames and include LF in every frame budget.
  A local frame refusal leaves the sequence available. A returned
  decimal must reconstruct the exact requested registers. Treat a
  mismatch as a terminal protocol fault.
  Reference codecs supply no operating-system enforcement.
- Never automatically retry a write. A timeout may leave effect unknown, and a
  protocol acknowledgement does not prove physical state.
- Authentication, encryption, polling, Modbus RTU and application device policy
  are outside the final WMB contract.
