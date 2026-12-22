defmodule WotexContinuum.Artifact do
  @moduledoc """
  Names a file, such as a firmware image, by name, version and SHA-256.

  Two files with the same name and version but another digest are not the same. There is no
  download address in it. Getting the file, checking its signature and installing it is up to you.

  It is a part of a `WotexContinuum.Manifest`.
  """

  alias WotexContinuum.{Error, Validation}

  @enforce_keys [:name, :version, :digest]
  defstruct [:name, :version, :digest]

  @type t :: %__MODULE__{name: String.t(), version: String.t(), digest: String.t()}

  @doc "Constructs a validated artifact identity."
  @spec from_map(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def from_map(%__MODULE__{} = value), do: from_map(Map.from_struct(value))

  def from_map(data) do
    with {:ok, data} <- Validation.normalize(data, [:name, :version, :digest]),
         {:ok, name} <- Validation.required(data, :name),
         {:ok, name} <- Validation.string(name, "/name"),
         {:ok, version} <- Validation.required(data, :version),
         {:ok, version} <- Validation.semver(version, "/version"),
         {:ok, digest} <- Validation.required(data, :digest),
         {:ok, digest} <- Validation.digest(digest, "/digest") do
      {:ok, %__MODULE__{name: name, version: version, digest: digest}}
    end
  end

  @doc "Alias of `from_map/1` retained for the 0.1 constructor API."
  @spec new(map() | t()) :: {:ok, t()} | {:error, Error.t()}
  def new(data), do: from_map(data)

  @doc "Returns the wire map."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = value) do
    %{"name" => value.name, "version" => value.version, "digest" => value.digest}
  end
end
