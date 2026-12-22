# Wotex CoAP

Talk to small devices over CoAP, the lightweight cousin of HTTP that many sensors
use.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_coap.svg)](https://hex.pm/packages/wotex_coap)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_coap)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_coap.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-coap/LICENSE)

You can read and write resources, follow changes as they happen and ask a device what
it offers. Connections can be plain UDP or encrypted with DTLS or OSCORE. Use the
client directly, or let Wotex Runtime use it for Things described with CoAP Forms.

## Installation

Wotex CoAP 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through Elixir
1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_coap, "~> 0.1"}
  ]
end
```

## Read and write

```elixir
{:ok, session} = Wotex.CoAP.connect(host: "127.0.0.1", port: 5683, timeout: 3_000)

{:ok, links} = Wotex.CoAP.discover(session, %{})
{:ok, reading} = Wotex.CoAP.get(session, "/temperature")
{:ok, reply} = Wotex.CoAP.put(session, "/target", "21", content_format: 0)

:ok = Wotex.CoAP.disconnect(session)
```

- `host` must be an IP address. Look names up yourself, so that you decide which
  addresses are allowed.
- `reading.payload` is the raw body, and `reading.code` is the CoAP response code. A
  `4.04 Not Found` is still a reply, so it arrives as `{:ok, message}`.
- `timeout` covers the whole call, including retransmissions and large bodies.
- A session handles one request at a time and closes when the process that opened it
  stops.

Large bodies are split into blocks and put together for you, up to 1 MiB.

## Follow changes

```elixir
{:ok, session} = Wotex.CoAP.connect(host: "127.0.0.1", port: 5683, timeout: 3_000)
{:ok, subscription} = Wotex.CoAP.subscribe(session, "/temperature")
reference = subscription.reference

receive do
  {:wotex_coap, ^reference, {:ok, message, _metadata}} -> message.payload
  {:wotex_coap, ^reference, {:error, error}} -> error
after
  5_000 -> :no_change
end

:ok = Wotex.CoAP.unsubscribe(session, subscription)
```

The first message is the current value. Later ones arrive when the device reports a
change, and late or out-of-order reports are dropped. The subscription renews itself
when the current value expires; pass `renew: false` to turn that off.

A session with a subscription is used only for that subscription. Open another one
for other requests.

## Encrypt the connection

| Protection | `connect/1` options | Notes |
| --- | --- | --- |
| None | `scheme: :coap` (default) | For trusted networks only |
| DTLS, shared key | `scheme: :coaps, security: security` | DTLS 1.2 |
| DTLS, certificates | `scheme: :coaps, security: security` | Checks the server's certificate and revocation lists |
| OSCORE | `security: security, native_backend: backend` | Protects messages even through proxies |

Create `security` with `Wotex.CoAP.Security.new/1`:

```elixir
{:ok, security} =
  Wotex.CoAP.Security.new(
    mode: :dtls_psk,
    identity: "gateway-1",
    key: :crypto.strong_rand_bytes(32)
  )
```

Printing this value does not show the key.

OSCORE needs a small native program that you build once:

```console
mix wotex.coap.native.build --workspace /absolute/empty/directory
```

Pass the program and the manifest it creates as
`native_backend: %{executable: path, manifest: path}`. OSCORE also keeps a counter on
disk, at `context_store`. Never copy or restore an old version of that file: reusing a
counter value breaks the encryption.

## Errors

Errors are `Wotex.CoAP.Error` values without keys or addresses. Before retrying a
write, look at `effect`: `:unknown` means that the device may already have received it.
The package does not send it again as a new request.

A successful reply means that the device answered, not that something moved or
switched on.

## Use it with Wotex Runtime

Give Runtime `Wotex.CoAP.Transport` and one of these profiles:

| Profile | For |
| --- | --- |
| `Wotex.CoAP.profile()` | Reads, writes and Actions over UDP |
| `Wotex.CoAP.profile(:udp_observe)` | The same, plus observing and Events |
| `Wotex.CoAP.profile(:dtls)` | Everything over DTLS |
| `Wotex.CoAP.profile(:oscore)` | Everything over OSCORE |

Values may be JSON, UTF-8 text or raw bytes. A Form can set `cov:method`; without it,
reading uses GET, writing uses PUT and an Action uses POST. The `cov:` terms come from
a W3C draft that can still change.

## Not supported

Multicast, extended tokens and Group OSCORE.

## Development

Run commands from the repository root. The default tests need a C compiler,
`pkg-config` and the OpenSSL development files.

```console
mix pkg wotex-coap test test/wotex/coap/codec_test.exs
mix check.fast --package wotex-coap
mix pkg wotex-coap check --no-retry
mix native.lint --package wotex-coap
mix native.test --package wotex-coap
```

To also test against libcoap and Eclipse Californium, build the test programs and
run them. This needs network access and Java, taken from `PATH` or `WOTEX_COAP_JAVA`:

```console
mix pkg wotex-coap wotex.software.build --workspace /absolute/empty/directory
mix pkg wotex-coap wotex.software.run --workspace /absolute/empty/directory
```

| Read | For |
| --- | --- |
| [Implemented profile](../../docs/packages/wotex-coap/specs/WCO.03-implemented-profile.md) | Exact protocol behavior |
| [Large bodies](../../docs/packages/wotex-coap/specs/WCO.04-blockwise.md) | Block sizes and limits |
| [Runtime integration](../../docs/packages/wotex-coap/specs/WCO.07-wotex-integration.md) | Forms, profiles and errors |
| [Native build](../../docs/packages/wotex-coap/specs/WCO.08-native-build-and-software-evidence.md) | Tools, platforms and test programs |
| [Test evidence](../../docs/packages/wotex-coap/provenance/executable-evidence.md) | What was run, where and when |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-coap/LICENSE).
