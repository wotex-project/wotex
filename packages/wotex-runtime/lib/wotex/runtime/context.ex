defmodule Wotex.Runtime.Context do
  @moduledoc """
  Your information about a request: its ID, deadline and metadata.

  A deadline is a moment, not a duration:

  | Deadline | Meaning |
  | --- | --- |
  | An integer | Milliseconds of `System.monotonic_time(:millisecond)` on this computer |
  | A `DateTime` | A date and time in UTC |

  Protocol packages use `remaining_ms/2` to see how much time is left.

  Metadata is for things like a trace ID. It is passed on unchanged and can end up in logs, so
  never put a password or key in it. An ID has at most 256 bytes and metadata at most 64
  entries.
  """

  alias Wotex.Runtime.{Error, Limits}

  @type deadline :: DateTime.t() | integer() | nil
  @type t :: %__MODULE__{
          request_id: String.t(),
          deadline: deadline(),
          metadata: map()
        }

  @enforce_keys [:request_id]
  defstruct [:request_id, :deadline, metadata: %{}]

  @doc "Builds a validated interaction context."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(opts) when is_list(opts) do
    if Keyword.keyword?(opts) do
      build(opts)
    else
      invalid_options()
    end
  end

  def new(_), do: invalid_options()

  defp build(opts) do
    request_id = Keyword.get(opts, :request_id)
    deadline = Keyword.get(opts, :deadline)
    metadata = Keyword.get(opts, :metadata, %{})

    with :ok <- validate_request_id(request_id),
         :ok <- validate_deadline(deadline),
         :ok <- validate_metadata(metadata) do
      {:ok, %__MODULE__{request_id: request_id, deadline: deadline, metadata: metadata}}
    end
  end

  defp validate_request_id(request_id) do
    cond do
      not is_binary(request_id) or request_id == "" ->
        {:error,
         Error.new(:invalid_request_id, :construction, "request_id must be a non-empty string")}

      not String.valid?(request_id) ->
        {:error,
         Error.new(:invalid_request_id, :construction, "request_id must be a valid UTF-8 string")}

      byte_size(request_id) > Limits.maximum(:request_id_bytes) ->
        {:error,
         Error.new(
           :request_id_limit_exceeded,
           :construction,
           "request_id exceeds the byte limit",
           %{max_bytes: Limits.maximum(:request_id_bytes)}
         )}

      String.trim(request_id) == "" ->
        {:error,
         Error.new(:invalid_request_id, :construction, "request_id must be a non-empty string")}

      true ->
        :ok
    end
  end

  defp validate_metadata(metadata) do
    cond do
      not is_map(metadata) ->
        {:error, Error.new(:invalid_metadata, :construction, "metadata must be a map")}

      map_size(metadata) > Limits.maximum(:metadata_entries) ->
        {:error,
         Error.new(
           :metadata_limit_exceeded,
           :construction,
           "metadata exceeds the top-level entry limit",
           %{max_entries: Limits.maximum(:metadata_entries)}
         )}

      true ->
        :ok
    end
  end

  defp validate_deadline(deadline) do
    if valid_deadline?(deadline) do
      :ok
    else
      {:error,
       Error.new(
         :invalid_deadline,
         :construction,
         "deadline must be an absolute integer, DateTime, or nil"
       )}
    end
  end

  defp invalid_options do
    {:error,
     Error.new(:invalid_context_options, :construction, "context options must be a keyword list")}
  end

  @doc "Builds a context and raises `Wotex.Runtime.Error` when invalid."
  @spec new!(keyword()) :: t()
  def new!(opts) do
    case new(opts) do
      {:ok, context} -> context
      {:error, error} -> raise error
    end
  end

  @doc "Returns the caller-supplied request id."
  @spec request_id(t()) :: String.t()
  def request_id(%__MODULE__{request_id: request_id}), do: request_id

  @doc "Returns the optional caller-supplied absolute deadline."
  @spec deadline(t()) :: deadline()
  def deadline(%__MODULE__{deadline: deadline}), do: deadline

  @doc "Returns caller-supplied non-credential metadata."
  @spec metadata(t()) :: map()
  def metadata(%__MODULE__{metadata: metadata}), do: metadata

  @doc """
  Returns the milliseconds left before `deadline` at `now`, or `:infinity`.

  `now` must be read by the caller with the clock that matches the deadline
  kind: `System.monotonic_time(:millisecond)` for an integer deadline and
  `DateTime.utc_now/0` for a `DateTime` deadline. A mismatched pair returns
  `{:error, :clock_mismatch}`; an elapsed deadline returns `0`.
  """
  @spec remaining_ms(deadline(), integer() | DateTime.t()) ::
          non_neg_integer() | :infinity | {:error, :clock_mismatch}
  def remaining_ms(nil, _), do: :infinity

  def remaining_ms(deadline, now) when is_integer(deadline) and is_integer(now),
    do: max(deadline - now, 0)

  def remaining_ms(%DateTime{} = deadline, %DateTime{} = now),
    do: max(DateTime.diff(deadline, now, :millisecond), 0)

  def remaining_ms(_, _), do: {:error, :clock_mismatch}

  defp valid_deadline?(nil), do: true
  defp valid_deadline?(deadline) when is_integer(deadline), do: true
  defp valid_deadline?(%DateTime{}), do: true
  defp valid_deadline?(_), do: false
end
