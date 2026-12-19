defmodule WotexLabWorkbench.Documentation.PagefindIndex do
  @moduledoc false

  alias DocShell.Json.Canonical
  alias DocShell.Presentation.SearchAdapter.Output

  # Only the output of the pinned local builder enters here. Pagefind 1.5.2
  # emits filter names and values in map iteration order. Preserve the encoded
  # postings, fragments, terms, sort fields and properties byte for byte.
  @version "1.5.2"
  @signature "pagefind_dcd"

  @doc """
  Orders filter names and values in a local Pagefind 1.5.2 build.

  Checks the builder's digests before replacing filter and language metadata,
  then returns the updated paths and digests. The encoded posting lists and
  other search assets retain their bytes. Rejects unsupported versions,
  missing tables, duplicate references and unreferenced filter files.
  """
  @spec order(Output.t()) ::
          {:ok, Output.t()} | {:error, :invalid_pagefind_index | :unsupported_pagefind_index}
  def order(
        %{contract: %{"builder" => "pagefind", "version" => @version, "path" => script}} = output
      ) do
    base = Path.dirname(script)
    assets = Map.new(output.assets, &{&1.path, &1})
    true = output.contract["digests"] == digests(output.assets)
    entry = Map.fetch!(assets, Path.join(base, "pagefind-entry.json"))

    {:ok, %{"version" => @version, "languages" => languages} = json} =
      DocShell.Json.decode(entry.bytes)

    true = is_map(languages) and map_size(languages) > 0

    {languages, replacements} =
      Enum.map_reduce(languages, %{}, fn {locale, info}, changes ->
        {updated, changes} = language(locale, info, base, assets, changes)
        {{locale, updated}, changes}
      end)

    {:ok, bytes} = Canonical.encode(%{json | "languages" => Map.new(languages)})
    replacements = Map.put(replacements, entry.path, %{entry | bytes: bytes})
    replace(output, replacements)
  rescue
    _ in [MatchError, KeyError, ArgumentError] -> {:error, :invalid_pagefind_index}
  catch
    :error, :data_error -> {:error, :invalid_pagefind_index}
  end

  def order(_), do: {:error, :unsupported_pagefind_index}

  defp replace(output, changes) do
    assets =
      Enum.map(output.assets, fn asset ->
        case Map.fetch(changes, asset.path) do
          {:ok, replacement} ->
            replacement

          :error ->
            false = String.ends_with?(asset.path, [".pf_meta", ".pf_filter"])
            asset
        end
      end)

    contract = Map.put(output.contract, "digests", digests(assets))
    {:ok, %{output | assets: Enum.sort_by(assets, & &1.path), contract: contract}}
  end

  defp digests(assets) do
    digests = Map.new(assets, &{&1.path, Canonical.digest_iodata(&1.bytes)})
    true = map_size(digests) == length(assets)
    digests
  end

  defp language(locale, info, base, assets, changes) do
    %{"hash" => hash, "page_count" => count} = info
    true = String.match?(locale, ~r/\A[a-zA-Z0-9-]{1,63}\z/)
    true = is_binary(hash)
    meta = Map.fetch!(assets, Path.join(base, "pagefind." <> hash <> ".pf_meta"))
    {header, [version, fragments, terms, tables, sorts, properties]} = unpack(meta)
    @version = text(version)
    {4, ^count, _} = head(fragments)
    {4, _, _} = head(terms)
    {4, _, _} = head(sorts)
    {4, _, _} = head(properties)

    {prefix, pairs} = array(tables)

    {pairs, changes} =
      Enum.map_reduce(pairs, changes, fn entry, acc ->
        {name, key} = pair(entry)
        path = Path.join([base, "filter", text(key) <> ".pf_filter"])
        asset = Map.fetch!(assets, path)
        bytes = filter(asset, text(name))
        id = identifier(locale, bytes)
        replacement = %{asset | path: Path.join([base, "filter", id <> ".pf_filter"]), bytes: bytes}
        {{text(name), [0x82, name, encode_text(id)]}, put_change(acc, asset.path, replacement)}
      end)

    ordered = [prefix, sorted(pairs)]
    bytes = pack([header, version, fragments, terms, ordered, sorts, properties])
    id = identifier(locale, bytes)
    replacement = %{meta | path: Path.join(base, "pagefind." <> id <> ".pf_meta"), bytes: bytes}
    {%{info | "hash" => id}, put_change(changes, meta.path, replacement)}
  end

  defp put_change(changes, key, asset) do
    false = Map.has_key?(changes, key)
    Map.put(changes, key, asset)
  end

  defp identifier(locale, bytes) do
    "sha256:" <> hash = Canonical.digest_iodata(bytes)
    locale <> "_" <> hash
  end

  defp filter(asset, expected) do
    {header, [name, values]} = unpack(asset)
    ^expected = text(name)
    {prefix, entries} = array(values)

    keyed =
      Enum.map(entries, fn entry ->
        {label, postings} = pair(entry)
        {4, _, _} = head(postings)
        {text(label), entry}
      end)

    pack([header, name, prefix, sorted(keyed)])
  end

  defp sorted(pairs) do
    true = map_size(Map.new(pairs)) == length(pairs)

    pairs
    |> Enum.sort_by(&elem(&1, 0))
    |> Enum.map(&elem(&1, 1))
  end

  defp pair(bytes) do
    {_, [name, value]} = array(bytes)
    {name, value}
  end

  defp unpack(asset) do
    @signature <> body = :zlib.gunzip(asset.bytes)
    array(body)
  end

  defp pack(body), do: :zlib.gzip([@signature, body])

  # Read only definite CBOR arrays, text and unsigned integers. Use slices to
  # move entire entries without re-encoding page IDs or nested data.
  defp array(bytes) do
    {4, count, rest} = head(bytes)
    {prefix(bytes, rest), items(rest, count, [])}
  end

  defp items(<<>>, 0, acc), do: Enum.reverse(acc)

  defp items(bytes, count, acc) when count > 0 do
    rest = skip(bytes, 1)
    items(rest, count - 1, [prefix(bytes, rest) | acc])
  end

  defp items(_, _, _), do: raise(ArgumentError)

  defp prefix(bytes, rest), do: binary_part(bytes, 0, byte_size(bytes) - byte_size(rest))

  defp skip(rest, 0), do: rest

  defp skip(bytes, left) do
    case head(bytes) do
      {0, _, rest} ->
        skip(rest, left - 1)

      {3, size, rest} ->
        <<_::binary-size(^size), tail::binary>> = rest
        skip(tail, left - 1)

      {4, size, rest} ->
        skip(rest, left - 1 + size)

      _ ->
        raise ArgumentError
    end
  end

  defp head(<<type::3, size::5, rest::binary>>) when size < 24, do: {type, size, rest}
  defp head(<<type::3, 24::5, size, rest::binary>>), do: {type, size, rest}
  defp head(<<type::3, 25::5, size::16, rest::binary>>), do: {type, size, rest}
  defp head(<<type::3, 26::5, size::32, rest::binary>>), do: {type, size, rest}
  defp head(_), do: raise(ArgumentError)

  defp text(bytes) do
    {3, size, text} = head(bytes)
    ^size = byte_size(text)
    true = String.valid?(text)
    text
  end

  defp encode_text(value) when byte_size(value) in 24..255,
    do: <<0x78, byte_size(value), value::binary>>
end
