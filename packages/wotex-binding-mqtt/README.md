# Wotex MQTT Binding

Use Things over MQTT with the MQTT client that you already have.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_binding_mqtt.svg)](https://hex.pm/packages/wotex_binding_mqtt)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_binding_mqtt)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_binding_mqtt.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-binding-mqtt/LICENSE)

A Thing Description says which broker and topic belong to each Property, Action and
Event. This package turns that into publish, read and subscribe commands for your
client, and turns the replies back into values.

It does not include an MQTT client. You write a small adapter, and your application
keeps control of the connection, TLS, passwords and reconnecting.

## Installation

Wotex MQTT Binding 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [{:wotex_binding_mqtt, "~> 0.1"}]
end
```

## Write the adapter

Implement four callbacks around your client. `MyApp.Broker` stands for the module
that owns your connection:

```elixir
defmodule MyApp.MQTTClient do
  @behaviour Wotex.Binding.MQTT.Client

  alias Wotex.Binding.MQTT.{Command, Delivery}

  @impl true
  def publish(command, _context, config) do
    MyApp.Broker.publish(config.connection, Command.topic(command), Command.payload(command),
      qos: Command.qos(command),
      retain: Command.retain?(command)
    )
  end

  @impl true
  def read(command, timeout, _context, config) do
    with {:ok, message} <-
           MyApp.Broker.read_retained(config.connection, Command.filters(command), timeout) do
      delivery(message)
    end
  end

  @impl true
  def subscribe(command, owner, _context, config) do
    MyApp.Broker.subscribe(config.connection, Command.filters(command), fn message ->
      with {:ok, delivery} <- delivery(message),
           do: send(owner, {:wotex_transport_frame, delivery})
    end)
  end

  @impl true
  def unsubscribe(subscription, _command, _context, config) do
    MyApp.Broker.unsubscribe(config.connection, subscription)
  end

  defp delivery(message) do
    Delivery.new(message.payload,
      topic: message.topic,
      qos: message.qos,
      retain: message.retained
    )
  end
end
```

Then tell Wotex Runtime to use it:

```elixir
alias Wotex.Binding.MQTT
alias Wotex.Binding.MQTT.{Transport, TransportConfig}

{:ok, mqtt} =
  TransportConfig.new(MyApp.MQTTClient, %{connection: MyApp.Broker},
    read_timeout: 2_000,
    max_payload_bytes: 262_144
  )

profiles = [MQTT.profile()]
transports = %{mqtt: {Transport, mqtt}}
```

The third callback argument carries the credential for that one call. Do not store
it, and do not put passwords in the configuration.

### After a reconnect

Tell each subscription owner what happened to its MQTT session:

| Send to the owner | When |
| --- | --- |
| `{:wotex_transport_status, :reconnected}` | The broker kept the session and its subscriptions |
| `{:wotex_transport_status, :session_lost}` | The session is new or had expired |

After `:session_lost` the owner stops, because the broker no longer knows about the
subscription. Your supervisor decides whether to subscribe again. If the adapter
does not report a lost session, the subscription goes quiet without an error.

## Describe the Thing

Put the broker in `href`, and the topic in its own field:

```json
{
  "href": "mqtts://broker.example:8883",
  "op": ["readproperty", "observeproperty"],
  "contentType": "application/json",
  "mqv:retain": true,
  "mqv:qos": "1",
  "mqv:filter": "things/properties/temperature"
}
```

| Operation | Sends | Topic field |
| --- | --- | --- |
| Read or observe a Property, subscribe to an Event | `subscribe` | `mqv:filter` |
| Write a Property, invoke an Action | `publish` | `mqv:topic` |
| Stop observing or subscribing | `unsubscribe` | `mqv:filter` |

- Filters may use `+`, `#` and MQTT 5 shared subscriptions. Topics may not.
- `mqv:qos` is 0, 1 or 2 and defaults to 0.
- `mqv:controlPacket` is optional, but must match the table if present.
- An `href` with a topic path, query or user name is refused.

## What the results mean

- **Reading a Property** returns the broker's retained message, so the Form needs
  `"mqv:retain": true`. The value can be old: MQTT does not say when it was sent.
- **Writing or invoking** returns `:accepted`. The broker has the message, but the
  device may not have acted on it.
- **Observing** sends `{:wotex_runtime, id, {:ok, value, metadata}}` to your receiver.
  The metadata has the topic, QoS and retained flag.

Errors are `Wotex.Binding.MQTT.Error` values. `class` says whether a retry could
help (`:timeout`, `:unavailable`, `:protocol` or `:permanent`). They never contain
your client's own error, because that may include a password.

## Exact numbers

JSON decoding normally turns decimals into floats. When that matters, use
`Wotex.Binding.MQTT.JSONProjection` to pick one field from a message with every
digit kept.

## Standards

The mapping follows a [dated draft](../../docs/packages/wotex-binding-mqtt/provenance/mqtt-binding-draft-2026-07-01.md)
of the W3C MQTT binding, which can still change. This is not a conformance claim.

## Development

Run commands from the repository root. No test needs a broker.

```console
mix pkg wotex-binding-mqtt test test/wotex/binding/mqtt/mapping_test.exs
mix check.fast --package wotex-binding-mqtt
mix pkg wotex-binding-mqtt check --no-retry
```

The specifications define the [client port](../../docs/packages/wotex-binding-mqtt/specs/WBM.01-values-and-client-port.md)
and the [Runtime transport](../../docs/packages/wotex-binding-mqtt/specs/WBM.03-runtime-transport.md).
Report vulnerabilities through the
[security policy](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-binding-mqtt/security.md).

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-binding-mqtt/LICENSE).
