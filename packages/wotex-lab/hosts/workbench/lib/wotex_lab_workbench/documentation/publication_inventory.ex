defmodule WotexLabWorkbench.Documentation.PublicationInventory do
  @moduledoc false

  alias DocShell.Json.Canonical
  alias DocShell.Presentation.Limits
  alias Wotex.Lab.Evidence.Digest
  alias WotexLabWorkbench.Documentation.DesignContract

  @site "site-manifest.json"
  @hosted ".wotex/hosted-site.json"
  @catalogue ".wotex/cohort.json"
  @artifact ".wotex/site.etf"
  @max_site_bytes 256 * 1_024 * 1_024

  # Compare raw relative names to the walked tree before joining any declared
  # file path. The hashed bytes are exactly the bytes written to the new tree.
  @doc false
  @spec stage(Path.t(), Path.t(), [String.t()], map()) :: :ok | {:error, term()}
  def stage(source, destination, files, manifest) do
    with {:ok, limits} <- Limits.new(),
         {:ok, entries} <- inventory(manifest, limits),
         :ok <- check_routes(manifest, entries, limits),
         {:ok, search} <- search_copies(manifest, entries),
         true <- Enum.all?([@site, @hosted, @catalogue, @artifact], &(&1 in files)),
         {:ok, metadata} <- read(source, @hosted, 65_536),
         {:ok, hosted} <- hosted_entries(metadata, manifest, limits),
         expected = Map.merge(entries, Map.merge(search, hosted)),
         true <- Enum.sort([@site, @hosted | Map.keys(expected)]) == files,
         {:ok, bytes} <- read(source, @site, limits.max_file_bytes),
         {:ok, ^manifest} <- DocShell.Json.decode(bytes),
         :ok <- write(destination, @site, bytes),
         :ok <- write(destination, @hosted, metadata) do
      copy(source, destination, expected)
    else
      {:error, _} = error -> error
      _ -> {:error, :invalid_documentation_inventory}
    end
  end

  @doc false
  @spec stage_hosted(Path.t(), Path.t(), [String.t()], String.t()) :: :ok | {:error, term()}
  def stage_hosted(source, destination, files, digest) do
    with {:ok, metadata} <- read(source, @hosted, 65_536),
         ^digest <- Digest.bytes(metadata),
         {:ok, limits} <- Limits.new(),
         {:ok, static} <- read(source, @site, limits.max_file_bytes),
         {:ok, %{"profile" => "release", "base_path" => "/docs/"} = manifest} <-
           DocShell.Json.decode(static),
         {:ok, hosted} <- hosted_entries(metadata, manifest, limits),
         {:ok, entries} <- inventory(manifest, limits),
         :ok <- check_routes(manifest, entries, limits),
         {:ok, search} <- search_copies(manifest, entries),
         expected = Map.merge(search, hosted),
         true <- Enum.sort([@hosted | Map.keys(expected)]) == files,
         :ok <- write(destination, @hosted, metadata) do
      copy(source, destination, expected)
    else
      {:error, _} = error -> error
      _ -> {:error, :invalid_release_documentation}
    end
  end

  defp inventory(
         %{
           "schema_version" => "doc-shell-static-site/v1",
           "manifest_file" => @site,
           "profile" => profile,
           "generation_id" => generation,
           "cohort_digest" => cohort,
           "files" => files
         },
         limits
       )
       when profile in ["release", "rolling"] and is_binary(generation) and generation != "" and
              is_list(files) and files != [] and length(files) <= limits.max_output_files do
    with true <- digest?(cohort),
         true <- Enum.all?(files, &entry?(&1, limits)),
         true <- Enum.sum_by(files, & &1["size"]) <= limits.max_output_bytes,
         entries = Map.new(files, &{&1["path"], {&1["size"], &1["digest"]}}),
         true <- map_size(entries) == length(files) do
      {:ok, entries}
    end
  end

  defp inventory(_, _), do: {:error, :invalid_documentation_inventory}

  defp entry?(%{"path" => path, "size" => size, "digest" => digest}, limits)
       when is_binary(path) and is_integer(size) and size >= 0 and size <= limits.max_file_bytes do
    safe?(path) and not String.starts_with?(path, ".wotex/") and path != @site and digest?(digest)
  end

  defp entry?(_, _), do: false

  defp check_routes(
         %{"base_path" => base, "routes" => routes, "redirects" => redirects},
         files,
         limits
       )
       when is_list(routes) and routes != [] and length(routes) <= limits.max_pages and
              is_list(redirects) and length(redirects) <= limits.max_redirects do
    with true <- Enum.all?(routes, &route?(&1, base, files)),
         true <- MapSet.size(MapSet.new(routes, & &1["id"])) == length(routes),
         targets = MapSet.new(routes, & &1["route"]),
         true <- MapSet.size(targets) == length(routes),
         true <- Enum.all?(redirects, &redirect?(&1, base, files, targets)),
         all = routes ++ redirects,
         true <- MapSet.size(MapSet.new(all, & &1["file"])) == length(all) do
      :ok
    end
  end

  defp check_routes(_, _, _), do: {:error, :invalid_documentation_routes}

  defp route?(
         %{"id" => id, "route" => route, "file" => file, "content_digest" => digest},
         base,
         files
       ),
       do: is_binary(id) and id != "" and digest?(digest) and output?(route, file, base, files)

  defp route?(_, _, _), do: false

  defp redirect?(%{"from" => from, "file" => file, "to" => to}, base, files, targets),
    do: MapSet.member?(targets, to) and output?(from, file, base, files)

  defp redirect?(_, _, _, _), do: false

  defp output?(route, file, base, files) when is_binary(route) do
    suffix = if String.ends_with?(route, "/"), do: "index.html", else: ""

    String.starts_with?(route, base) and Map.has_key?(files, file) and
      "/" <> file == route <> suffix
  end

  defp output?(_, _, _, _), do: false

  defp search_copies(
         %{"base_path" => base, "search" => %{"digests" => digests, "path" => path}},
         entries
       )
       when is_map(digests) and map_size(digests) > 0 and is_binary(path) do
    with true <- Enum.any?(Map.keys(digests), &(base <> &1 == path)),
         {:ok, "sha256:" <> namespace} <- Canonical.digest(digests) do
      prefix = String.trim_leading(base, "/")

      Enum.reduce_while(digests, {:ok, %{}}, fn {relative, digest}, {:ok, acc} ->
        case Map.fetch(entries, prefix <> relative) do
          {:ok, {size, ^digest}} when size > 0 ->
            copy = ".wotex/search/" <> namespace <> "/" <> relative
            {:cont, {:ok, Map.put(acc, copy, {size, digest})}}

          _ ->
            {:halt, {:error, {:invalid_documentation_search_asset, relative}}}
        end
      end)
    end
  end

  defp search_copies(_, _), do: {:error, :invalid_documentation_search_manifest}

  defp hosted_entries(bytes, manifest, limits) do
    with {:ok, design} <- DesignContract.current(),
         {:ok, identity} <- Canonical.digest(manifest),
         {:ok,
          %{
            "schema_version" => "wotex-built-in-documentation/v2",
            "site_schema" => "doc-shell-site/v1",
            "artifact" => @artifact,
            "artifact_digest" => site,
            "catalogue_digest" => catalogue,
            "static_manifest_digest" => ^identity,
            "design_system" => ^design
          } = metadata} <- DocShell.Json.decode(bytes),
         true <- digest?(site) and digest?(catalogue),
         true <- Enum.all?(~w(generation_id profile cohort_digest), &(metadata[&1] == manifest[&1])) do
      {:ok,
       %{
         @artifact => {{:max, @max_site_bytes}, site},
         @catalogue => {{:max, limits.max_file_bytes}, catalogue}
       }}
    else
      _ -> {:error, :invalid_hosted_documentation_manifest}
    end
  end

  defp copy(source, destination, expected) do
    Enum.reduce_while(expected, :ok, fn {name, {size, digest}}, :ok ->
      ceiling =
        case size do
          {:max, maximum} -> maximum
          exact -> exact
        end

      with {:ok, bytes} <- read(source, name, ceiling),
           true <- is_tuple(size) or byte_size(bytes) == size,
           ^digest <- Digest.bytes(bytes),
           :ok <- write(destination, name, bytes) do
        {:cont, :ok}
      else
        {:error, reason} -> {:halt, {:error, {:publication_file_failed, name, reason}}}
        _ -> {:halt, {:error, {:publication_file_mismatch, name}}}
      end
    end)
  end

  defp read(root, name, limit) do
    path = Path.join(root, name)

    with {:ok, %{type: :regular, size: size}} when size <= limit <- File.lstat(path),
         {:ok, bytes} when is_binary(bytes) and byte_size(bytes) == size <-
           File.open(path, [:read, :binary], &read_bytes(&1, size)) do
      {:ok, bytes}
    else
      _ -> {:error, {:invalid_publication_file, name}}
    end
  end

  defp read_bytes(file, size) do
    case IO.binread(file, size + 1) do
      :eof when size == 0 -> ""
      bytes -> bytes
    end
  end

  defp write(root, name, bytes) do
    path = Path.join(root, name)

    with :ok <- File.mkdir_p(Path.dirname(path)) do
      File.write(path, bytes, [:binary, :exclusive])
    end
  end

  defp safe?(name) do
    not String.contains?(name, ["\\", <<0>>]) and
      Enum.all?(String.split(name, "/"), &(&1 not in ["", ".", ".."]))
  end

  defp digest?("sha256:" <> hex), do: Regex.match?(~r/\A[0-9a-f]{64}\z/, hex)
  defp digest?(_), do: false
end
