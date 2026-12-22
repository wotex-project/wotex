# Wotex HTTP Binding usage rules

Rules for code that calls this package. They cover the whole specification; the
[catalogue](https://github.com/wotex-project/wotex/blob/main/docs/packages/wotex-binding-http/specs/catalogue.yaml)
says which parts are implemented.

## Setup

- Write a `Wotex.Binding.HTTP.Client`. The package contains no HTTP client.
- Get the profile, configuration and transport from `Wotex.Binding.HTTP`.
- Use only the operations and methods that the README lists, or the method in the Form.

## In the client

- Handle DNS, TLS, proxies, redirects, connection pools and reconnecting yourself.
- Check every address before you connect, also after a redirect.
- Use the credential for one request. Do not store it, log it or put it in a result.
- Return `{:error, :timeout}` when the deadline passes.

## Results

- A successful response means that the server answered, not that a device moved.
- Do not repeat or redirect a write or an Action unless your application knows that it is
  safe.

## Streams

- Start the subscription through Wotex Runtime, under your supervisor.
- Send complete `Wotex.Binding.HTTP.SSE.Event` values to the owner.
- Report a lost session. Events can be missed or repeated after a reconnect.
