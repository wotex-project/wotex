defmodule WotexLabWorkbench.Documentation.PagefindIndexTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias DocShell.Json.Canonical
  alias DocShell.Presentation.{Asset, SearchAdapter.Output, SiteSearchEntry}
  alias WotexLabWorkbench.Documentation.{PagefindIndex, SearchAdapter}

  test "independent builds retain both languages and reproduce every browser byte" do
    opts = [path: "docs/search", executable: Path.expand("node_modules/.bin/pagefind")]

    records =
      for locale <- ["en", "sv"], id <- 1..36 do
        key = "#{locale}-#{id}"

        %SiteSearchEntry{
          id: key,
          page_id: key,
          route: "/docs/#{key}/",
          title: "Guide #{key}",
          text: "Public documentation",
          locale: locale,
          collection: "collection_#{rem(id, 4)}",
          kind: if(rem(id, 2) == 1, do: "guide", else: "reference"),
          audience: ["consumer", "author"],
          version: "1.0",
          status: "stable",
          tags: ["tag_#{id}", "Ångström", String.duplicate("x", 32)]
        }
      end

    assert {:ok, first} = SearchAdapter.build(records, opts)
    assert {:ok, ^first} = SearchAdapter.build(records, opts)
    assert {:ok, ^first} = PagefindIndex.order(first)

    table = Map.new(first.assets, &{&1.path, &1.bytes})
    entry = Jason.decode!(table["docs/search/pagefind-entry.json"])
    assert map_size(entry["languages"]) == 2

    for locale <- ["en", "sv"] do
      assert %{"page_count" => 36, "hash" => id} = entry["languages"][locale]
      assert table["docs/search/pagefind.#{id}.pf_meta"]
    end

    for {path, bytes} <- table do
      assert first.contract["digests"][path] == Canonical.digest_iodata(bytes)
    end
  end

  test "filter and option permutations preserve each page list and unrelated bytes" do
    first = index(["kind", "tag"], [{"b", [0, 1]}, {"a", [1]}])
    other = index(["tag", "kind"], [{"a", [1]}, {"b", [0, 1]}])
    assert {:ok, ordered} = PagefindIndex.order(first)
    assert {:ok, ^ordered} = PagefindIndex.order(other)
    assert {:ok, ^ordered} = PagefindIndex.order(ordered)
    assert Enum.find(first.assets, &(&1.path == "s/pagefind.js")) in ordered.assets

    for name <- ["kind", "tag"] do
      expected = filter(name, [{"a", [1]}, {"b", [0, 1]}])
      assert Enum.any?(ordered.assets, &(&1.bytes == expected))
    end

    changed = index(["kind", "tag"], [{"b", [1]}, {"a", [0, 1]}])
    assert {:ok, different} = PagefindIndex.order(changed)
    refute ordered.contract["digests"] == different.contract["digests"]
  end

  test "rejects duplicates, missing and orphan files, stale digests and unsupported formats" do
    valid = index(["kind"], [{"a", [0]}])
    [entry, meta, script, table] = valid.assets
    corrupt = %{table | bytes: <<0>>}
    orphan = %{table | path: "s/filter/unreferenced.pf_filter"}
    unsupported = put_in(valid.contract["version"], "1.6.0")
    assert {:error, :unsupported_pagefind_index} = PagefindIndex.order(unsupported)

    for bad <- [
          index(["kind"], [{"a", [0]}, {"a", [1]}]),
          index(["kind", "kind"], [{"a", [0]}]),
          output([entry, meta, script]),
          output([orphan | valid.assets]),
          output([entry, meta, script, corrupt]),
          output([entry, meta, script, %{table | bytes: filter("tag", [{"a", [1]}])}]),
          output([entry, %{meta | bytes: pack([0x86, 0x9F])}, script, table]),
          output([entry, %{meta | bytes: pack([0x81, 0xF5])}, script, table]),
          output([entry, %{meta | bytes: pack([0x80, 0])}, script, table]),
          %{valid | assets: [entry, meta, script, corrupt]}
        ] do
      assert {:error, :invalid_pagefind_index} = PagefindIndex.order(bad)
    end
  end

  # A two-page index with independently specified definite-length CBOR bytes.
  defp index(names, options) do
    entry =
      Jason.encode!(%{
        "version" => "1.5.2",
        "languages" => %{"en" => %{"hash" => "en_x", "page_count" => 2}}
      })

    refs = Enum.map(names, &[0x82, text(&1), text("en_" <> &1)])
    fragments = [0x82, 0x82, text("en_a"), 2, 0x82, text("en_b"), 7]
    meta = pack([0x86, text("1.5.2"), fragments, 0x80, array(refs), 0x80, 0x80])

    tables =
      for name <- Enum.uniq(names) do
        asset("filter/en_#{name}.pf_filter", filter(name, options))
      end

    output([
      asset("pagefind-entry.json", entry),
      asset("pagefind.en_x.pf_meta", meta),
      asset("pagefind.js", "unchanged") | tables
    ])
  end

  defp output(assets) do
    digests = Map.new(assets, &{&1.path, Canonical.digest_iodata(&1.bytes)})

    %Output{
      assets: assets,
      contract: %{
        "path" => "s/pagefind.js",
        "builder" => "pagefind",
        "version" => "1.5.2",
        "digests" => digests
      }
    }
  end

  defp asset(path, bytes),
    do: %Asset{path: "s/" <> path, bytes: bytes, media_type: "application/octet-stream"}

  defp filter(name, options) do
    pairs = for {label, pages} <- options, do: [0x82, text(label), array(pages)]
    pack([0x82, text(name), array(pairs)])
  end

  defp text(bytes), do: [0x60 + byte_size(bytes), bytes]
  defp array(items), do: [0x80 + length(items), items]
  defp pack(body), do: :zlib.gzip(["pagefind_dcd", body])
end
