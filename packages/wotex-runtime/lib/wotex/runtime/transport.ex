defmodule Wotex.Runtime.Transport do
  @moduledoc """
  Connects the Runtime to a protocol.

  Packages such as `wotex_binding_http` implement this. Write your own for a protocol that has no
  package.

  | Callback | Does |
  | --- | --- |
  | `request/3` | Sends one request and waits for the answer, in the calling process |
  | `subscribe/4` | Starts a subscription for the process `owner` and returns a handle |
  | `unsubscribe/4` | Stops it |
  | `decode_frame/3` | Turns received data into a value, in the process of the subscription |

  ## Messages to the owner

  | Message | Meaning |
  | --- | --- |
  | `{:wotex_transport_frame, frame}` | Raw data; the owner calls `decode_frame/3`. This keeps your connection process fast |
  | `{:wotex_transport, {:ok, value, meta}}` | A value that you already decoded |
  | `{:wotex_transport, {:error, error}}` | An error that the receiver should see |
  | `{:wotex_transport_status, status}` | `:reconnected`, `:session_lost` or `:transport_down` |

  Use `:reconnected` only if no subscription was lost. After the other two, the subscription
  stops and the supervisor of the application decides what to do. If you link your connection
  process to the owner, its crash has the same effect.

  ## Rules for `subscribe/4`

  - It runs in a temporary process. `owner` is the process that stays, so connect everything to
    `owner` and do this before you wait for anything.
  - If `owner` ends, stop connecting and release what you have. Do not close a connection that
    others still use.
  - When the temporary process ends normally, the subscription must continue.

  You get all settings as an argument. Do not read them from the application environment.
  Connecting again, sharing connections and starting separate programs are also up to you. If a
  program that you use stops, report an error or `:session_lost`.
  """

  alias Wotex.Runtime.{ExecutionContext, Request, Result}

  @typedoc "Metadata delivered with a value: topic, QoS, event id, or similar non-secret detail."
  @type delivery_meta :: map()

  @typedoc "Consumer-owned configuration passed unchanged to every callback."
  @type config :: term()

  @typedoc "Opaque subscription handle returned by the transport implementation."
  @type handle :: term()

  @doc "Executes one credentialed protocol request."
  @callback request(Request.t(), ExecutionContext.t(), config()) ::
              {:ok, Result.t()} | {:error, term()}

  @doc "Starts a protocol subscription and directs values to `receiver`."
  @callback subscribe(Request.t(), pid(), ExecutionContext.t(), config()) ::
              {:ok, handle()} | {:error, term()}

  @doc "Stops the protocol subscription represented by `handle`."
  @callback unsubscribe(handle(), Request.t(), ExecutionContext.t(), config()) ::
              :ok | {:error, term()}

  @doc """
  Decodes one raw frame delivered as `{:wotex_transport_frame, frame}`.

  Runs in the subscription process. Return `:ignore` for frames that carry no
  value for this subscription (keep-alives, unrelated topics).
  """
  @callback decode_frame(term(), Request.t(), config()) ::
              {:ok, term(), delivery_meta()} | {:error, term()} | :ignore

  @optional_callbacks decode_frame: 3
end
