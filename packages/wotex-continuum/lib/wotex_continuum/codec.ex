defmodule WotexContinuum.Codec do
  @moduledoc """
  Reads and writes messages as JSON.

  | Function | Use |
  | --- | --- |
  | `encode/2` | Write a message. Choose the canonical form if you need a digest |
  | `decode/2` | Read a message. It must have a known `kind` and `schema_version` |

  Limits for size, depth and number of values are checked first; see `WotexContinuum.Limits`. A key
  that occurs twice is an error. Names in a message never create atoms or load a module.
  """

  alias WotexContinuum.{CanonicalJSON, Error, Limits, Validation}

  @doc "Encodes a registered value as JSON."
  @spec encode(struct(), keyword()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(value, options \\ []) do
    with :ok <- Validation.options(options, [:canonical]),
         {:ok, canonical?} <-
           Validation.boolean(Keyword.get(options, :canonical, false), "/canonical"),
         {:ok, map} <- WotexContinuum.to_map(value) do
      if canonical?, do: CanonicalJSON.encode(map), else: encode_json(map)
    end
  end

  @doc "Decodes bounded JSON into a registered value."
  @spec decode(iodata(), keyword() | map() | Limits.t()) ::
          {:ok, struct()} | {:error, Error.t()}
  def decode(source, limit_options \\ []) do
    with {:ok, limits} <- Limits.new(limit_options),
         {:ok, binary} <- to_binary(source, limits.max_bytes),
         {:ok, decoded} <- admit(binary, limits),
         :ok <- top_level_object(decoded),
         :ok <- encoded_envelope(decoded) do
      WotexContinuum.from_map(decoded)
    end
  end

  @doc "Validates a registered value and returns its canonical JSON encoding."
  @spec canonicalize(struct()) :: {:ok, binary()} | {:error, Error.t()}
  def canonicalize(value), do: encode(value, canonical: true)

  defp admit(source, %Limits{} = limits) do
    case Wotex.JSON.decode(source, Limits.to_options(limits)) do
      {:ok, decoded} -> {:ok, decoded}
      {:error, %Wotex.Error{} = error} -> {:error, Error.from_core(error)}
    end
  end

  defp encode_json(map) do
    case Jason.encode(map) do
      {:ok, encoded} ->
        {:ok, encoded}

      {:error, reason} ->
        Error.error(:encode_error, :encode, "/", "JSON encoding failed", %{
          reason: inspect(reason)
        })
    end
  end

  defp to_binary(source, max_bytes) do
    size = :erlang.iolist_size(source)

    if size > max_bytes do
      {:error,
       Error.from_core(
         Wotex.Error.new(
           :byte_limit_exceeded,
           :parse,
           "JSON exceeds the configured byte limit",
           "/",
           %{bytes: size, max_bytes: max_bytes}
         )
       )}
    else
      {:ok, IO.iodata_to_binary(source)}
    end
  rescue
    ArgumentError -> Error.error(:invalid_type, :decode, "/", "expected JSON iodata")
  end

  defp top_level_object(value) when is_map(value), do: :ok

  defp top_level_object(_),
    do: Error.error(:invalid_type, :decode, "/", "expected a top-level object")

  defp encoded_envelope(data) do
    case Enum.find(["kind", "schema_version"], &(not Map.has_key?(data, &1))) do
      nil -> :ok
      field -> Error.error(:required, :validation, "/#{field}", "field is required")
    end
  end
end
