defmodule Wotex.Matter.Check.ArchiveMembers do
  @moduledoc false

  @root ~w(.formatter.exs mix.exs README.md usage-rules.md LICENSE NOTICE CHANGELOG.md)
  @outer ~w(CHECKSUM VERSION contents.tar.gz metadata.config)
  @core_priv ~w(priv/w3c/LICENSE.md priv/w3c/MODIFICATIONS.md
                priv/w3c/td-json-schema-validation-1.1.json
                priv/w3c/tm-json-schema-validation-1.1.json)
  @type package :: :wotex | :wotex_runtime | :wotex_matter

  @spec pinned!(Path.t(), String.t()) :: binary()
  def pinned!(path, pin) do
    with :absolute <- Path.type(path),
         {:ok, %{type: :regular}} <- File.lstat(path),
         {:ok, archive} <- File.read(path),
         true <- digest(archive) == pin do
      archive
    else
      _ -> invalid("expected an absolute archive path with its matching SHA-256")
    end
  end

  @spec install!(package(), binary(), Path.t()) :: Path.t()
  def install!(app, archive, workspace) do
    write!(app, archive, verify!(app, archive), workspace)
  end

  @doc "Installs a pinned Matter archive against an independently pinned software build."
  @spec install_build!(binary(), map(), Path.t()) :: Path.t()
  def install_build!(archive, source, workspace) do
    files = unpack!(:wotex_matter, archive)

    expected =
      Map.filter(source, fn {name, _} ->
        name in ~w(.formatter.exs mix.exs mix.lock) or
          String.starts_with?(name, ["lib/", "native/", "test/", "priv/fixtures/"])
      end)

    names = Enum.uniq(@root ++ Map.keys(expected))
    required = ~w(.formatter.exs mix.exs mix.lock lib/wotex/matter.ex native/src/bridge_host.cpp)

    unless Enum.sort(Map.keys(files)) == Enum.sort(names) and
             Enum.all?(required, &Map.has_key?(expected, &1)) and
             Enum.all?(expected, fn {name, pin} ->
               regular_name?(name) and digest(Map.fetch!(files, name)) == pin
             end),
           do: invalid("Matter archive does not match the pinned build inputs")

    write!(:wotex_matter, archive, files, workspace)
  end

  defp regular_name?(name) do
    Regex.match?(~r/\A[A-Za-z0-9._\/-]+\z/, name) and
      Enum.all?(String.split(name, "/"), &(&1 not in ["", ".", ".."]))
  end

  defp write!(app, archive, members, workspace) do
    root = Path.join(workspace, Atom.to_string(app))
    File.mkdir!(root)

    for {path, bytes} <- members do
      target = Path.join(root, path)
      File.mkdir_p!(Path.dirname(target))
      File.write!(target, bytes, [:binary, :exclusive])
    end

    IO.binwrite(:stdio, "#{app} #{map_size(members)} files sha256=#{digest(archive)}\n")
    root
  end

  @spec verify!(package(), binary()) :: %{String.t() => binary()}
  def verify!(app, archive) do
    files = unpack!(app, archive)

    if admitted?(app, files),
      do: files,
      else: invalid("invalid #{app} archive member set")
  end

  defp unpack!(app, archive) do
    with {:ok, outer} <- members(archive, []),
         true <- Enum.sort(Map.keys(outer)) == @outer,
         %{"VERSION" => "3", "contents.tar.gz" => payload, "metadata.config" => metadata} <- outer,
         true <- Base.encode16(:crypto.hash(:sha256, ["3", metadata, payload])) == outer["CHECKSUM"],
         {:ok, files} <- members(payload, [:compressed]) do
      files
    else
      _ -> invalid("invalid #{app} archive, checksum or member set")
    end
  end

  defp members(bytes, opts) do
    source = {:binary, bytes}

    with {:ok, entries} <- :erl_tar.table(source, [:verbose | opts]),
         true <- Enum.all?(entries, &(elem(&1, 1) == :regular)),
         {:ok, files} <- :erl_tar.extract(source, [:memory | opts]),
         true <- length(entries) == length(files),
         index = Map.new(files, fn {name, data} -> {List.to_string(name), data} end),
         true <- map_size(index) == length(files) do
      {:ok, index}
    else
      _ -> :error
    end
  end

  defp admitted?(:wotex_matter, files) do
    expected =
      Mix.Project.config()[:package][:files]
      |> Enum.flat_map(&Path.wildcard/1)
      |> Enum.flat_map(&children/1)
      |> Enum.filter(&File.regular?/1)
      |> Enum.uniq()
      |> Enum.sort()

    Enum.sort(Map.keys(files)) == expected and
      Enum.all?(files, fn {path, content} -> File.read(path) == {:ok, content} end)
  end

  # Each supplied sibling archive is identified by its pin. Never fall back
  # to the source of a sibling while compiling or running the consumer.
  defp admitted?(app, files) do
    {required, allowed} =
      case app do
        :wotex ->
          {["lib/wotex.ex" | @root ++ @core_priv], ~r/\Alib\/wotex(?:\/[a-z0-9_]+)*\.ex\z/}

        :wotex_runtime ->
          {["lib/wotex/runtime.ex" | @root], ~r/\Alib\/wotex\/runtime(?:\/[a-z0-9_]+)*\.ex\z/}
      end

    Enum.all?(required, &Map.has_key?(files, &1)) and
      Enum.all?(Map.keys(files), &(&1 in required or Regex.match?(allowed, &1)))
  end

  defp children(path) do
    if File.dir?(path), do: Path.wildcard(Path.join(path, "**/*")), else: [path]
  end

  @spec digest(iodata()) :: String.t()
  def digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)

  defp invalid(message), do: throw({:violation, message})
end
