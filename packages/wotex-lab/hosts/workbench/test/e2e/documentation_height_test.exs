defmodule WotexLabWorkbenchWeb.E2E.DocumentationHeightTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  import WotexLabWorkbench.Test.DocumentationBrowser

  alias PlaywrightEx.Page
  alias WotexLabWorkbench.Sessions
  alias WotexLabWorkbench.Test.PublicationBatches
  alias WotexLabWorkbenchWeb.Endpoint

  # This is an independent Firefox check. Keep the Chromium viewport and
  # accessibility checks in DocumentationPublicationTest on both publications.
  @moduletag :e2e
  @moduletag :documentation
  @moduletag browser_launch_timeout: 15_000
  @moduletag browser_context_opts: [service_workers: "block"]
  @moduletag timeout: 1_800_000

  @strip 4096

  setup_all do
    assert Application.fetch_env!(:phoenix_test, :playwright)[:browser] == :firefox
    assert is_nil(System.get_env("WOTEX_LAB_ARCHIVE_PORT"))
    theme = System.fetch_env!("WOTEX_LAB_DOCUMENTATION_THEME")
    assert theme in ~w(light dark contrast)

    {root, docs, digest} = publication!("WOTEX_LAB_DOCUMENTATION")
    {prefix, other, pin} = publication!("WOTEX_LAB_DOCUMENTATION_PREFIXED")
    assert digest != pin
    assert docs["base_path"] == "/docs/"
    assert Regex.match?(~r{\A/[A-Za-z0-9._-]+/docs/\z}, other["base_path"])
    assert docs["cohort_digest"] == other["cohort_digest"]
    assert docs["profile"] == other["profile"]
    directory = System.fetch_env!("WOTEX_LAB_DOCUMENTATION_BATCH_DIR")
    assert Path.type(directory) == :absolute and File.dir?(directory)
    {:ok, {_, port}} = Endpoint.server_info(:http)

    %{
      origins: Keyword.merge(serve!(root, port), prefix: serve_static!(prefix)),
      directory: directory,
      batches: pair!(docs["routes"], other),
      cohort: docs["cohort_digest"],
      publication: digest,
      full_height: %{theme: theme, prefix: pin}
    }
  end

  setup :offline

  for width <- [320, 1280] do
    @tag :documentation_batch
    test "complete article height on three mounts at #{width} CSS pixels", ctx do
      width = unquote(width)
      index = String.to_integer(System.fetch_env!("WOTEX_LAB_DOCUMENTATION_BATCH"))
      assert index in 1..length(ctx.batches)
      pages = Enum.fetch!(ctx.batches, index - 1)
      count = Sessions.count()
      select_theme(ctx)
      resize(ctx.conn, width)

      for page <- pages do
        compare(ctx, page, width)
        refute Enum.any?(requests(), &String.contains?(&1, "pagefind"))
      end

      assert_clean_browser()
      assert Sessions.count() == count
      :ok = PublicationBatches.record!(ctx.directory, ctx, index, width)
    end
  end

  @tag :documentation_coverage
  test "full-height checks cover every route on both publications", ctx do
    assert :ok = PublicationBatches.verify!(ctx.directory, ctx)
  end

  defp publication!(env) do
    root = System.fetch_env!(env <> "_ARTIFACT")
    pin = System.fetch_env!(env <> "_DIGEST")
    assert Path.type(root) == :absolute
    assert Regex.match?(~r/\Asha256:[0-9a-f]{64}\z/, pin)
    publication = read(root, "publication-manifest.json")
    docs = read(root, "site-manifest.json")
    assert publication["output_digest"] == pin
    assert publication["documentation_base_path"] == docs["base_path"]
    assert publication["cohort_digest"] == docs["cohort_digest"]
    {root, docs, pin}
  end

  defp read(root, file) do
    root
    |> Path.join(file)
    |> File.read!()
    |> JSON.decode!()
  end

  defp pair!(routes, other) do
    prefix = String.replace_suffix(other["base_path"], "/docs/", "")
    pages = Map.new(other["routes"], &{&1["route"], &1})
    assert map_size(pages) == length(other["routes"])
    assert length(routes) == map_size(pages)

    routes
    |> Enum.map(fn page ->
      alternate = Map.fetch!(pages, prefix <> page["route"])
      assert Map.fetch!(page, "id") == Map.fetch!(alternate, "id")
      Map.put(page, :alternate, alternate)
    end)
    |> PublicationBatches.split!()
  end

  defp select_theme(%{batches: [[page | _] | _]} = ctx) do
    resize(ctx.conn, 1280)
    theme = ctx.full_height.theme

    for {kind, origin} <- ctx.origins do
      ctx.conn
      |> visit(origin <> route(page, kind)["route"])
      |> assert_has(".lab-docs[data-doc-view]")
      |> press(".doc-reader-settings > summary", "Enter")
      |> click_button(nil, String.capitalize(theme), exact: true)
      |> assert_has(".doc-shell[data-wotex-theme='#{theme}']")
      |> press(".doc-reader-settings > summary", "Enter")
    end
  end

  defp resize(conn, width) do
    PhoenixTest.Playwright.unwrap(conn, fn %{page_id: page} ->
      command(page, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})
    end)
  end

  defp route(page, :prefix), do: page.alternate
  defp route(page, _), do: page

  defp compare(ctx, page, width) do
    views =
      for {kind, origin} <- ctx.origins do
        target = route(page, kind)
        conn = PhoenixTest.Playwright.visit(ctx.conn, origin <> target["route"], timeout: 15_000)
        assert_has(conn, "article", timeout: 15_000)
        id = settle(conn)
        expected = [width, ctx.full_height.theme, ctx.cohort, Map.fetch!(target, "content_digest")]
        height = measure(conn, expected)
        strips = for top <- 0..(height - 1)//@strip, do: capture(id, width, top, height)
        assert height == measure(conn, expected)
        assert_clean_browser()
        {kind, height, strips}
      end

    [{:live, height, first} | others] = views
    label = "#{page["route"]} at #{width}px in #{ctx.full_height.theme}"

    for {kind, size, strips} <- others do
      assert size == height and length(strips) == length(first),
             "Different #{kind} height for #{label}"

      for {{a, b}, index} <- Enum.with_index(Enum.zip(first, strips)) do
        assert a == b, "Different #{kind} image at strip #{index} for #{label}"
      end
    end

    Mix.shell().info("Compared #{label} across #{height}px (#{length(first)} images per mount)")
  end

  defp measure(conn, expected) do
    [actual, height, true] =
      value(conn, """
      (() => {
        const {wotexTheme, cohortDigest, contentDigest} = document.querySelector('.doc-shell').dataset
        return [[innerWidth, wotexTheme, cohortDigest, contentDigest],
          document.documentElement.scrollHeight,
          innerHeight === 900 && devicePixelRatio === 1 && scrollX === 0 && scrollY === 0 &&
          document.documentElement.scrollWidth <= innerWidth &&
          Array.from(document.querySelectorAll('article pre')).every(el => el.scrollWidth <= el.clientWidth)]
      })()
      """)

    assert actual == expected
    assert height >= 900
    height
  end

  defp capture(id, width, top, total) do
    height = min(@strip, total - top)
    clip = %{x: 0, y: top, width: width, height: height}

    assert {:ok, encoded} =
             Page.screenshot(id, full_page: true, clip: clip, timeout: 20_000)

    png = Base.decode64!(encoded)
    assert <<137, "PNG", 13, 10, 26, 10, 13::32, "IHDR", ^width::32, ^height::32, _::binary>> = png
    :crypto.hash(:sha256, png)
  end
end
