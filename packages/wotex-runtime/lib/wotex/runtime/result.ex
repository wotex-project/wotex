defmodule Wotex.Runtime.Result do
  @moduledoc """
  The answer to a request.

  | `status` | Meaning |
  | --- | --- |
  | `:ok` | The device answered |
  | `:accepted` | The request was received, but the result is not known yet. For example HTTP 202 |

  Details of the protocol, such as the HTTP status, are in `metadata`. The ID and operation must
  be those of the request; otherwise the Runtime refuses the answer.

  `:ok` does not prove that a value is right or that something moved.
  """

  alias Wotex.Runtime.{Error, Limits}

  @operations Wotex.Runtime.operations()

  @type status :: :ok | :accepted
  @type t :: %__MODULE__{
          request_id: String.t(),
          operation: atom(),
          status: status(),
          payload: term(),
          metadata: map()
        }

  @statuses [:ok, :accepted]

  @enforce_keys [:request_id, :operation, :status, :payload]
  defstruct [:request_id, :operation, :status, :payload, metadata: %{}]

  @doc "Builds a typed protocol result."
  @spec new(String.t(), atom(), term(), keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(request_id, operation, payload, opts \\ [])

  def new(request_id, operation, payload, opts) when is_list(opts) do
    if Keyword.keyword?(opts) do
      build(request_id, operation, payload, opts)
    else
      invalid_result()
    end
  end

  def new(_, _, _, _), do: invalid_result()

  @doc "Validates a Result returned by a transport, including identity and metadata bounds."
  @spec validate(term()) :: :ok | {:error, Error.t()}
  def validate(%__MODULE__{} = result) do
    cond do
      not valid_identity?(result.request_id, result.operation) ->
        invalid_result()

      not is_map(result.metadata) ->
        {:error, Error.new(:invalid_result_metadata, :transport, "result metadata must be a map")}

      map_size(result.metadata) > Limits.maximum(:metadata_entries) ->
        {:error,
         Error.new(
           :result_metadata_limit_exceeded,
           :transport,
           "result metadata exceeds the top-level entry limit",
           %{max_entries: Limits.maximum(:metadata_entries)}
         )}

      result.status not in @statuses ->
        {:error,
         Error.new(:invalid_result_status, :transport, "result status must be :ok or :accepted")}

      true ->
        :ok
    end
  end

  def validate(_), do: invalid_result()

  defp build(request_id, operation, payload, opts) do
    metadata = Keyword.get(opts, :metadata, %{})
    status = Keyword.get(opts, :status, :ok)

    result = %__MODULE__{
      request_id: request_id,
      operation: operation,
      status: status,
      payload: payload,
      metadata: metadata
    }

    case validate(result) do
      :ok -> {:ok, result}
      {:error, error} -> {:error, error}
    end
  end

  defp valid_identity?(request_id, operation) do
    is_binary(request_id) and request_id != "" and String.valid?(request_id) and
      byte_size(request_id) <= Limits.maximum(:request_id_bytes) and
      String.trim(request_id) != "" and operation in @operations
  end

  defp invalid_result do
    {:error,
     Error.new(:invalid_result, :transport, "protocol result identity or operation is invalid")}
  end
end
