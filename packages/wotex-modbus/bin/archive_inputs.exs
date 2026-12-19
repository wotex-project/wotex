defmodule Wotex.Modbus.Check.ArchiveInputs do
  @moduledoc false

  @root ~w(.formatter.exs mix.exs README.md usage-rules.md LICENSE NOTICE CHANGELOG.md)
  @assets %{
    wotex: ~w(priv/w3c),
    wotex_runtime: [],
    wotex_modbus: ~w(priv/fixtures)
  }
  @envelope ~w(CHECKSUM VERSION contents.tar.gz metadata.config)

  @spec inspect!(atom(), Path.t(), Path.t()) :: map()
  def inspect!(app, archive, source) do
    %{type: :regular} = File.lstat!(archive)
    bytes = File.read!(archive)
    outer = regular!(bytes, [])
    %{"VERSION" => version, "metadata.config" => metadata, "contents.tar.gz" => payload} = outer
    checksum = :crypto.hash(:sha256, ["3", metadata, payload])

    unless version == "3" and Enum.sort(Map.keys(outer)) == @envelope and
             Base.encode16(checksum) == outer["CHECKSUM"],
           do: raise("invalid candidate archive envelope")

    expected = inventory!(app, source)
    actual = regular!(payload, [:compressed])

    unless expected == actual, do: raise("candidate archive differs from package files")

    %{
      "sha256" => digest(bytes),
      "files" => map_size(actual),
      "members" => Map.new(actual, fn {name, bytes} -> {name, digest(bytes)} end)
    }
  end

  @spec installed!(Path.t(), map()) :: :ok
  def installed!(root, manifests) do
    for {app, %{"members" => files}} <- manifests do
      dir = Path.join([root, "deps", app])
      %{type: :directory} = File.lstat!(dir)

      # Hex writes these two metadata files beside the installed sources.
      installed =
        dir
        |> hashes!()
        |> Map.drop(~w(.hex hex_metadata.config))

      unless installed == files, do: raise("installed candidate differs from archive")
    end

    :ok
  end

  defp hashes!(dir) do
    dir
    |> paths!()
    |> Map.new(fn path -> {Path.relative_to(path, dir), digest(File.read!(path))} end)
  end

  defp paths!(dir) do
    Enum.flat_map(File.ls!(dir), fn name ->
      path = Path.join(dir, name)

      case File.lstat!(path).type do
        :directory -> paths!(path)
        :regular -> [path]
        _ -> raise "expected regular files and directories in candidate"
      end
    end)
  end

  defp inventory!(app, root) do
    paths =
      ["lib" | Map.fetch!(@assets, app)]
      |> Enum.flat_map(fn dir ->
        paths!(Path.join(root, dir))
      end)
      |> Enum.map(&Path.relative_to(&1, root))

    Map.new(@root ++ paths, fn relative ->
      name = Path.join(root, relative)
      %{type: :regular} = File.lstat!(name)
      {relative, File.read!(name)}
    end)
  end

  defp regular!(data, opts) do
    archive = {:binary, data}
    {:ok, listing} = :erl_tar.table(archive, [:verbose | opts])
    {:ok, files} = :erl_tar.extract(archive, [:memory | opts])
    members = Map.new(files, fn {name, bytes} -> {List.to_string(name), bytes} end)

    unless Enum.all?(listing, &(elem(&1, 1) == :regular)) and
             length(listing) == length(files) and map_size(members) == length(files),
           do: raise("expected unique regular files in the candidate archive")

    members
  end

  defp digest(bytes), do: Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
