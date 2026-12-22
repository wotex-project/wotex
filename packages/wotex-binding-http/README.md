# Wotex HTTP Binding

Use Things over HTTP and Server-Sent Events with the HTTP client that you already have.

[![Hex.pm](https://img.shields.io/hexpm/v/wotex_binding_http.svg)](https://hex.pm/packages/wotex_binding_http)
[![HexDocs](https://img.shields.io/badge/docs-hexdocs-blue.svg)](https://hexdocs.pm/wotex_binding_http)
[![CI](https://github.com/wotex-project/wotex/actions/workflows/ci.yml/badge.svg)](https://github.com/wotex-project/wotex/actions/workflows/ci.yml)
[![License](https://img.shields.io/hexpm/l/wotex_binding_http.svg)](https://github.com/wotex-project/wotex/blob/main/packages/wotex-binding-http/LICENSE)

A Thing Description says which address, method and headers belong to each Property, Action
and Event. This package turns that into HTTP requests for your client, and turns the
responses back into values.

It does not include an HTTP client. You write a small adapter, and your application keeps
control of connections, TLS, passwords, redirects and retries.

## Installation

Wotex HTTP Binding 0.1 supports Elixir 1.18.4 with Erlang/OTP 27.3.4.18 through
Elixir 1.20.2 with Erlang/OTP 29.0.4, the minimum and current toolchain lanes
in [`tooling/packages.yaml`](https://github.com/wotex-project/wotex/blob/main/tooling/packages.yaml).

```elixir
def deps do
  [
    {:wotex_binding_http, "~> 0.1"}
  ]
end
```

## Write the adapter

This one uses `:httpc`, which comes with Erlang. Add `:inets` and `:ssl` to
`extra_applications` in your `mix.exs`:

```elixir
defmodule MyApp.HTTPClient do
  @behaviour Wotex.Binding.HTTP.Client

  alias Wotex.Binding.HTTP.{Request, Response}
  alias Wotex.Runtime.Context

  @methods %{"GET" => :get, "PUT" => :put, "POST" => :post, "DELETE" => :delete}

  @impl true
  def request(request, credential, config) do
    options = [timeout: timeout(request, config), autoredirect: false]

    with {:ok, method} <- Map.fetch(@methods, Request.method(request)),
         {:ok, {{_, status, _}, headers, body}} <-
           :httpc.request(method, message(request, credential), options, body_format: :binary) do
      Response.new(status, for({name, value} <- headers, do: {"#{name}", "#{value}"}), body)
    else
      :error -> {:error, :unsupported_method}
      {:error, :timeout} -> {:error, :timeout}
      {:error, _} -> {:error, :request_failed}
    end
  end

  # :httpc is not used for streams here. See "Follow changes" below.
  @impl true
  def subscribe(_request, _credential, _owner, _config), do: {:error, :not_supported}

  @impl true
  def close(_handle, _config), do: :ok

  defp message(request, credential) do
    {types, headers} =
      Enum.split_with(Request.headers(request), fn {name, _} -> name == "content-type" end)

    headers =
      for {name, value} <- authorization(credential) ++ headers,
          do: {String.to_charlist(name), String.to_charlist(value)}

    url = String.to_charlist(Request.uri(request))

    case {Request.body(request), types} do
      {nil, _} -> {url, headers}
      {body, [{_, type}]} -> {url, headers, String.to_charlist(type), body}
      {body, []} -> {url, headers, ~c"application/octet-stream", body}
    end
  end

  defp authorization({:bearer, token}), do: [{"authorization", "Bearer " <> token}]
  defp authorization(nil), do: []

  # The time left for this call, but never more than your own limit.
  defp timeout(request, config) do
    deadline = Request.deadline(request)

    now =
      if is_struct(deadline, DateTime),
        do: DateTime.utc_now(),
        else: System.monotonic_time(:millisecond)

    # Without a deadline this is :infinity, which sorts after every number.
    min(Context.remaining_ms(deadline, now), config.timeout)
  end
end
```

`credential` is whatever your Runtime credential module returned; the shapes here are an
example. Use it for this one request only. Do not store or log it, and do not put
passwords in the configuration.

Then tell Wotex Runtime to use the adapter:

```elixir
alias Wotex.Binding.HTTP

{:ok, profile} = HTTP.profile()

{:ok, config} =
  HTTP.config(
    client: {MyApp.HTTPClient, %{timeout: 5_000}},
    headers: [{"user-agent", "my-app"}],
    max_response_bytes: 1_048_576
  )

profiles = [profile]
transports = %{http: HTTP.transport(config)}
```

The [`wotex_runtime` README](https://hexdocs.pm/wotex_runtime) shows how to use a Thing
with these.

### Before you use it with addresses you do not control

A Thing Description can contain any address, including one inside your own network. This
package checks that an address is well formed, not that it is safe. In your adapter:

- Check the host, and every IP address it resolves to, before you connect.
- Check again for each redirect, or do not follow redirects.
- Send a password or token only to the server it is meant for.
- Stop reading when a response is larger than `Request.max_response_bytes/1`. `:httpc`
  cannot do this easily: it reads the complete response first.

## Which request is sent

| Operation | Method | Body |
| --- | --- | --- |
| `readproperty` | `GET` | None |
| `writeproperty` | `PUT` | JSON, required |
| `invokeaction` | `POST` | JSON, or none |
| `queryaction` | `GET` | None; uses the address from the Action's result |
| `cancelaction` | `DELETE` | None; uses the address from the Action's result |
| `observeproperty`, `subscribeevent` | `GET` | None; opens a stream |
| `unobserveproperty`, `unsubscribeevent` | No request | Closes the stream |

A Form can choose another method with `htv:methodName`, and add headers with
`htv:headers`. Passwords, connection settings and the host cannot be set there.

`nil` as Action input is sent as JSON `null`. To send no body, use
`Wotex.Binding.HTTP.empty_body()`.

## Follow changes

Forms with `"subprotocol": "sse"` use Server-Sent Events. For these, your adapter's
`subscribe/4` opens the connection and sends each event to `owner`:

| Send to `owner` | When |
| --- | --- |
| `{:wotex_transport_frame, event}` | An event arrived, as a `Wotex.Binding.HTTP.SSE.Event` |
| `{:wotex_transport_status, :reconnected}` | You reconnected and missed nothing |
| `{:wotex_transport_status, :session_lost}` | The server no longer has the subscription |
| `{:wotex_transport_status, :transport_down}` | You cannot continue |

Close the connection when `owner` exits, even if you are still connecting.

Your application receives
`{:wotex_runtime, subscription_id, {:ok, data, metadata}}` for each event, or an error if
the data is not valid JSON or is too large.

For a complete adapter with streaming, see
[`ReqClient`](https://github.com/wotex-project/wotex/blob/main/packages/wotex-lab/lib/wotex/lab/adapters/http/req_client.ex)
in Wotex Lab. It also shows the address checks above.

## Errors

Errors are `Wotex.Binding.HTTP.Error` values. `class` says whether another try could help:

| `class` | Cause | Try again? |
| --- | --- | --- |
| `:timeout` | Status 408, or your client returned `{:error, :timeout}` | Possibly |
| `:rate_limited` | Status 429 | Possibly, later |
| `:unavailable` | Status 502, 503 or 504, or your client failed | Possibly |
| `:protocol` | The response was not what the Form promised | No |
| `:permanent` | Anything else | No |

Only repeat an operation that is safe to do twice. After a failed `POST`, the device may
already have acted. Errors never contain your client's own error, because that may
include a password.

## Standards

The mapping follows [dated versions](../../docs/packages/wotex-binding-http/standards-baseline.md)
of the W3C documents. This is not a claim of conformance with a W3C profile.

## Development

Run commands from the repository root. The tests need no server.

```console
mix pkg wotex-binding-http test test/wotex/binding/http/form_test.exs
mix check.fast --package wotex-binding-http
mix pkg wotex-binding-http check --no-retry
```

| Read | For |
| --- | --- |
| [Operations](../../docs/packages/wotex-binding-http/http-operation-inventory.md) | Every operation and how it is tested |
| [Client and streams](../../docs/packages/wotex-binding-http/client-lifecycle-inventory.md) | What an adapter must do when things fail |
| [Limits and security](../../docs/packages/wotex-binding-http/limits-security-inventory.md) | Sizes, deadlines and what your adapter must check |
| [Example application](../../docs/packages/wotex-binding-http/reference-consumer-inventory.md) | How the published package is tested |

## License

[Apache-2.0](https://github.com/wotex-project/wotex/blob/main/packages/wotex-binding-http/LICENSE)
