defmodule Wotex.Runtime.Check.PackageArchive do
  @moduledoc false

  @root ~w(.formatter.exs mix.exs README.md usage-rules.md LICENSE NOTICE CHANGELOG.md)
  @schemas ~w(priv/w3c/td-json-schema-validation-1.1.json priv/w3c/tm-json-schema-validation-1.1.json)
  @core_files @root ++ @schemas ++ ~w(priv/w3c/LICENSE.md priv/w3c/MODIFICATIONS.md)
  @outer ~w(CHECKSUM VERSION contents.tar.gz metadata.config)c

  @spec inputs([String.t()], String.t() | nil) ::
          :build | {:ok, binary(), binary()} | {:error, String.t()}
  def inputs([], _), do: :build

  def inputs(
        ["--archive", runtime, "--sha256", pin, "--core-archive", core, "--core-sha256", core_pin],
        nil
      ) do
    with {:ok, runtime} <- pinned(runtime, pin),
         {:ok, core} <- pinned(core, core_pin) do
      {:ok, runtime, core}
    end
  end

  def inputs(_, _) do
    {:error, "supply both archive paths and pins without WOTEX_CORE_ARCHIVE or use the build mode"}
  end

  defp pinned(path, pin) do
    with :absolute <- Path.type(path),
         true <- File.regular?(path),
         {:ok, bytes} <- File.read(path),
         true <- sha256(bytes) == pin do
      {:ok, bytes}
    else
      _ -> {:error, "expected an absolute archive path and matching SHA-256"}
    end
  end

  @spec verify(binary(), :runtime | :core) ::
          {:ok, [{charlist(), binary()}]} | {:error, String.t()}
  def verify(bytes, kind) do
    with {:ok, outer} <- files(bytes, []),
         true <- Enum.sort(Enum.map(outer, &elem(&1, 0))) == @outer,
         %{
           ~c"CHECKSUM" => sum,
           ~c"VERSION" => "3",
           ~c"metadata.config" => metadata,
           ~c"contents.tar.gz" => payload
         } <- Map.new(outer),
         true <- Base.encode16(:crypto.hash(:sha256, ["3", metadata, payload])) == sum,
         {:ok, files} <- files(payload, [:compressed]),
         true <- allowed?(kind, files) do
      {:ok, files}
    else
      _ -> {:error, "invalid #{kind} archive, checksum or member inventory"}
    end
  end

  defp files(bytes, opts) do
    source = {:binary, bytes}

    with {:ok, entries} <- :erl_tar.table(source, [:verbose | opts]),
         true <- Enum.all?(entries, &(elem(&1, 1) == :regular)),
         {:ok, files} <- :erl_tar.extract(source, [:memory | opts]),
         true <- length(entries) == length(files),
         true <- length(Enum.uniq_by(files, &elem(&1, 0))) == length(files) do
      {:ok, files}
    else
      _ -> :error
    end
  end

  # Compare every shipped Runtime member with the specified source checkout.
  defp allowed?(:runtime, files) do
    expected = @root ++ Path.wildcard("lib/**/*.ex")

    Enum.sort(names(files)) == Enum.sort(expected) and
      Enum.all?(files, fn {name, bytes} -> File.read(name) == {:ok, bytes} end)
  end

  # Core is independently supplied. Its pin owns its bytes. Do not locate
  # or inspect another package's checkout when consuming that pin.
  defp allowed?(:core, files) do
    names = names(files)
    required = ["lib/wotex.ex" | @core_files]

    Enum.all?(required, &(&1 in names)) and Enum.all?(names, &core_member?/1)
  end

  defp core_member?(name) do
    name in @core_files or Regex.match?(~r/\Alib\/wotex(?:\/[a-z0-9_]+)*\.ex\z/, name)
  end

  defp names(files), do: Enum.map(files, fn {name, _} -> List.to_string(name) end)

  @spec sha256(iodata()) :: String.t()
  def sha256(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)
end
