# Mix prunes archive paths before running a project script. Restore only the
# active Hex installation for its checksum and safe metadata reader.
unless Code.ensure_loaded?(:mix_hex_tarball) do
  hex = Hex |> :code.which() |> List.to_string() |> Path.dirname()
  true = Code.append_path(hex)
end

defmodule Wotex.Zigbee.Check.ArchiveMembers do
  @moduledoc false

  @outer ~w(CHECKSUM VERSION contents.tar.gz metadata.config)
  @required ~w(.formatter.exs mix.exs README.md usage-rules.md CHANGELOG.md LICENSE NOTICE)
  @requirements %{
    "circuits_uart" => %{
      "app" => "circuits_uart",
      "optional" => false,
      "repository" => "hexpm",
      "requirement" => "~> 1.6"
    }
  }

  @spec pinned!(Path.t(), String.t()) :: binary()
  def pinned!(path, pin) do
    with :absolute <- Path.type(path),
         {:ok, %{type: :regular}} <- File.lstat(path),
         {:ok, bytes} <- File.read(path),
         true <- digest(bytes) == pin do
      bytes
    else
      _ -> raise "expected an absolute archive path with its matching SHA-256"
    end
  end

  @spec verify!(binary()) :: %{String.t() => binary()}
  def verify!(archive) do
    config = Mix.Project.config()
    expected = Enum.sort(@required ++ Path.wildcard("lib/**/*.ex"))

    with true <- "lib/wotex/zigbee.ex" in expected,
         true <- inventory?(archive, [], @outer),
         {:ok, outer} <- :erl_tar.extract({:binary, archive}, [:memory]),
         {_, contents} <- List.keyfind(outer, ~c"contents.tar.gz", 0),
         true <- inventory?(contents, [:compressed], expected),
         {:ok, %{metadata: metadata, contents: members}} <-
           :mix_hex_tarball.unpack(archive, :memory),
         true <- metadata?(metadata, config, expected),
         files = Map.new(members, fn {name, bytes} -> {List.to_string(name), bytes} end),
         true <- Enum.sort(Map.keys(files)) == expected,
         true <- Enum.all?(files, fn {path, data} -> File.read(path) == {:ok, data} end) do
      files
    else
      _ -> raise "unexpected Zigbee archive, metadata or member contents"
    end
  end

  defp inventory?(tar, options, expected) do
    case :erl_tar.table({:binary, tar}, [:verbose | options]) do
      {:ok, entries} ->
        names =
          for {path, :regular, _, _, mode, _, _} <- entries,
              Bitwise.band(mode, 0o7777) == 0o644,
              do: List.to_string(path)

        length(names) == length(entries) and Enum.sort(names) == expected

      _ ->
        false
    end
  end

  defp metadata?(meta, config, expected) do
    paths = Path.wildcard("lib/**") |> Enum.filter(&File.dir?/1)
    declared = Enum.sort(["lib" | paths ++ expected])

    meta["app"] == "wotex_zigbee" and meta["name"] == "wotex_zigbee" and
      meta["version"] == config[:version] and meta["elixir"] == config[:elixir] and
      meta["licenses"] == ["Apache-2.0"] and meta["build_tools"] == ["mix"] and
      meta["requirements"] == @requirements and is_list(meta["files"]) and
      Enum.sort(meta["files"]) == declared
  end

  @spec write!(Path.t(), %{String.t() => binary()}) :: :ok
  def write!(root, files) do
    File.mkdir!(root)

    Enum.each(files, fn {name, bytes} ->
      if Path.type(name) != :relative or ".." in Path.split(name) do
        raise "invalid archive path"
      end

      target = Path.join(root, name)
      File.mkdir_p!(Path.dirname(target))
      File.write!(target, bytes, [:binary, :exclusive])
    end)
  end

  @spec digest(iodata()) :: String.t()
  def digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
