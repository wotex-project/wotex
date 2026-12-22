defmodule Wotex.Binding.HTTP.Codec do
  @moduledoc """
  Reads and writes JSON with a size limit.

  `Wotex.JSON` does the work. It also limits the depth and the number of values, and refuses a key that occurs
  twice. The size is checked before the text is built, and again afterwards. Errors do not contain the data.
  """

  alias Wotex.Binding.HTTP.Error

  @structural_limits [
    :collection_limit_exceeded,
    :depth_limit_exceeded,
    :node_limit_exceeded,
    :string_limit_exceeded
  ]

  @doc "Encodes a Wotex JSON value within the supplied byte limit."
  @spec encode(term(), pos_integer()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(value, max_bytes) when is_integer(max_bytes) and max_bytes > 0 do
    case Wotex.JSON.encode(value, max_bytes: max_bytes) do
      {:ok, encoded} when byte_size(encoded) <= max_bytes ->
        {:ok, encoded}

      {:ok, _} ->
        request_too_large(max_bytes)

      {:error, %Wotex.Error{code: :byte_limit_exceeded}} ->
        request_too_large(max_bytes)

      {:error, %Wotex.Error{code: code}} when code in @structural_limits ->
        {:error,
         Error.new(
           :json_limit_exceeded,
           :codec,
           "JSON input exceeds a bounded admission limit",
           %{limit: code},
           :protocol
         )}

      {:error, _} ->
        {:error,
         Error.new(
           :json_encode_failed,
           :codec,
           "interaction input is not a JSON value",
           %{},
           :protocol
         )}
    end
  end

  def encode(_, _) do
    {:error, Error.new(:invalid_encode_limit, :codec, "JSON byte limit must be positive")}
  end

  defp request_too_large(max_bytes) do
    {:error,
     Error.new(
       :request_body_too_large,
       :codec,
       "encoded JSON request exceeds byte limit",
       %{max_bytes: max_bytes},
       :protocol
     )}
  end

  @doc "Decodes one complete JSON value within the supplied byte limit."
  @spec decode(binary(), pos_integer()) :: {:ok, term()} | {:error, Error.t()}
  def decode(body, max_bytes) when is_binary(body) and is_integer(max_bytes) and max_bytes > 0 do
    case Wotex.JSON.decode(body, max_bytes: max_bytes) do
      {:ok, value} -> {:ok, value}
      {:error, %Wotex.Error{} = error} -> {:error, decode_error(error, max_bytes)}
    end
  end

  def decode(_, _) do
    {:error, Error.new(:invalid_decode_input, :codec, "JSON body or byte limit is invalid")}
  end

  defp decode_error(%Wotex.Error{code: :byte_limit_exceeded}, max_bytes) do
    Error.new(
      :response_body_too_large,
      :codec,
      "JSON body exceeds byte limit",
      %{max_bytes: max_bytes},
      :protocol
    )
  end

  defp decode_error(%Wotex.Error{code: code}, _) when code in @structural_limits do
    Error.new(
      :json_limit_exceeded,
      :codec,
      "JSON body exceeds a bounded admission limit",
      %{limit: code},
      :protocol
    )
  end

  defp decode_error(_, _) do
    Error.new(:json_decode_failed, :codec, "body is not valid JSON", %{}, :protocol)
  end
end
