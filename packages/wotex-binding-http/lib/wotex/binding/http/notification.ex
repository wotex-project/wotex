defmodule Wotex.Binding.HTTP.Notification do
  @moduledoc """
  Builds the metadata of an event.

  The receiver gets `{:wotex_runtime, id, {:ok, data, meta}}`. `data` is the decoded value. `meta` has the type, ID and
  retry time of the Server-Sent Event, and the operation and request that it belongs to.
  """

  alias Wotex.Binding.HTTP.SSE.Event

  @typedoc "Stream-opening W3C WoT operation."
  @type operation :: :observeproperty | :subscribeevent

  @type t :: %{
          event: String.t() | nil,
          id: String.t() | nil,
          retry: non_neg_integer() | nil,
          request_id: String.t(),
          operation: operation()
        }

  @doc "Builds the delivery metadata for one dispatched Server-Sent Event."
  @spec new(Event.t(), String.t(), operation()) :: t()
  def new(%Event{} = event, request_id, operation)
      when is_binary(request_id) and operation in [:observeproperty, :subscribeevent] do
    %{
      event: Event.event(event),
      id: Event.id(event),
      retry: Event.retry(event),
      request_id: request_id,
      operation: operation
    }
  end
end
