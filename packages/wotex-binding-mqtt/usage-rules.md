# Wotex MQTT Binding usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-binding-mqtt/specs/catalogue.yaml)
says which parts are implemented.

## Client adapter

- Implement all four `Wotex.Binding.MQTT.Client` callbacks. The package has no
  client of its own.
- Keep connections, TLS, reconnecting and access rules in your application.
- Use the credential from the execution context for that call only. Do not store it
  in the configuration or in a subscription handle.
- Send raw messages to the subscription owner. Do not decode them first.
- After a reconnect, send `:reconnected` only if the broker kept the session.
  Otherwise send `:session_lost`.

## Forms

- Put only the broker in `href`. Put topics in `mqv:topic` and filters in
  `mqv:filter`.
- Keep the `mqv:` names exactly as the pinned draft spells them. Do not describe
  the draft as a W3C standard.
- Set `"mqv:retain": true` on a Form used to read a Property.

## Results

- A retained value may be old. Do not treat it as a fresh reading.
- `:accepted` means that the client accepted the message, not that a device acted.
  QoS 2 does not change that.
- Decide for yourself when to subscribe again after an owner stops.

## Exact values

- Give `Wotex.Binding.MQTT.JSONProjection` one full topic and a path. Wildcards are
  refused.
- Check a selector with `validate_selector/1`; the schema alone does not cover every
  rule.
- Keep the returned topic, QoS and retained flag. The package cannot tell you when
  the message was received or whether one was missed.
