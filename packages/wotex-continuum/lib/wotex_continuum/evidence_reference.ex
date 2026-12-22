defmodule WotexContinuum.EvidenceReference do
  @moduledoc """
  Points to evidence that is stored somewhere else, such as a log or photo.

  It has an ID, the address, the media type, the time and the SHA-256 of the contents. When you get the
  file, calculate the digest and compare; this package does not download anything. The reference
  gives no permission to read the file.
  """

  @behaviour WotexContinuum.Value

  alias WotexContinuum.{Contract, Error, Validation}

  @kind "evidence_reference"

  @enforce_keys [:evidence_id, :uri, :digest, :media_type, :captured_at]
  defstruct [:evidence_id, :uri, :digest, :media_type, :captured_at, extensions: %{}]

  @type t :: %__MODULE__{
          evidence_id: String.t(),
          uri: String.t(),
          digest: String.t(),
          media_type: String.t(),
          captured_at: String.t(),
          extensions: map()
        }

  @doc "Returns the `kind` discriminator that identifies an evidence reference on the wire."
  @spec kind() :: String.t()
  @impl WotexContinuum.Value
  def kind, do: @kind

  @doc """
  Validates untrusted map input, or revalidates an already accepted struct,
  into an evidence reference. See `c:WotexContinuum.Value.from_map/1`.
  """
  @spec from_map(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  @impl WotexContinuum.Value
  def from_map(%__MODULE__{} = value), do: from_map(Map.from_struct(value))

  def from_map(data) do
    fields = [:evidence_id, :uri, :digest, :media_type, :captured_at, :extensions]

    with {:ok, data} <- Contract.normalize(Contract.envelope(data, @kind), fields, @kind),
         {:ok, evidence_id} <- Validation.required(data, :evidence_id),
         {:ok, evidence_id} <- Validation.string(evidence_id, "/evidence_id"),
         {:ok, uri} <- Validation.required(data, :uri),
         {:ok, uri} <- Validation.iri(uri, "/uri"),
         {:ok, digest} <- Validation.required(data, :digest),
         {:ok, digest} <- Validation.digest(digest, "/digest"),
         {:ok, media_type} <- Validation.required(data, :media_type),
         {:ok, media_type} <- Validation.string(media_type, "/media_type", max: 512),
         {:ok, captured_at} <- Validation.required(data, :captured_at),
         {:ok, captured_at} <- Validation.timestamp(captured_at, "/captured_at"),
         {:ok, extensions} <- Validation.extensions(Map.get(data, :extensions, %{}), "/extensions") do
      {:ok,
       %__MODULE__{
         evidence_id: evidence_id,
         uri: uri,
         digest: digest,
         media_type: media_type,
         captured_at: captured_at,
         extensions: extensions
       }}
    end
  end

  @doc "Alias of `from_map/1` retained for the 0.1 constructor API."
  @spec new(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def new(data), do: from_map(data)

  @doc """
  Projects an accepted evidence reference onto its string-keyed wire map.
  See `c:WotexContinuum.Value.to_map/1`.
  """
  @spec to_map(t()) :: map()
  @impl WotexContinuum.Value
  def to_map(%__MODULE__{} = value) do
    Contract.base(@kind)
    |> Map.put("evidence_id", value.evidence_id)
    |> Map.put("uri", value.uri)
    |> Map.put("digest", value.digest)
    |> Map.put("media_type", value.media_type)
    |> Map.put("captured_at", value.captured_at)
    |> Map.put("extensions", value.extensions)
  end
end
