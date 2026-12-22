defmodule Wotex.OPCUA.Native.Source do
  @moduledoc """
  Says which versions of open62541 and OpenSSL are used.

  `fetch/1` gives the version, SHA-256 and folder of one. `manifest_digest/0` is the SHA-256 of the complete list; if it changes,
  the program must be built again.

  ## Examples

      iex> {:ok, source} = Wotex.OPCUA.Native.Source.fetch(:open62541)
      iex> {source.name, source.version, source.root}
      {"open62541", "1.5.10", "open62541-ad6f0f2272e25ef3e13ea526645fa7971606c901"}
      iex> Wotex.OPCUA.Native.Source.fetch(:ambient)
      {:error, :unsupported_native_source}
  """

  @manifest Path.expand("../../../../priv/fixtures/native-sources-v1.json", __DIR__)
  @external_resource @manifest
  @bytes File.read!(@manifest)
  @digest Base.encode16(:crypto.hash(:sha256, @bytes), case: :lower)
  @sources Jason.decode!(@bytes)["sources"]
  @names %{open62541: "open62541", openssl: "openssl"}
  @roots %{
    open62541: "open62541-ad6f0f2272e25ef3e13ea526645fa7971606c901",
    openssl: "openssl-938b2b47eb2a7c2d12fd0f23aa14b560249883ca"
  }

  @typedoc "An archive with its version, SHA-256 and folder."
  @type t :: %{
          name: String.t(),
          version: String.t(),
          commit: String.t(),
          url: String.t(),
          sha256: String.t(),
          root: String.t()
        }

  @doc "Returns one pinned source, rejecting unsupported selectors without I/O."
  @spec fetch(term()) :: {:ok, t()} | {:error, :unsupported_native_source}
  def fetch(name) when name in [:open62541, :openssl] do
    source = Enum.find(@sources, &(&1["name"] == Map.fetch!(@names, name)))

    {:ok,
     %{
       name: source["name"],
       version: source["version"],
       commit: source["commit"],
       url: source["url"],
       sha256: source["sha256"],
       root: Map.fetch!(@roots, name)
     }}
  end

  def fetch(_), do: {:error, :unsupported_native_source}

  @doc "Returns the SHA-256 of the source manifest compiled into this package."
  @spec manifest_digest() :: String.t()
  def manifest_digest, do: @digest
end
