defmodule Wotex.Binding.HTTP.Client do
  @moduledoc """
  Connects this package to the HTTP library that you use.

  This package makes requests and reads answers, but opens no connections. You implement this
  behaviour with the library of your choice. The README has a complete example for `:httpc`.

  ## Before you connect

  - Check that you may connect to the address from `Request.uri/1`. A valid URI is not
    permission.
  - Check every IP address that the name gives you, and the proxy if there is one.
  - Do both again for each redirect. Send the credential only to servers that it is meant for.
  - Stop reading when an answer or URI is longer than the limits in the request. This package
    cannot see whether you do.

  The second argument of `request/3` and `subscribe/4` is the credential for this call. Do not
  save, log or return it, or keep it in a process. Do not put a credential in the client
  configuration.

  You also decide about TLS, connection pools, deadlines and connecting again.

  ## Subscriptions

  Read the stream of Server-Sent Events and send each event to `owner`:

  | Message | Meaning |
  | --- | --- |
  | `{:wotex_transport_frame, %Wotex.Binding.HTTP.SSE.Event{}}` | A new event |
  | `{:wotex_transport_status, :reconnected}` | The connection was lost and is back; no subscription was lost |
  | `{:wotex_transport_status, :session_lost}` | The server no longer has the subscription |
  | `{:wotex_transport_status, :transport_down}` | You cannot continue |

  Do not decode the data. The owner process does that with
  `Wotex.Binding.HTTP.Transport.decode_frame/3`.

  After the last two messages the subscription stops with a `:shutdown` reason. Your supervisor
  decides whether to start it again.

  Monitor `owner` before you open the connection, and close the connection when it ends. This
  is also needed while `subscribe/4` is still running: until it returns, this package does not
  know about the connection and cannot close it.

  ## Errors

  Return your own reason. Callers get a general error, so your reason does not leak. Only
  `:timeout` has a special meaning: it can be tried again.
  """

  alias Wotex.Binding.HTTP.{Request, Response}

  @typedoc "The options for your client, without passwords."
  @type config :: term()

  @typedoc "Credential material valid only for the duration of one callback invocation."
  @type credential :: term()

  @typedoc "Identifies one open SSE connection. Only your client knows what is in it."
  @type handle :: term()

  @typedoc "Runtime subscription process that receives frames and status messages."
  @type owner :: pid()

  @doc """
  Executes one finite HTTP request.

  `request` contains the method, absolute target, validated fields, encoded
  body, deadline, admission limits, and interaction identity. `credential` is
  intentionally not part of that value and may be used only while performing
  this call. `config` is the non-secret value supplied when the binding was
  configured.

  Read the matching clock, derive the remaining budget with
  `Wotex.Runtime.Context.remaining_ms/2`, and cancel transport work when that
  budget expires. Return a validated `Wotex.Binding.HTTP.Response` containing
  the complete body, or an implementation-specific error reason. Report
  deadline expiry as `{:error, :timeout}`. Do not return or retain the credential
  in either branch.
  """
  @callback request(Request.t(), credential(), config()) ::
              {:ok, Response.t()} | {:error, term()}

  @doc """
  Opens one Server-Sent Events response and transfers its lifecycle to the caller.

  The client validates the HTTP exchange at its own transport layer, parses SSE
  framing, and sends `{:wotex_transport_frame, event}` to `owner` for each
  dispatched `Wotex.Binding.HTTP.SSE.Event`. On success it returns both an
  opaque connection `handle` and the handshake response. The handle must
  identify only this connection so a later `close/2` cannot affect another
  subscription.

  The credential has the same ephemeral rules as `request/3` and must never be
  captured by a connection process or stored with the returned handle.
  Monitoring `owner` before a pending connection can outlive it, including
  cleanup if `owner` exits before this callback returns, remains the client
  implementation's responsibility.
  """
  @callback subscribe(Request.t(), credential(), owner(), config()) ::
              {:ok, handle(), Response.t()} | {:error, term()}

  @doc """
  Closes exactly the SSE connection represented by `handle`.

  Closing is an explicit local lifecycle operation; implementations must not
  turn it into an undeclared HTTP interaction. Return `:ok` after the connection
  is closed, or an implementation-specific reason that the binding can
  normalize.
  """
  @callback close(handle(), config()) :: :ok | {:error, term()}
end
