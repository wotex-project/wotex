defmodule WotexLabWorkbench.DocumentationIndexTest do
  @moduledoc false

  use ExUnit.Case, async: false

  import WotexLabWorkbench.Test.DocumentationFixture

  alias WotexLabWorkbench.Documentation
  alias WotexLabWorkbench.Documentation.{Index, Reader}

  @moduletag :tmp_dir
  @app :wotex_lab_workbench
  @home "/docs/start/"
  @page "family_docs:start"

  setup %{tmp_dir: directory} do
    keys = [:documentation_site, :documentation_site_path]
    previous = Map.new(keys, &{&1, Application.fetch_env(@app, &1)})

    on_exit(fn ->
      for {key, value} <- previous do
        case value do
          {:ok, prior} -> Application.put_env(@app, key, prior)
          :error -> Application.delete_env(@app, key)
        end
      end
    end)

    path = Path.join(directory, "site.etf")
    Application.delete_env(@app, :documentation_site)
    Application.put_env(@app, :documentation_site_path, path)
    site = site_fixture()
    bytes = :erlang.term_to_binary(site)
    File.write!(path, bytes)
    %{site: site, path: path, bytes: bytes}
  end

  test "an exact file reuses a complete protected index while public lookups keep the site", %{
    site: site,
    bytes: bytes
  } do
    assert :miss = Index.lookup(bytes, @home)
    assert {:ok, %Reader{} = reader, page} = Documentation.for_reader(@home)
    owner = start_supervised!(Documentation.index_child())
    assert :ets.info(Index, :owner) == owner
    assert :ets.info(Index, :protection) == :protected
    assert :ets.info(Index, :compressed)
    assert_raise ArgumentError, fn -> :ets.insert(Index, {:reader, nil}) end

    assert {:ok, ^reader, ^page} = Index.lookup(bytes, @home)
    assert :miss = Index.lookup(bytes <> "!", @home)
    assert {:ok, ^site, ^page, context} = Documentation.fetch_route(@home)
    assert context.search["records"] == site.search
    assert {:ok, ^site} = Documentation.site()

    session = :trace.session_create(__MODULE__, self(), [])
    function = {Reader, :new, 2}

    try do
      assert 1 = :trace.function(session, function, true, [:call_count])
      assert {:ok, ^reader, ^page} = Documentation.for_reader(@home)
      assert {:ok, ^reader, nil} = Documentation.for_reader("/docs/missing/")
      assert {:redirect, @home} = Documentation.for_reader("/docs/")
      assert {:call_count, 0} = :trace.info(session, function, :call_count)

      stop_supervised!(Index)
      assert :undefined == :ets.whereis(Index)
      assert {:ok, ^reader, ^page} = Documentation.for_reader(@home)
      assert {:call_count, 1} = :trace.info(session, function, :call_count)
    after
      :trace.session_destroy(session)
    end
  end

  test "the file content wins even with unchanged length, digest field and timestamp", %{
    site: site,
    path: path,
    bytes: bytes
  } do
    mtime = File.stat!(path).mtime
    assert is_pid(start_supervised!(Documentation.index_child()))

    changed = put_in(site.pages[@page].title, "Later")
    replacement = :erlang.term_to_binary(changed)
    assert byte_size(bytes) == byte_size(replacement)
    File.write!(path, replacement)
    File.touch!(path, mtime)
    assert {:ok, _, %{title: "Later"}} = Documentation.for_reader(@home)
    assert {:ok, ^changed, _, _} = Documentation.fetch_route(@home)
    assert :miss = Index.lookup(replacement, @home)

    File.write!(path, bytes)
    assert {:ok, _, %{title: "Start"}} = Documentation.for_reader(@home)
    Application.put_env(@app, :documentation_site, changed)
    assert {:ok, _, %{title: "Later"}} = Documentation.for_reader(@home)
    Application.put_env(@app, :documentation_site, :invalid)
    assert {:error, :invalid_documentation_site} = Documentation.for_reader(@home)
  end

  test "missing, linked, oversized and damaged artifacts never fall back to earlier pages", %{
    site: site,
    path: path,
    bytes: bytes
  } do
    assert is_pid(start_supervised!(Documentation.index_child()))
    File.rename!(path, path <> ".old")
    assert {:error, {:documentation_site_unavailable, :enoent}} = Documentation.for_reader(@home)
    File.ln_s!(path <> ".old", path)
    assert {:error, :invalid_documentation_site_artifact} = Documentation.for_reader(@home)
    File.rm!(path)

    put_oversized_site!(path)
    assert %File.Stat{type: :regular, size: 268_435_457} = File.lstat!(path)
    assert {:error, :invalid_documentation_site_artifact} = Documentation.for_reader(@home)
    File.rm!(path)

    for damaged <- [
          binary_part(bytes, 0, byte_size(bytes) - 1),
          bytes <> "!",
          :erlang.term_to_binary(%{site | cohort_digest: "bad"}),
          :erlang.term_to_binary(Map.delete(site, :metadata)),
          :erlang.term_to_binary(%{site | pages: %{}})
        ] do
      File.write!(path, damaged)
      assert {:error, _} = Documentation.for_reader(@home)
      assert {:error, _} = Documentation.site()
    end
  end

  defp put_oversized_site!(path) do
    if System.get_env("WOTEX_LAB_REFERENCE_ARCHIVE") == "1" do
      source = System.fetch_env!("WOTEX_LAB_REFERENCE_OVERSIZED_SITE")
      assert %File.Stat{type: :regular, mode: mode} = File.lstat!(source)
      assert Bitwise.band(mode, 0o777) == 0o400
      File.ln!(source, path)
    else
      :ok =
        File.open!(path, [:write, :binary, :exclusive], &:file.pwrite(&1, 256 * 1024 * 1024, "!"))
    end
  end

  test "redirects beat pages and no invalid route can select a page", %{site: site, path: path} do
    very_long = "/" <> String.duplicate("a", 2048)
    routes = Map.merge(site.routes, %{"/docs/" => @page, very_long => @page, "/lost" => "gone"})
    File.write!(path, :erlang.term_to_binary(%{site | routes: routes}, [:compressed]))

    for phase <- [:cold, :shared] do
      if phase == :shared, do: assert(is_pid(start_supervised!(Documentation.index_child())))
      assert {:redirect, @home} = Documentation.fetch_route("/docs/")
      assert {:redirect, @home} = Documentation.for_reader("/docs/")

      for route <- [very_long, "/lost", "/missing"] do
        assert {:error, :documentation_not_found} = Documentation.fetch_route(route)
        assert {:ok, %Reader{home: @home}, nil} = Documentation.for_reader(route)
      end
    end
  end

  test "a missing or over-budget index never prevents a direct read", %{
    bytes: bytes,
    site: site,
    path: path
  } do
    assert :ignore = Index.start_link({fn -> {:ok, bytes, site} end, 1})
    assert :ignore = Index.start_link({fn -> raise "incomplete" end, 10_000})
    assert :undefined == :ets.whereis(Index)
    assert :undefined == :ets.whereis(Index.Building)
    assert {:ok, _, %{title: "Start"}} = Documentation.for_reader(@home)

    {Index, settings} = Documentation.index_child()

    invalid_search = :erlang.term_to_binary(%{site | search: [nil]})

    for data <- ["", <<131, 80, 268_435_457::32>>, invalid_search] do
      File.write!(path, data)
      assert :ignore = Index.start_link(settings)
      assert :undefined == :ets.whereis(Index)
    end

    File.rm!(path)
    assert :ignore = Index.start_link(settings)
    assert {:error, _} = Documentation.for_reader(@home)
  end

  test "site overrides and embedded search stay independent of the shared table", %{
    site: site,
    path: path
  } do
    {Index, settings} = Documentation.index_child()
    Application.put_env(@app, :documentation_site, site)
    assert :ignore = Index.start_link(settings)
    Application.delete_env(@app, :documentation_site)

    embedded = %{site | metadata: %{}}
    File.write!(path, :erlang.term_to_binary(embedded))
    assert :ignore = Index.start_link(settings)
    assert {:ok, reader, _} = Documentation.for_reader(@home)
    assert reader.search["contract"] == %{"algorithm" => "embedded/v1"}
    assert reader.search["records"] == site.search
    assert reader.filters["tag"] == ["start"]
    assert Reader.new(reader) === reader
  end

  test "API and package links keep first matches, decoded text and distinct filter choices", %{
    site: site
  } do
    [entry] = site.search

    first = %{
      entry
      | title: "Ω",
        route: "/docs/za%3F/?one#two",
        kind: "module",
        tags: ["scope:package", "a"]
    }

    duplicate = %{first | title: "Other", route: "/docs/za%3F/#alt"}

    second = %{
      first
      | collection: "a",
        route: "https://example.invalid/docs/b/#api",
        kind: "openapi"
    }

    reader = Reader.new(%{site | search: [first, duplicate, second, entry]})

    assert [{"a", [%{route: "/docs/b/"}]}, {"family_docs", [%{title: "Ω", route: "/docs/za%3F/"}]}] =
             reader.api

    assert [%{route: "/docs/b/"}, %{route: "/docs/za%3F/"}] = reader.packages
    assert reader.filters["collection"] == ["a", "family_docs"]
    assert reader.filters["kind"] == ["guide", "module", "openapi"]
    assert reader.filters["tag"] == ["a", "scope:package", "start"]
  end

  test "concurrent readers never combine two generations", %{site: site, path: path, bytes: bytes} do
    other = put_in(%{site | title: "Changed"}.pages[@page].title, "Later")
    changed = :erlang.term_to_binary(other)
    owner = self()
    assert is_pid(start_supervised!(Documentation.index_child()))

    workers =
      for _ <- 1..8 do
        Task.async(fn ->
          send(owner, :ready)

          receive do
            :read -> :ok
          end

          for _ <- 1..60 do
            assert {:ok, reader, page} = Documentation.for_reader(@home)
            assert {reader.title, page.title} in [{site.title, "Start"}, {"Changed", "Later"}]
          end
        end)
      end

    for _ <- workers, do: assert_receive(:ready)
    for worker <- workers, do: send(worker.pid, :read)

    for data <- [changed, bytes, changed, bytes] do
      File.write!(path <> ".new", data)
      File.rename!(path <> ".new", path)
      assert {:ok, _, _} = Documentation.for_reader(@home)
      stop_supervised!(Index)
      assert is_pid(start_supervised!(Documentation.index_child()))
    end

    Task.await_many(workers, 10_000)
  end
end
