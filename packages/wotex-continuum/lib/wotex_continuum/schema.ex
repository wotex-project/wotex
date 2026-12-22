defmodule WotexContinuum.Schema do
  @moduledoc """
  The JSON Schemas of the messages.

  | Function | Returns |
  | --- | --- |
  | `ids/0` | The IDs of the schemas |
  | `fetch/1` | The bytes of one schema |
  | `info/1` | Its size, version and SHA-256 |

  Give them to partners who do not use Elixir. They are part of the compiled package, so no file is
  read. A JSON Schema cannot express every rule; `WotexContinuum.from_map/1` checks all of them.
  """

  alias WotexContinuum.Error

  @schema_paths %{
    "WCT.01" => "wct-01.schema.json",
    "WCT.02" => "wct-02.schema.json",
    "WCT.03" => "wct-03.schema.json"
  }

  @schemas Map.new(@schema_paths, fn {id, filename} ->
             path = Path.expand("../../priv/schemas/#{filename}", __DIR__)
             @external_resource path
             {id, File.read!(path)}
           end)

  @doc "Returns registered schema IDs in lexical order."
  @spec ids() :: [String.t()]
  def ids do
    @schemas
    |> Map.keys()
    |> Enum.sort()
  end

  @doc "Returns exact embedded JSON Schema bytes."
  @spec fetch(String.t()) :: {:ok, binary()} | {:error, Error.t()}
  def fetch(id) when is_binary(id) do
    case Map.fetch(@schemas, id) do
      {:ok, source} ->
        {:ok, source}

      :error ->
        Error.error(:unknown_schema, :validation, "/", "schema ID is not registered", %{id: id})
    end
  end

  def fetch(_), do: Error.error(:invalid_type, :validation, "/", "expected a schema ID string")

  @doc "Returns schema version, byte count, and lowercase SHA-256 identity."
  @spec info(String.t()) :: {:ok, map()} | {:error, Error.t()}
  def info(id) do
    with {:ok, source} <- fetch(id) do
      {:ok,
       %{
         id: id,
         schema_version: WotexContinuum.schema_version(),
         bytes: byte_size(source),
         digest: "sha256:" <> Base.encode16(:crypto.hash(:sha256, source), case: :lower)
       }}
    end
  end
end
