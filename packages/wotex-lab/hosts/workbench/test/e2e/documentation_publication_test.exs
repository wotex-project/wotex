defmodule WotexLabWorkbenchWeb.E2E.DocumentationPublicationTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  import WotexLabWorkbench.Test.DocumentationBrowser

  alias PlaywrightEx.Frame
  alias Wotex.Lab.Docs.Catalogue
  alias WotexLabWorkbench.{Documentation, Sessions}
  alias WotexLabWorkbench.Documentation.DesignContract
  alias WotexLabWorkbench.Test.{BrowserAccessibility, PublicationBatches, ReaderViewport}
  alias WotexLabWorkbenchWeb.Endpoint

  # Explicit file selection keeps this separate from the self-contained fixture.
  # A missing or incomplete publication must fail the requested run.
  @moduletag :e2e
  @moduletag :documentation
  # Use the same rasterizer throughout long sequences of reader comparisons.
  @moduletag browser_launch_opts: [args: ["--disable-gpu-rasterization"]]
  @moduletag browser_launch_timeout: 15_000
  @moduletag browser_context_opts: [service_workers: "block"]
  @moduletag timeout: 360_000

  @examples ~w(
    api/wotex-streams/wotex-streams-rtp/function/ingest-6/
    specifications/wotex-streams/wst-02-protocol-profile-allocation/
    evidence/wotex-streams/installed-streams-2026-12/
  )

  setup_all do
    root = System.fetch_env!("WOTEX_LAB_DOCUMENTATION_ARTIFACT")
    assert Path.type(root) == :absolute
    publication = read(root, "publication-manifest.json")
    docs = read(root, "site-manifest.json")
    base = docs["base_path"]
    assert base == publication["documentation_base_path"]
    assert Regex.match?(~r{\A/(?:[A-Za-z0-9._-]+/)?docs/\z}, base)

    assert publication["storybook_base_path"] ==
             String.replace_suffix(base, "/docs/", "/design-system/")

    port = live_port(base)
    origins = serve!(root, port)
    heads = check_generation(root, publication, docs)

    # Workbench mounts at /docs/. A repository prefix belongs to static hosting.
    surfaces = if base == "/docs/", do: origins, else: Keyword.take(origins, [:static])

    %{
      origins: surfaces,
      heads: heads,
      base: base,
      batches: PublicationBatches.split!(docs["routes"]),
      publication: publication["output_digest"],
      pages: examples(docs["routes"], base),
      cohort: docs["cohort_digest"]
    }
  end

  setup :offline

  for width <- [320, 1280] do
    @tag :documentation_publication
    test "source entry points and reference pages at #{width} CSS pixels", ctx do
      width = unquote(width)
      assert_pages(ctx, ctx.pages, width)
      archive_checked("viewport_#{width}")
    end

    @tag :documentation_batch
    @tag timeout: 900_000
    test "all pages in the selected batch at #{width} CSS pixels", ctx do
      width = unquote(width)
      assert is_nil(System.get_env("WOTEX_LAB_ARCHIVE_PORT"))
      index = String.to_integer(System.fetch_env!("WOTEX_LAB_DOCUMENTATION_BATCH"))

      assert index in 1..length(ctx.batches)
      pages = Enum.fetch!(ctx.batches, index - 1)
      directory = results!(ctx)
      assert_pages(ctx, pages, width)
      :ok = PublicationBatches.record!(directory, ctx, index, width)
      Mix.shell().info("Checked batch #{index}/#{length(ctx.batches)} at #{width}px")
    end
  end

  @tag :documentation_coverage
  test "browser checks cover the whole publication at both widths", ctx do
    assert :ok = PublicationBatches.verify!(results!(ctx), ctx)
  end

  @tag :documentation_publication
  test "the published index answers a module query without external requests", ctx do
    count = Sessions.count()

    for {kind, origin} <- ctx.origins do
      conn =
        ctx.conn
        |> visit(origin <> ctx.base <> "start/")
        |> click_button("Search documentation")

      assert {:ok, _} =
               Frame.fill(conn.frame_id,
                 selector: "[data-doc-search-input]",
                 value: "Wotex.Streams.RTP",
                 timeout: 5_000
               )

      assert_has(conn, "[data-doc-search-results][data-doc-search-state='ready']",
        text: "Wotex.Streams.RTP",
        timeout: 15_000
      )

      paths = requests()
      assert Enum.any?(paths, &String.ends_with?(&1, "/pagefind.js"))
      assert Enum.any?(paths, &String.contains?(&1, ".pf_"))
      BrowserAccessibility.audit(conn, {kind, :results})
      assert_clean_browser()
    end

    assert Sessions.count() == count
    archive_checked("search")
  end

  defp results!(ctx) do
    directory = System.fetch_env!("WOTEX_LAB_DOCUMENTATION_BATCH_DIR")
    assert Path.type(directory) == :absolute
    assert File.dir?(directory)
    assert ctx.publication == System.fetch_env!("WOTEX_LAB_DOCUMENTATION_DIGEST")
    assert Regex.match?(~r/\Asha256:[0-9a-f]{64}\z/, ctx.publication)
    directory
  end

  defp assert_pages(ctx, pages, width) do
    count = Sessions.count()
    command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

    for page <- pages do
      views =
        for {kind, origin} <- ctx.origins do
          conn =
            ctx.conn
            |> PhoenixTest.Playwright.visit(origin <> page["route"], timeout: 15_000)
            |> assert_has("article", timeout: 15_000)

          check_article(conn, page, ctx.cohort, width)
          assert_header(conn, width)
          BrowserAccessibility.audit(conn, {kind, page["route"], width})
          assert_clean_browser()

          semantics = reader(conn)
          head = Map.fetch!(ctx.heads, page["id"])
          assert semantics["documentTitle"] == head.title
          assert semantics["lang"] == head.lang
          assert semantics["dir"] == head.dir

          {semantics, BrowserAccessibility.snapshot(conn.frame_id, "article"),
           ReaderViewport.capture(conn)}
        end

      label = "#{page["route"]} at #{width}px"

      case views do
        [{_, _, _}] when ctx.base != "/docs/" ->
          :ok

        [{live, live_tree, live_view}, {static, static_tree, static_view}] ->
          assert live == static, "Article differs at #{label}"
          assert live_tree == static_tree, "Accessibility tree differs at #{label}"
          ReaderViewport.assert_same(ctx.conn, live_view, static_view, label)
      end

      refute Enum.any?(requests(), &String.contains?(&1, "pagefind"))
    end

    assert Sessions.count() == count
  end

  # The archive runner also checks the session count inside the release VM.
  defp live_port(base) do
    case System.get_env("WOTEX_LAB_ARCHIVE_PORT") do
      nil ->
        {:ok, {_, port}} = Endpoint.server_info(:http)
        port

      value ->
        assert base == "/docs/"
        port = String.to_integer(value)
        assert port in 1..65_535
        port
    end
  end

  defp archive_checked(check) do
    if System.get_env("WOTEX_LAB_ARCHIVE_PORT") do
      Mix.shell().info("WORKBENCH_JOURNEY #{check}")
    end
  end

  defp check_generation(root, publication, docs) do
    {:ok, cohort} = Catalogue.load(Path.join(root, ".wotex/cohort.json"))
    if cohort["profile"] == "release", do: assert(:ok == Catalogue.validate_locked(cohort))
    {:ok, site} = Documentation.site()
    {:ok, design} = DesignContract.current()
    prefix = String.trim(publication["storybook_base_path"], "/")
    stories = read(root, Path.join(prefix, "storybook-manifest.json"))

    assert docs["generation_id"] == site.generation_id
    assert docs["base_path"] == site.base_path
    assert docs["profile"] == cohort["profile"]
    assert docs["profile"] == site.profile
    assert docs["cohort_digest"] == publication["cohort_digest"]
    assert docs["cohort_digest"] == site.cohort_digest
    assert stories["design_system"] == design
    assert publication["design_system"] == design
    assert site.metadata["design_system"] == design
    assert length(docs["routes"]) == map_size(site.routes)

    for entry <- docs["routes"] do
      assert %{"id" => id, "route" => route, "content_digest" => digest} = entry
      assert Map.fetch!(site.routes, route) == id
      assert Map.fetch!(site.pages, id).content_digest == digest
    end

    heads = Map.new(site.pages, fn {id, page} -> {id, Documentation.PageHead.build(page, site)} end)
    titles = Enum.map(heads, fn {_, head} -> String.downcase(head.title) end)
    duplicates = titles -- Enum.uniq(titles)
    assert duplicates == [], "Ambiguous document titles: #{inspect(duplicates)}"
    heads
  end

  defp examples(routes, base) do
    entries =
      Enum.filter(routes, fn %{"route" => route} ->
        route == base <> "start/" or String.ends_with?(route, "/readme/")
      end)

    ids = Enum.map(entries, &hd(String.split(&1["id"], ":", parts: 2)))
    expected = Enum.map(Catalogue.source_ids(), &String.replace(&1, "-", "_"))
    assert Enum.sort(ids) == Enum.sort(expected)
    index = Map.new(routes, &{&1["route"], &1})
    assert map_size(index) == length(routes)

    entries ++ Enum.map(@examples, &Map.fetch!(index, base <> &1))
  end

  defp check_article(conn, page, cohort, width) do
    assert value(conn, "document.querySelector('.doc-shell').dataset.cohortDigest") == cohort

    assert value(conn, "document.querySelector('.doc-shell').dataset.contentDigest") ==
             page["content_digest"]

    assert value(conn, "innerWidth") == width

    assert value(conn, """
           document.documentElement.scrollWidth <= innerWidth &&
             Array.from(document.querySelectorAll('article pre')).every(block =>
               block.scrollWidth <= block.clientWidth)
           """),
           "Overflow at #{page["route"]}"
  end

  defp read(root, path) do
    root
    |> Path.join(path)
    |> File.read!()
    |> JSON.decode!()
  end
end
