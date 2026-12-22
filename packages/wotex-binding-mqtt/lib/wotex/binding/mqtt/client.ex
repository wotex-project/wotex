defmodule Wotex.Binding.MQTT.Client do
  @moduledoc """
  Connects this package to the MQTT client that you use.

  You implement this around the client library of your choice. The README has a complete example. Your client
  keeps the connection open and connects again. Passwords come with each call; do not store them in the
  configuration or a handle.

  ## Subscriptions

  `subscribe/4` gets the process that wants the messages, the owner. Send it:

  | Message | Meaning |
  | --- | --- |
  | `{:wotex_transport_frame, delivery}` | A received message, as a `Wotex.Binding.MQTT.Delivery` |
  | `{:wotex_transport_status, :reconnected}` | You are connected again and the broker still had the subscription |
  | `{:wotex_transport_status, :session_lost}` | The broker no longer has the subscription |
  | `{:wotex_transport_status, :transport_down}` | You are not connected and will not try again |

  Do not decode the contents. The owner does that, so your connection stays fast.

  > #### Choose the right status {: .warning}
  >
  > After connecting again with a new session (`clean_start: true`, or a clean session in MQTT 3.1.1), or
  > after the session expired, you **must** send `:session_lost`. If you send `:reconnected`, the
  > application waits for messages that never come.

  After `:session_lost` and `:transport_down`, the subscription stops and the supervisor of the application
  decides what to do. If you link your connection process to the owner, its end counts as
  `:transport_down`.

  A message that is larger than `Wotex.Binding.MQTT.Command.max_payload_bytes/1` is refused by the owner. If
  you can see the size earlier, drop it yourself.
  """

  alias Wotex.Binding.MQTT.{Command, Delivery}
  alias Wotex.Runtime.ExecutionContext

  @typedoc "Consumer-owned client configuration passed unchanged to every callback."
  @type config :: term()

  @typedoc "Opaque, credential-free subscription handle owned by the client."
  @type handle :: term()

  @typedoc "The caller-supervised subscription process that receives raw deliveries."
  @type owner :: pid()

  @doc "Publishes the command's encoded JSON Application Message."
  @callback publish(Command.t(), ExecutionContext.t(), config()) :: :ok | {:error, term()}

  @doc "Performs a finite read and returns one MQTT delivery."
  @callback read(Command.t(), pos_integer(), ExecutionContext.t(), config()) ::
              {:ok, Delivery.t()} | {:error, term()}

  @doc "Subscribes and sends every delivery and status to the subscription owner."
  @callback subscribe(Command.t(), owner(), ExecutionContext.t(), config()) ::
              {:ok, handle()} | {:error, term()}

  @doc "Unsubscribes a caller-owned client handle."
  @callback unsubscribe(handle(), Command.t(), ExecutionContext.t(), config()) ::
              :ok | {:error, term()}
end
