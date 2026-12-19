defmodule Wotex.Modbus.Check.ArchiveInputs do
  @moduledoc false

  @root ~w(.formatter.exs mix.exs README.md usage-rules.md LICENSE NOTICE CHANGELOG.md)
  @assets %{
    wotex: ~w(priv/w3c),
    wotex_runtime: [],
    wotex_modbus: ~w(priv/fixtures)
  }
  @envelope ~w(CHECKSUM VERSION contents.tar.gz metadata.config)

  @max_pinned_bytes 16 * 1024 * 1024
  @type package_name :: :wotex | :wotex_runtime | :wotex_modbus
  @type selection :: :build | {Path.t(), %{required(package_name()) => String.t()}}

  @spec selection!([String.t()]) :: {boolean(), selection()}
  def selection!(["--emit-exchange" | rest]), do: {true, candidates!(rest)}
  def selection!(args), do: {false, candidates!(args)}

  defp candidates!([]), do: :build

  defp candidates!(["--candidates", dir, core, runtime, modbus]) do
    pins = %{wotex: core, wotex_runtime: runtime, wotex_modbus: modbus}

    absolute? = Path.type(dir) == :absolute
    dir = Path.absname(dir)

    unless absolute? and match?({:ok, %{type: :directory}}, File.lstat(dir)) and
             Enum.all?(pins, fn {_, pin} -> Regex.match?(~r/\A[0-9a-f]{64}\z/, pin) end),
           do:
             raise(ArgumentError, "expected an absolute directory and three lowercase SHA-256 pins")

    {dir, pins}
  end

  defp candidates!(_) do
    raise ArgumentError,
          "usage: mix run --no-start bin/check_archive.exs [--emit-exchange] " <>
            "[--candidates DIR CORE_SHA256 RUNTIME_SHA256 MODBUS_SHA256]"
  end

  # Read only the explicit file. The registry serves the same bytes we
  # checked, even if the caller later replaces the source on disk.
  @spec copy_pinned!(Path.t(), Path.t(), String.t()) :: :ok
  def copy_pinned!(dir, destination, expected) do
    path = Path.join(dir, Path.basename(destination))

    with {:ok, %{type: :regular, size: size}} when size in 1..@max_pinned_bytes <-
           File.lstat(path),
         {:ok, bytes} when is_binary(bytes) and byte_size(bytes) == size <-
           File.open(path, [:read, :binary], &IO.binread(&1, size + 1)),
         ^expected <- digest(bytes) do
      File.write!(destination, bytes, [:exclusive])
    else
      _ -> raise "missing, invalid or mismatched pinned archive"
    end
  end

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
