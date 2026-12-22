defmodule WotexLabWorkbenchWeb.E2E.DocumentationTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  import WotexLabWorkbench.Test.DocumentationBrowser

  alias PlaywrightEx.{Frame, Page, Route}
  alias WotexLabWorkbench.Documentation.BrowserFixture
  alias WotexLabWorkbench.Observability.Panels
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.{BrowserAccessibility, ReaderViewport}
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @moduletag :documentation
  @moduletag browser_context_opts: [service_workers: "block"]
  @moduletag timeout: 120_000
  @input "[data-doc-search-input]"
  @results "[data-doc-search-results][data-doc-search-state='ready']"
  @queries [
    {"guide constellation", "Start"},
    {"member orbital decoder", "Wotex.Thing"},
    {"protocol beacon", "Bluetooth beacon"},
    {"specification covenant", "Datagram contract"},
    {"evidence lantern", "Release proof"},
    {"notebook tensor", "Tensor notebook"},
    {"API operation widget flight", "Widget API"},
    {"decode", "decode/1"}
  ]
  @filters [
    collection: "family_docs",
    kind: "guide",
    locale: "en",
    audience: "public",
    version: "0.1.0",
    tag: "start",
    status: "stable"
  ]

  setup_all do
    assert Code.ensure_loaded?(PhoenixAssets.DocShell.StaticRenderer),
           "The locked Phoenix Assets package must include the DocShell renderer"

    root =
      Path.join(
        System.tmp_dir!(),
        "wotex-documentation-e2e-" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)
      )

    File.mkdir!(root)
    on_exit(fn -> File.rm_rf!(root) end)
    {:ok, {_, live_port}} = Endpoint.server_info(:http)

    %{built: built, destination: directory} =
      BrowserFixture.build(
        destination: Path.join(root, "site"),
        port: live_port,
        pagefind_executable: Path.expand("../../node_modules/.bin/pagefind", __DIR__)
      )

    %{origins: serve!(directory, live_port), cohort_digest: built.site.cohort_digest}
  end

  setup :offline

  test "keyboard search restores its source and keeps both readers' accessible names", ctx do
    names =
      for {_, origin} <- ctx.origins do
        conn = reader_at(ctx.conn, origin)

        before = BrowserAccessibility.snapshot(conn.frame_id, ".lab-docs")
        assert {"link", "Skip to documentation"} in before
        assert {"button", "Search documentation"} in before
        assert {"navigation", "Documentation sections"} in before
        assert {"navigation", "Documentation"} in before
        assert {"main", nil} in before
        assert {"heading", "Start"} in before
        refute {"heading", "Search"} in before

        conn
        |> key("Tab")
        |> assert_focus(".doc-skip-link")
        |> key("Enter")
        |> assert_focus("#doc-main")

        conn
        |> key("Control+k")
        |> assert_focus(@input)

        opened = BrowserAccessibility.snapshot(conn.frame_id, "#doc-main")
        assert {"combobox", "Search"} in opened
        assert {"button", "Close search"} in opened
        assert {"heading", "Search"} in opened
        refute {"heading", "Start"} in opened

        conn
        |> key("Escape")
        |> assert_focus("#doc-main")

        conn
        |> click_button("Search documentation")
        |> assert_focus(@input)

        conn
        |> click_button("Close search")
        |> assert_focus("[data-doc-search-open]")

        assert_has(conn, ~s([data-doc-search-open][aria-expanded="false"]))
        assert_clean_browser()
        {before, opened}
      end

    assert Enum.at(names, 0) == Enum.at(names, 1)
  end

  test "keyboard catalogue filtering survives search, Back and Forward", ctx do
    for {_, origin} <- ctx.origins do
      conn = reader_at(ctx.conn, origin)

      link = ".doc-primary-nav [data-doc-index=api]"
      filter = "[data-doc-catalogue-filter=api]"

      conn
      |> key("Tab")
      |> key("Tab")
      |> key("Tab")
      |> key("Tab")
      |> assert_focus(link)

      conn
      |> key("Enter")
      |> assert_focus("#doc-api h1")

      assert_has(conn, link <> "[aria-current=page]")

      assert {"searchbox", "Filter API references"} in BrowserAccessibility.snapshot(
               conn.frame_id,
               "#doc-api"
             )

      conn
      |> key("Tab")
      |> assert_focus(filter)
      |> key("z")

      assert_has(conn, "#doc-api [role=status]", text: "No matches")
      assert {"status", "No matches"} in BrowserAccessibility.snapshot(conn.frame_id, "#doc-api")

      conn
      |> key("Control+k")
      |> assert_focus(@input)

      assert_has(conn, ~s([data-doc-search-open][aria-expanded="true"]))

      conn
      |> key("Escape")
      |> assert_focus(filter)

      assert_has(conn, filter, value: "z")
      value(conn, "history.back()")

      conn
      |> assert_has(".lab-docs[data-doc-view=article]")
      |> assert_focus(link)

      value(conn, "history.forward()")

      conn
      |> assert_focus("#doc-api h1")
      |> key("Tab")
      |> assert_focus(filter)

      assert_has(conn, filter, value: "z")

      conn
      |> key("Backspace")
      |> assert_has("#doc-api a", text: "Wotex.Thing")

      assert_clean_browser()
    end
  end

  test "Escape and Back restore the section link when the reader widens", ctx do
    check_reflow(ctx, 839, 840)
  end

  test "Escape and Back restore the menu when the reader narrows", ctx do
    check_reflow(ctx, 840, 839)
  end

  @tag :navigation_focus
  test "a focused drawer link follows the matching section across the header boundary", ctx do
    for {_, origin} <- ctx.origins do
      menu = "[data-doc-nav-toggle]"

      ctx.conn
      |> navigation_width(839)
      |> reader_at(origin)
      |> key("Tab")
      |> key("Tab")
      |> assert_focus(menu)
      |> key("Enter")
      |> key("Tab")
      |> assert_focus(".doc-drawer-sections [data-doc-index=api]")
      |> navigation_width(840)
      |> assert_focus(".doc-primary-nav [data-doc-index=api]")
      |> navigation_width(839)
      |> assert_focus(menu <> "[aria-expanded=false]")

      assert_clean_browser()
    end
  end

  @tag :navigation_focus
  test "the Appearance disclosure retains a visible keyboard target when the rail closes", ctx do
    for {_, origin} <- ctx.origins do
      theme = ".doc-reader-settings button[data-doc-theme-value=system]"

      ctx.conn
      |> navigation_width(840)
      |> reader_at(origin)
      |> press(".doc-reader-settings > summary", "Enter")
      |> key("Tab")
      |> assert_focus(theme)
      |> navigation_width(839)
      |> assert_focus("[data-doc-nav-toggle][aria-expanded=false]")
      |> navigation_width(840)
      |> assert_focus(theme)

      assert_clean_browser()
    end
  end

  @tag :navigation_focus
  test "a hidden trigger restores the remembered link only until the reader moves on", ctx do
    for {_, origin} <- ctx.origins do
      primary = ".doc-primary-nav [data-doc-index=packages]"
      toggle = "[data-doc-nav-toggle]"

      ctx.conn
      |> navigation_width(840)
      |> reader_at(origin)
      |> key("Tab")
      |> key("Tab")
      |> key("Tab")
      |> key("Tab")
      |> key("Tab")
      |> assert_focus(primary)
      |> navigation_width(839)
      |> assert_focus(toggle)
      |> navigation_width(840)
      |> assert_focus(primary)
      |> navigation_width(839)
      |> assert_focus(toggle)
      |> key("Tab")
      |> assert_focus(".doc-brand")
      |> navigation_width(840)
      |> assert_focus(".doc-brand")
      |> navigation_width(839)
      |> assert_focus(".doc-brand")
      |> key("Shift+Tab")
      |> assert_focus(toggle)
      |> navigation_width(840)
      |> assert_focus(".doc-primary-nav a[aria-current=page]")

      assert_clean_browser()
    end
  end

  defp navigation_width(conn, width) do
    command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 760}})
    conn
  end

  defp check_reflow(ctx, from, to) do
    menu = "[data-doc-nav-toggle]"

    for {_, origin} <- ctx.origins,
        panel <- [:catalogue, :search],
        section <- ["api", "packages"] do
      link = ".doc-primary-nav [data-doc-index=#{section}]"
      drawer = ".doc-drawer-sections [data-doc-index=#{section}]"
      target = if to == 840, do: link, else: menu

      navigation_width(ctx.conn, from)
      conn = reader_at(ctx.conn, origin)

      conn
      |> key("Tab")
      |> key("Tab")

      if from == 839 do
        conn
        |> assert_focus(menu)
        |> key("Enter")
        |> key("Tab")
      else
        conn
        |> key("Tab")
        |> key("Tab")
      end

      if section == "packages", do: key(conn, "Tab")
      assert_focus(conn, if(from == 839, do: drawer, else: link))

      if panel == :catalogue do
        conn
        |> key("Enter")
        |> assert_focus("#doc-#{section} h1")
      else
        conn
        |> key("Control+k")
        |> assert_focus(@input)
      end

      navigation_width(conn, to)

      if panel == :catalogue do
        value(conn, "history.back()")
        assert_has(conn, ".lab-docs[data-doc-view=article]")
      else
        key(conn, "Escape")
      end

      assert_focus(conn, target)

      assert value(conn, "document.querySelector('#{menu}').getAttribute('aria-expanded')") ==
               "false"

      assert_clean_browser()
    end
  end

  for {mode, touchscreen} <- [pointer: false, touch: true] do
    @tag browser_context_opts: [has_touch: touchscreen, service_workers: "block"]
    test "narrow catalogue links remain reachable by #{mode} beside search", ctx do
      mode = unquote(mode)
      count = Sessions.count()
      menu = "[data-doc-nav-toggle]"

      for {_, origin} <- ctx.origins, width <- [375, 600], section <- ~w(api packages) do
        command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

        conn = reader_at(ctx.conn, origin)
        assert_header(conn, width)
        assert_has(conn, "[data-doc-search-open]")

        conn
        |> open_with_pointer(menu, mode)
        |> assert_has("[data-doc-nav-state=open]")
        |> activate(".doc-drawer-sections [data-doc-index=#{section}]", mode)
        |> assert_focus("#doc-#{section} h1")

        assert_has(conn, menu <> "[aria-expanded=false]")
        value(conn, "history.back()")

        conn
        |> assert_has(".lab-docs[data-doc-view=article]")
        |> assert_focus(menu)
        |> activate("[data-doc-search-open]", mode)
        |> assert_focus(@input)
        |> key("Escape")
        |> assert_focus("[data-doc-search-open]")

        assert_clean_browser()
      end

      assert Sessions.count() == count
    end
  end

  test "narrow navigation opens on a link and never covers keyboard search", ctx do
    for {_, origin} <- ctx.origins, width <- [320, 375, 600, 820] do
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 760}})

      conn = reader_at(ctx.conn, origin)

      menu = "[data-doc-nav-toggle]"
      first = ".doc-drawer-sections a:first-child"

      conn
      |> key("Tab")
      |> key("Tab")
      |> assert_focus(menu)

      conn
      |> key("Enter")
      |> assert_focus(first)

      assert_has(conn, menu <> "[aria-expanded=true]")

      assert {"navigation", "Documentation sections"} in BrowserAccessibility.snapshot(
               conn.frame_id,
               "#doc-navigation"
             )

      conn
      |> key("Escape")
      |> assert_focus(menu)

      conn
      |> key("Space")
      |> assert_focus(first)

      conn
      |> key("Tab")
      |> assert_focus(".doc-drawer-sections [data-doc-index=api]")

      conn
      |> key("Control+k")
      |> assert_focus(@input)

      assert_has(conn, menu <> "[aria-expanded=false]")
      refute_has(conn, "[data-doc-nav][data-doc-nav-state=open]")

      conn
      |> key("Escape")
      |> assert_focus(menu)

      conn
      |> key("Enter")
      |> assert_focus(first)
      |> key("Tab")
      |> key("Tab")

      conn
      |> assert_focus(".doc-drawer-sections [data-doc-index=packages]")
      |> key("Enter")

      conn |> assert_focus("#doc-packages h1")
      assert_has(conn, menu <> "[aria-expanded=false]")
      value(conn, "history.back()")

      conn
      |> assert_has(".lab-docs[data-doc-view=article]")
      |> assert_focus(menu)

      assert_clean_browser()
    end
  end

  @tag browser_context_opts: [
         is_mobile: true,
         has_touch: true,
         service_workers: "block",
         viewport: %{width: 360, height: 800}
       ]
  test "touch navigation and a Pagefind result open the same member in both readers", ctx do
    for {_, origin} <- ctx.origins do
      conn = reader_at(ctx.conn, origin)

      assert value(conn, "matchMedia('(pointer: coarse)').matches")
      assert value(conn, "innerWidth === 360 && document.documentElement.scrollWidth <= innerWidth")

      conn
      |> open_with_pointer("[data-doc-nav-toggle]", :touch)
      |> assert_has("[data-doc-nav-state=open]")

      conn
      |> touch(".doc-drawer-sections [data-doc-index=api]")
      |> assert_has("#doc-api h1")

      assert_has(conn, "[data-doc-nav-toggle][aria-expanded=false]")

      conn
      |> touch("[data-doc-search-open]")
      |> assert_focus(@input)

      search(conn, "Decode one admitted Thing Description", "decode/1")

      conn
      |> touch(@results <> " a[aria-selected=true]")
      |> assert_has("h1", text: "decode/1")

      assert_has(conn, "article", text: "decode(document)")

      assert value(conn, "document.title") ==
               "decode/1 · function in Wotex.Thing · Wotex documentation"

      assert_clean_browser()
    end
  end

  test "the local accessibility rules cover the article, search, catalogues and fallback pages",
       ctx do
    for {kind, origin} <- ctx.origins do
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 1280, height: 900}})

      conn = reader_at(ctx.conn, origin)

      BrowserAccessibility.audit(conn, {kind, :article})

      conn
      |> press(".doc-primary-nav [data-doc-index=api]", "Enter")
      |> assert_focus("#doc-api h1")

      BrowserAccessibility.audit(conn, {kind, :api})

      conn
      |> press(".doc-primary-nav [data-doc-index=packages]", "Enter")
      |> assert_focus("#doc-packages h1")

      BrowserAccessibility.audit(conn, {kind, :packages})

      conn
      |> click_button("Search documentation")
      |> assert_focus(@input)

      search(conn, "decode", "decode/1")
      assert_selection(conn)
      conn |> key("ArrowDown")
      assert_selection(conn)
      conn |> key("ArrowUp")
      assert_selection(conn)
      BrowserAccessibility.audit(conn, {kind, :search})

      conn
      |> press(".doc-search-filters summary", "Enter")
      |> assert_has(".doc-search-filters[open]")

      BrowserAccessibility.audit(conn, {kind, :filters})

      conn
      |> key("Escape")
      |> assert_focus("[data-doc-search-open]")

      command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 760}})

      conn
      |> click_button("Browse documentation")
      |> assert_has("[data-doc-nav][data-doc-nav-state=open]")

      BrowserAccessibility.audit(conn, {kind, :drawer})

      conn
      |> visit(origin <> "/docs/start/rtl-guide/")
      |> assert_has(".doc-shell[dir=rtl]")

      BrowserAccessibility.audit(conn, {kind, :rtl})

      conn
      |> visit(origin <> "/docs/not-present/")
      |> assert_has("h1", text: "Page not found")

      BrowserAccessibility.audit(conn, {kind, :missing})
      assert_clean_browser()
    end
  end

  @tag :reader_geometry
  test "the sticky header keeps every target on one row across layout changes", ctx do
    for {_, origin} <- ctx.origins, path <- ["start/", "start/rtl-guide/"] do
      conn =
        ctx.conn
        |> visit(origin <> "/docs/" <> path)
        |> assert_has(".lab-docs[data-doc-view]")

      for width <- [320, 599, 600, 640, 768, 769, 839, 840, 1119, 1120, 1280] do
        command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})
        assert_header(conn, width)
      end

      assert_clean_browser()
    end
  end

  @tag :reader_geometry
  test "a quarter-pixel drift between search and return fails the header check", ctx do
    command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 600, height: 900}})

    for {_, origin} <- ctx.origins, path <- ["start/", "start/rtl-guide/"] do
      conn =
        ctx.conn
        |> visit(origin <> "/docs/" <> path)
        |> assert_has(".lab-docs[data-doc-view]")

      assert_header(conn, 600)
      target = "document.querySelector('.doc-search-trigger').style.transform"
      value(conn, "#{target} = 'translateX(0.25px)'")

      assert_raise ExUnit.AssertionError, ~r/Header geometry/, fn ->
        assert_header(conn, 600)
      end

      value(conn, "#{target} = ''")
      assert_header(conn, 600)
      assert_clean_browser()
    end
  end

  @tag :reader_geometry
  test "the article, RTL guide and missing page render alike in each theme", ctx do
    command(ctx.conn.page_id, :emulate_media, %{reduced_motion: "reduce"})

    for width <- [320, 1280], path <- ["start/", "start/rtl-guide/", "not-present/"] do
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

      digests =
        for theme <- ~w(Light Dark Contrast) do
          pair =
            for {kind, origin} <- ctx.origins do
              conn = select_theme(ctx.conn, origin <> "/docs/" <> path, theme, width)
              assert_header(conn, width)
              digest = reader_digest(conn, kind)
              assert_clean_browser()
              digest
            end

          assert [live, static] = pair
          assert live == static, "Readers disagree at #{width}px on #{path} in #{theme}"
          live
        end

      assert length(Enum.uniq(digests)) == 3, "Indistinguishable themes at #{width}px on #{path}"
    end
  end

  @tag :reader_geometry
  test "publication comparisons reject moved controls and changed article text", ctx do
    command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 1280, height: 900}})

    conn =
      ctx.conn
      |> visit(ctx.origins[:static] <> "/docs/start/examples/")
      |> assert_has("[data-doc-copy]")

    before = ReaderViewport.capture(conn)
    assert [_ | _] = before.boxes

    value(conn, "document.querySelector('[data-doc-copy]').style.transform = 'translateX(1px)'")
    moved = ReaderViewport.capture(conn)

    assert_raise ExUnit.AssertionError, ~r/Rounded boxes differ/, fn ->
      ReaderViewport.assert_same(conn, before, moved, "moved")
    end

    value(conn, "document.querySelector('[data-doc-copy]').style.transform = ''")
    # A monospaced replacement keeps the block's size, so only its pixels differ.
    value(conn, """
    (() => {
      const code = document.querySelector('article pre code')
      code.textContent = code.textContent.replace(/\\S/, first => first === 'X' ? 'O' : 'X')
    })()
    """)

    changed = ReaderViewport.capture(conn)

    assert_raise ExUnit.AssertionError, ~r/Different pixels/, fn ->
      ReaderViewport.assert_same(conn, before, changed, "changed")
    end
  end

  @tag :reader_geometry
  test "pixel checks survive transport length boundaries", ctx do
    conn = reader_at(ctx.conn, ctx.origins[:static])

    [base, changed] =
      value(conn, """
      ['black', 'red'].map(color => {
        const canvas = document.createElement('canvas')
        canvas.width = canvas.height = 1
        const ctx = canvas.getContext('2d')
        ctx.fillStyle = color
        ctx.fillRect(0, 0, 1, 1)
        return canvas.toDataURL().split(',')[1]
      })
      """)
      |> Enum.map(&%{png: Base.decode64!(&1), boxes: []})

    for size <- [40_800, 850_000] do
      extended = %{base | png: add_png_comment(base.png, size)}
      assert :ok = ReaderViewport.assert_same(conn, extended, base, "matching")

      assert_raise ExUnit.AssertionError, ~r/Different pixels/, fn ->
        ReaderViewport.assert_same(conn, extended, changed, "changed")
      end
    end
  end

  # A valid ancillary chunk changes the transfer length without changing any pixel.
  defp add_png_comment(png, size) do
    offset = byte_size(png) - 12
    <<image::binary-size(^offset), 0::32, "IEND", crc::32>> = png
    data = "Comment\0" <> String.duplicate("x", size)
    chunk = "tEXt" <> data

    <<image::binary, byte_size(data)::32, chunk::binary, :erlang.crc32(chunk)::32, 0::32, "IEND",
      crc::32>>
  end

  @tag :reader_geometry
  test "only one RGB level at matching rounded corners can vary", ctx do
    conn = reader_at(ctx.conn, ctx.origins[:static])

    [base, corner, far, darker, alpha, straight, inside, outside, taller] =
      value(conn, """
      [[3,3,0,255],[3,3,1,255],[29,29,1,255],[3,3,2,255],[3,3,0,254],
       [12,3,1,255],[15,15,1,255],[1,1,1,255],[3,3,1,255,36]].map(([x,y,r,a,h=32]) => {
        const canvas = document.createElement('canvas')
        canvas.width = 32
        canvas.height = h
        const ctx = canvas.getContext('2d')
        ctx.fillStyle = 'black'
        ctx.fillRect(0, 0, 32, h)
        ctx.putImageData(new ImageData(new Uint8ClampedArray([r,0,0,a]), 1, 1), x, y)
        return canvas.toDataURL().split(',')[1]
      })
      """)
      |> Enum.map(&%{png: Base.decode64!(&1), boxes: [[2, 2, 28, 28, "4px", "", "", 1]]})

    for other <- [corner, far] do
      assert :ok = ReaderViewport.assert_same(conn, base, other, "corner")
    end

    for other <- [darker, alpha, straight, inside, outside, taller] do
      assert_raise ExUnit.AssertionError, ~r/Different pixels/, fn ->
        ReaderViewport.assert_same(conn, base, other, "outside allowance")
      end
    end

    # A fractional box owns the pixels it partly covers. Other radii stay exact.
    for {box, allowed} <- [
          {[3.5, 3.5, 24, 24, "4px", "", "", 1], true},
          {[4.5, 3.5, 24, 24, "4px", "", "", 1], false},
          {[2, 2, 28, 28, "14px", "", "", 1], false},
          {[2, 2, 28, 28, "4px 0px", "", "", 1], false},
          {[2, 2, 28, 28, "4px", "", "", 2], false}
        ] do
      check = fn ->
        ReaderViewport.assert_same(conn, %{base | boxes: [box]}, %{corner | boxes: [box]}, "box")
      end

      if allowed,
        do: assert(:ok = check.()),
        else: assert_raise(ExUnit.AssertionError, ~r/Different pixels/, check)
    end
  end

  test "the reader keeps one centered column and an inset search outline", %{
    conn: conn,
    origins: origins
  } do
    for {_, origin} <- origins do
      command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 1440, height: 900}})
      conn = visit(conn, origin <> "/docs/start/")

      assert value(conn, """
             (() => {
               const bounds = selector => document.querySelector(selector).getBoundingClientRect()
               const main = bounds('#doc-main')
               const article = bounds('.doc-reader-content')
               const rail = bounds('.doc-sidebar')
               return rail.width >= 256 && article.width <= 720 &&
                 Math.abs(article.left - main.left - (main.right - article.right)) < 1
             })()
             """)

      conn
      |> press("body", "Control+k")
      |> assert_has(@input <> ":focus")

      assert value(conn, """
             (() => {
               const input = document.activeElement
               const style = getComputedStyle(input)
               return style.outlineWidth === '2px' && style.outlineOffset === '-2px' &&
                 input.getBoundingClientRect().height >= 36
             })()
             """)
    end
  end

  for width <- [320, 1280] do
    test "a search with no matches clears the selected destination at #{width}px", ctx do
      width = unquote(width)
      count = Sessions.count()
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

      for {kind, origin} <- ctx.origins do
        conn = reader_at(ctx.conn, origin)
        before = reader(conn)

        conn
        |> press("body", "Control+k")
        |> assert_focus(@input)

        search(conn, "decode", "decode/1")
        assert_selection(conn)
        fill_search(conn, ~s("a missing article on lunar tides"))
        assert_no_destination(conn, "ready", "No results")
        BrowserAccessibility.audit(conn, {kind, :no_results, width})
        search(conn, "decode", "decode/1")
        assert_selection(conn)

        conn
        |> key("Escape")
        |> assert_focus("[data-doc-search-open]")

        assert reader(conn) == before
        assert_clean_browser()
      end

      assert Sessions.count() == count
    end

    test "a missing search module leaves navigation usable at #{width}px", ctx do
      width = unquote(width)
      count = Sessions.count()
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

      for {kind, origin} <- ctx.origins do
        conn = reader_at(ctx.conn, origin)
        before = reader(conn)
        blocked = block_index(conn, origin)

        if width == 320 do
          command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 225}})
        end

        conn
        |> click_button("Search documentation")
        |> assert_focus(@input)

        fill_search(conn, "decode")
        assert_no_destination(conn, "error", "Search unavailable. Try again.")
        assert_message_visible(conn)

        if width == 320 do
          command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 900}})
        end

        BrowserAccessibility.audit(conn, {kind, :index_failure, width})

        conn
        |> key("Escape")
        |> assert_focus("[data-doc-search-open]")

        assert reader(conn) == before
        assert_has(conn, "a[aria-label='Return to workbench'][href='/']")
        assert_receive {:blocked_index, url, request}, 5_000
        assert String.ends_with?(url, "/pagefind.js")
        assert {:ok, nil} = PlaywrightEx.Request.response(request, timeout: 5_000)

        if PhoenixTest.Playwright.Config.global()[:browser] == :chromium do
          assert_receive {:playwright_msg,
                          %{method: :console, params: %{type: "error", location: %{url: ^url}}}},
                         5_000
        end

        assert {:ok, _} = Page.unroute(conn.page_id, blocked, timeout: 5_000)
        assert_clean_browser()

        # The renderer retains the module import for the document lifetime.
        conn = reader_at(conn, origin)

        conn
        |> press("body", "Control+k")
        |> assert_focus(@input)

        search(conn, "decode", "decode/1")
        assert_selection(conn)

        conn
        |> key("Enter")
        |> assert_has("h1", text: "decode/1")

        assert_clean_browser()
      end

      assert Sessions.count() == count
    end
  end

  test "hosted and static readers share content and load Pagefind only after keyboard search",
       context do
    session_count = Sessions.count()

    readers =
      for {kind, origin} <- context.origins do
        conn =
          context.conn
          |> visit(origin <> "/docs/start/")
          |> assert_has("article")

        refute Enum.any?(requests(), &String.contains?(&1, "pagefind"))
        before = reader(conn)

        conn
        |> press("body", "Control+k")
        |> assert_has(@input <> ":focus")

        for {query, title} <- @queries, do: search(conn, query, title)

        paths = requests()

        assert Enum.any?(paths, &String.ends_with?(&1, "/pagefind.js")), inspect({kind, paths})
        assert Enum.any?(paths, &String.contains?(&1, ".pf_")), inspect({kind, paths})

        assert value(conn, "document.querySelector('.doc-shell').dataset.cohortDigest") ==
                 context.cohort_digest

        assert_clean_browser()
        before
      end

    assert Enum.at(readers, 0) == Enum.at(readers, 1)
    assert Sessions.count() == session_count
  end

  test "member search opens the admitted signature and prose without losing source identity", %{
    conn: conn,
    origins: origins
  } do
    for {_, origin} <- origins do
      conn =
        conn
        |> visit(origin <> "/docs/start/")
        |> click_button("Search documentation")

      search(conn, "decode", "decode/1")
      search(conn, "Decode one admitted Thing Description", "decode/1")

      conn
      |> press(@input, "ArrowDown")
      |> press(@input, "ArrowUp")
      |> press(@input, "Enter")
      |> assert_has("h1", text: "decode/1")
      |> assert_has("article", text: "decode(document)")
      |> assert_has("article", text: "Decode one admitted Thing Description.")
      |> assert_has("a[href*='/tree/" <> String.duplicate("a", 40) <> "']")

      assert_clean_browser()
    end
  end

  test "all seven facets and compact scope controls filter the real index on both surfaces", %{
    conn: conn,
    origins: origins
  } do
    for {_, origin} <- origins do
      conn =
        conn
        |> visit(origin <> "/docs/start/")
        |> click_button("Search documentation")

      conn |> press(".doc-search-filters > summary", "Enter")

      for {name, option} <- @filters do
        clear_filters(conn)

        assert {:ok, _} =
                 Frame.select_option(conn.frame_id,
                   selector: "[data-doc-search-filter='#{name}']",
                   options: option,
                   timeout: 5_000
                 )

        search(conn, "guide constellation", "Start")
      end

      clear_filters(conn)
      conn |> click_button("Guides")
      search(conn, "guide constellation", "Start")
      conn |> click_button(nil, "API", exact: true)
      search(conn, "member orbital decoder", "Wotex.Thing")
      conn |> click_button(nil, "Packages", exact: true)
      search(conn, "wotex documentation", "wotex")
      conn |> click_button("All docs")
      assert_clean_browser()
    end
  end

  for javascript <- [true, false] do
    @tag browser_context_opts: [java_script_enabled: javascript, service_workers: "block"]
    test "long code and diagram sources reflow with JavaScript enabled = #{javascript}", ctx do
      long_name = String.duplicate("sample", 32)

      for {kind, origin} <- ctx.origins, width <- [320, 1280] do
        command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 800}})

        conn =
          ctx.conn
          |> visit(origin <> "/docs/start/examples/")
          |> assert_has("[data-doc-code] pre code")
          |> assert_has("[data-doc-mermaid] pre code")

        assert value(conn, """
               Array.from(document.querySelectorAll('article pre code'), code => code.textContent)
               """) == [
                 "def read do\n  \"#{long_name}\"\nend",
                 "flowchart LR\n  A[Input] --> B[#{long_name}]"
               ]

        assert value(conn, """
               document.documentElement.scrollWidth <= innerWidth &&
                 Array.from(document.querySelectorAll('article pre')).every(block =>
                   block.scrollWidth <= block.clientWidth && block.clientWidth > 0 &&
                   block.scrollHeight <= block.clientHeight)
               """)

        if unquote(javascript), do: BrowserAccessibility.audit(conn, {kind, :examples, width})
        assert_clean_browser()
      end
    end
  end

  test "a table accepts keyboard focus only while its columns scroll", ctx do
    for {kind, origin} <- ctx.origins do
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 800}})

      conn =
        ctx.conn
        |> visit(origin <> "/docs/start/examples/")
        |> assert_has("article table[tabindex='0']", count: 1)

      assert value(conn, """
             Array.from(document.querySelectorAll('article table'), table =>
               [table.scrollWidth > table.clientWidth, table.getAttribute('tabindex')])
             """) == [[true, "0"], [false, nil]]

      BrowserAccessibility.audit(conn, {kind, :wide_table})

      # Reach the table from the control before it, as a keyboard reader would.
      value(conn, """
      Array.from(document.querySelectorAll('article button'))
        .filter(button => button.getClientRects().length).at(-1).focus()
      """)

      key(conn, "Tab")
      assert_focus(conn, "article table[tabindex='0']")

      assert value(conn, """
             (() => {
               const {outlineStyle, outlineWidth} = getComputedStyle(document.activeElement)
               return [outlineStyle, outlineWidth]
             })()
             """) == ["solid", "2px"]

      # WebKit scrolls only while a key is down, so an instant press moves nothing.
      command(conn.page_id, :keyboard_press, %{key: "ArrowRight", delay: 200})

      assert value(conn, """
             new Promise(resolve => {
               const table = document.activeElement
               const deadline = performance.now() + 3000
               const check = () => {
                 if (table.scrollLeft > 0 || performance.now() > deadline) {
                   resolve(table.scrollLeft > 0)
                 } else {
                   requestAnimationFrame(check)
                 }
               }
               check()
             })
             """)

      # Widening the page must not take focus away from the reader.
      command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 1280, height: 800}})
      settle(conn)
      assert_focus(conn, "article table[tabindex='0']")
      key(conn, "Tab")
      assert_has(conn, "article table[tabindex]", count: 0)

      command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 800}})
      assert_has(conn, "article table[tabindex='0']", count: 1)
      assert_clean_browser()
    end
  end

  test "search keeps the active title and edits in view at a 320 by 225 viewport", ctx do
    count = Sessions.count()
    command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 225}})

    for {kind, origin} <- ctx.origins do
      conn = reader_at(ctx.conn, origin)

      conn
      |> press("body", "Control+k")
      |> assert_focus(@input)

      search(conn, "interfaces", "overview")
      assert_selection(conn)
      first = active_result(conn)
      assert_result_visible(conn, {kind, :initial, first})
      BrowserAccessibility.audit(conn, {kind, :first_match})

      keys = List.duplicate("ArrowDown", 4) ++ List.duplicate("ArrowUp", 4)

      last =
        Enum.reduce(keys, first, fn direction, previous ->
          key(conn, direction)
          assert_selection(conn)
          current = active_result(conn)
          refute current == previous
          assert_result_visible(conn, {kind, direction, current})
          current
        end)

      assert last == first

      conn
      |> key("Tab")
      |> assert_focus("[data-doc-search-scope='']")
      |> key("Shift+Tab")
      |> assert_focus(@input)
      |> key("x")

      assert_focus(conn, @input)
      fill_search(conn, ~s("a missing article on lunar tides"))
      assert_no_destination(conn, "ready", "No results")
      assert_message_visible(conn)

      search(conn, "interfaces", "overview")
      assert_selection(conn)
      assert active_result(conn) == first
      assert_result_visible(conn, {kind, :after_empty, first})
      BrowserAccessibility.audit(conn, {kind, :after_empty})

      conn
      |> key("Escape")
      |> assert_focus("[data-doc-search-open]")

      assert_clean_browser()
    end

    assert Sessions.count() == count
  end

  test "search announces only the settled query and clears it on Escape", ctx do
    count = Sessions.count()
    status = "[data-doc-search-status][aria-hidden=true]"
    notice = ".doc-search-announcement[role=status][aria-atomic=true]"

    for {_, origin} <- ctx.origins do
      conn = reader_at(ctx.conn, origin)

      conn
      |> click_button("Search documentation")
      |> assert_focus(@input)

      fill_search(conn, ~s("a missing article on lunar tides"))
      assert_has(conn, status, text: "No results")
      search(conn, "interfaces", "overview")
      assert_selection(conn)
      count_message = value(conn, "document.querySelector('[data-doc-search-status]').textContent")
      assert count_message =~ ~r/^[1-9][0-9]* results$/
      assert_has(conn, notice, text: count_message)
      assert {"status", count_message} in BrowserAccessibility.snapshot(conn.frame_id, notice)

      fill_search(conn, ~s("a missing article on lunar tides"))
      assert_has(conn, status, text: "No results")

      conn
      |> key("Escape")
      |> assert_focus("[data-doc-search-open]")

      assert value(conn, "document.querySelector('.doc-search-announcement').textContent") == ""

      conn
      |> key("Enter")
      |> assert_focus(@input)

      assert_no_destination(conn, "ready", "No results")
      search(conn, "decode", "decode/1")
      assert_selection(conn)

      conn
      |> key("Enter")
      |> assert_has("h1", text: "decode/1")

      assert_clean_browser()
    end

    assert Sessions.count() == count
  end

  @tag browser_context_opts: BrowserAccessibility.zoom_context()
  test "reflow, 400 percent zoom, themes and reduced motion preserve the reader", %{
    conn: conn,
    origins: origins
  } do
    for {_, origin} <- origins do
      conn = conn |> visit(origin <> "/docs/start/")
      command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 900}})
      assert value(conn, "document.documentElement.scrollWidth <= innerWidth")

      conn
      |> click_button("Browse documentation")
      |> assert_has("[data-doc-nav][data-doc-nav-state='open']")

      BrowserAccessibility.assert_zoom(conn)

      conn |> press(".doc-reader-settings > summary", "Enter")

      for {label, theme} <- [
            {"Light", "light"},
            {"Dark", "dark"},
            {"Contrast", "contrast"},
            {"System", "system"}
          ] do
        conn
        |> click_button(nil, label, exact: true)
        |> assert_has(".doc-shell[data-wotex-theme='#{theme}']")
        |> assert_has("[data-doc-theme-value='#{theme}'][aria-pressed='true']")
      end

      command(conn.page_id, :emulate_media, %{reduced_motion: "reduce", forced_colors: "active"})

      assert value(
               conn,
               "matchMedia('(prefers-reduced-motion: reduce)').matches && matchMedia('(forced-colors: active)').matches"
             )

      assert value(conn, """
             Array.from(document.querySelectorAll('.doc-shell *')).every(element => {
               const style = getComputedStyle(element)
               return [style.animationDuration, style.transitionDuration].flatMap(value => value.split(',')).every(value => {
                 const amount = parseFloat(value) || 0
                 return (value.trim().endsWith('ms') ? amount : amount * 1000) <= 0.01
               })
             })
             """)

      assert_clean_browser()
    end
  end

  test "RTL and missing pages retain navigation, search and the Workbench return route", %{
    conn: conn,
    origins: origins
  } do
    for {kind, origin} <- origins do
      conn
      |> visit(origin <> "/docs/start/rtl-guide/")
      |> assert_has(".doc-shell[dir='rtl'][lang='ar']")

      assert value(conn, "document.title") == "دليل عربي · Wotex documentation"
      assert value(conn, "document.documentElement.lang") == "ar"
      assert value(conn, "document.documentElement.dir") == "rtl"

      url = origin <> "/docs/not-present/"
      expected = if kind == :static, do: 404, else: 200

      assert {:ok, %{response: %{guid: response}}} =
               Frame.goto(conn.frame_id, url: url, timeout: 5_000)

      assert %{url: ^url, status: ^expected} =
               PlaywrightEx.Connection.initializer!(PlaywrightEx.Supervisor.Connection, response)

      conn
      |> assert_has("h1", text: "Page not found")
      |> assert_has("nav[aria-label='Documentation']")
      |> assert_has("[data-doc-search-open]", count: 1)
      |> assert_has("a[aria-label='Return to workbench'][href='/']")

      assert value(conn, "document.title") == "Page not found · Wotex documentation"
      assert value(conn, "document.documentElement.lang") == "en"
      assert value(conn, "document.documentElement.dir") == "ltr"

      if PhoenixTest.Playwright.Config.global()[:browser] != :webkit do
        assert value(conn, "performance.getEntriesByType('navigation')[0].responseStatus") ==
                 expected
      end

      assert_clean_browser()
    end
  end

  @tag :native_reader
  @tag browser_context_opts: [java_script_enabled: false, service_workers: "block"]
  test "section links reach the native catalogues with a keyboard", ctx do
    for {_, origin} <- ctx.origins, width <- [320, 840], index <- ~w(api packages) do
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})
      conn = visit(ctx.conn, origin <> "/docs/start/")

      section =
        if width < 840 do
          press(conn, ".doc-native-navigation > summary", "Enter")
          ".doc-drawer-sections"
        else
          ".doc-primary-nav"
        end

      conn
      |> press("#{section} [data-doc-index='#{index}']", "Enter")
      |> assert_has("[data-doc-catalogue='#{index}'][open]")
      |> assert_has("#doc-#{index} a")
      |> key("Tab")
      |> assert_focus("#doc-#{index} a")

      assert_clean_browser()
    end
  end

  @tag :native_reader
  test "the navigation disclosure survives the loss of either reader module", ctx do
    command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 900}})

    for {kind, origin} <- ctx.origins do
      conn = reader_at(ctx.conn, origin)

      assert [first, second] =
               value(conn, """
               Array.from(document.querySelectorAll('script[type="module"][src]'), el => el.src)
               """)

      refute first == second

      for url <- [first, second] do
        owner = self()

        assert {:ok, _} =
                 Page.route(
                   conn.page_id,
                   url,
                   fn route, request ->
                     send(owner, {:blocked_module, request.url, request.guid})
                     Route.abort(route, error_code: "blockedbyclient")
                   end,
                   timeout: 5_000
                 )

        conn = visit(conn, origin <> "/docs/start/")
        assert_receive {:blocked_module, ^url, request}, 5_000
        assert {:ok, nil} = PlaywrightEx.Request.response(request, timeout: 5_000)
        assert_native_reader(conn, {kind, url})

        if PhoenixTest.Playwright.Config.global()[:browser] == :chromium do
          assert_receive {:playwright_msg,
                          %{method: :console, params: %{type: "error", location: %{url: ^url}}}},
                         5_000
        end

        assert {:ok, _} = Page.unroute(conn.page_id, url, timeout: 5_000)
        assert_clean_browser()

        conn
        |> reader_at(origin)
        |> click_button("Browse documentation")
        |> assert_focus(".doc-drawer-sections a")
        |> key("Escape")
        |> assert_focus("[data-doc-nav-toggle]")
      end
    end
  end

  @tag :native_reader
  @tag browser_context_opts: [java_script_enabled: false, service_workers: "block"]
  test "native navigation offers one working menu and no script-only controls", ctx do
    for {kind, origin} <- ctx.origins, width <- [320, 839, 840, 1280] do
      command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

      conn = visit(ctx.conn, origin <> "/docs/start/")
      assert_native_reader(conn, {kind, width})
      assert value(conn, "document.title") == "Start · Wotex documentation"

      conn
      |> visit(origin <> "/docs/start/rtl-guide/")
      |> assert_has("html[dir='rtl'][lang='ar']")

      assert value(conn, "document.title") == "دليل عربي · Wotex documentation"
      assert_clean_browser()
    end
  end

  test "a disconnected canvas refuses Docs and reconnect does not repeat the click", %{conn: conn} do
    {:ok, %{token: token}} = Sessions.open()
    on_exit(fn -> Sessions.revoke(token) end)

    canvas = "[data-wotex-island='canvas']"

    conn =
      conn
      |> add_session_cookie([value: %{SessionToken.key() => token}], Endpoint.session_options())
      |> visit("/")
      |> assert_has(canvas <> "[data-wotex-island-state='mounted']")
      |> click_button("Board menu")
      |> assert_has("#wl-board-toggle[aria-expanded=true]")
      |> assert_has("#wl-sidebar:not([hidden]) #wl-documentation-link")
      |> assert_has(canvas <> "[data-wotex-island-state='mounted']")

    conn
    |> evaluate("window.liveSocket.disconnect()", fn _ -> :ok end)
    |> assert_has("#wl-documentation-link[aria-disabled=true]")
    |> assert_has("#wl-documentation-offline", text: "Reconnect to open documentation")
    |> press("#wl-documentation-link", "Enter")
    |> assert_path("/")

    assert {:ok, nil} = Sessions.presentation(token, :read)

    conn
    |> evaluate("window.liveSocket.connect()", fn _ -> :ok end)
    |> assert_has(canvas <> "[data-wotex-island-state='mounted']")
    |> assert_path("/")

    assert {:ok, nil} = Sessions.presentation(token, :read)
    assert {:ok, %{room: nil}} = Sessions.verify(token)

    conn
    |> click_button("Board menu")
    |> assert_has("#wl-documentation-link:not([aria-disabled])")
    |> refute_has("#wl-documentation-offline:not([hidden])")
    |> press("#wl-documentation-link", "Enter")
    |> assert_path("/docs/start/")
    |> assert_has(".lab-docs[data-doc-view]")

    assert {:ok, %{path: "/"}} = Sessions.presentation(token, :read)
    assert {:ok, %{room: nil}} = Sessions.verify(token)
    assert_clean_browser()
  end

  @run_pin ".svelte-flow__node[data-id^='pin-run-']"
  @metric_pin ".svelte-flow__node-metric"

  for width <- [320, 599, 600, 839, 840, 1280] do
    @tag width: width
    test "return from search preserves both captures without replay at #{width}px", ctx do
      command(ctx.conn.page_id, :set_viewport_size, %{
        viewport_size: %{width: ctx.width, height: 760}
      })

      {:ok, %{token: token}} = Sessions.open()
      on_exit(fn -> Sessions.revoke(token) end)

      conn =
        ctx.conn
        |> add_session_cookie([value: %{SessionToken.key() => token}], Endpoint.session_options())
        |> visit("/experiments")
        |> assert_has("[data-phx-main].phx-connected")
        |> click_button("#run-thermal", "Run experiment", exact: true)
        |> assert_has("#wl-run-panel-run-1")
        |> click_button("Pin result")
        |> assert_path("/")
        |> assert_has(@run_pin)

      {:ok, %{room: room}} = Sessions.verify(token)
      {:ok, %{history: history}} = Room.history(room)
      trace = :trace.session_create(__MODULE__, self(), [])

      try do
        1 = :trace.process(trace, history, true, [:receive])
        1 = :trace.process(trace, room, true, [:receive])
        check_capture_return(conn, token, room, history)
        assert_no_replay(trace, room, history)
      after
        :trace.session_destroy(trace)
      end
    end
  end

  defp check_capture_return(conn, token, room, history) do
    [run] = runs = Room.runs(room)
    conn = pin_duration(conn)

    conn
    |> assert_has(@metric_pin, text: "Auto")
    |> click_button("Fit connected Things")
    |> click_button("Save layout")
    |> assert_has("button[aria-label='Save layout'][title='Layout saved']")

    assert {:ok, %{pins: pins} = board} = Sessions.board(token)
    assert length(pins) == 2
    pin = Enum.find(pins, &(Map.get(&1, :run_id) == run.id))
    assert pin.record_digest == run.record_digest
    metric = Enum.find(pins, &(Map.get(&1, :metric) == "nx_duration_seconds"))
    assert metric.result.chart.series != []

    # The explicit query takes one history slot per label set.
    for _ <- metric.result.chart.series do
      assert_receive {:trace, ^history, :receive, {:"$gen_call", _, {:acquire, _, _}}}, 1_000
    end

    original = geometry(conn)
    moved = edit_pin(conn, original)
    search_from_board(conn, token, board, pin.id)
    assert geometry(conn) == moved
    assert {:ok, nil} = Sessions.presentation(token, :read)
    assert {:ok, ^board} = Sessions.board(token)

    conn
    |> visit("/")
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has(@run_pin, text: "Captured · completed")
    |> assert_has(@metric_pin, text: "Paused")

    assert geometry(conn) == original
    assert {:ok, ^board} = Sessions.board(token)
    assert {:ok, %{room: ^room}} = Sessions.verify(token)
    assert Room.runs(room) == runs
    assert_clean_browser()
  end

  defp edit_pin(conn, [position, width, height, viewport]) do
    conn
    |> press(@run_pin, "Enter")
    |> press(@run_pin, "ArrowRight")
    |> assert_has(@run_pin <> ".selected")

    [shifted, ^width, ^height, ^viewport] = geometry(conn)
    assert shifted != position
    resize_pin(conn)
    click_button(conn, "Fit connected Things")
    [_, w, h, after_fit] = moved = geometry(conn)
    assert w > width and h > height
    assert after_fit != viewport
    moved
  end

  defp search_from_board(conn, token, board, id) do
    conn
    |> click_button("Board menu")
    |> click_link("Docs")
    |> assert_path("/docs/start/")
    |> assert_has(".lab-docs[data-doc-view]")
    |> key("Control+k")
    |> assert_focus(@input)

    assert {:ok, retained} = Sessions.presentation(token, :read)
    assert retained.canvas_selection == id
    refute retained.layout == board.layout
    assert {:ok, ^board} = Sessions.board(token)

    search(conn, "Decode one admitted Thing Description", "decode/1")

    conn
    |> key("Enter")
    |> assert_has("h1", text: "decode/1")
    |> click_link("Return to workbench")
    |> assert_path("/")
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has(@run_pin <> ".selected", text: "Captured · completed")
    |> assert_has(@metric_pin, text: "Paused")
  end

  defp assert_no_replay(trace, room, history) do
    for pid <- [room, history] do
      ref = :trace.delivered(trace, pid)
      assert_receive {:trace_delivered, ^pid, ^ref}, 1_000
    end

    refute_received {:trace, ^history, :receive, {:"$gen_call", _, {:acquire, _, _}}}
    refute_received {:trace, ^room, :receive, {:"$gen_call", _, {:run, _, _}}}
    refute_received {:trace, ^room, :receive, {:"$gen_call", _, {:control, _, _}}}
  end

  defp pin_duration(conn) do
    panel = Enum.find(Panels.all(), &(&1.id == "nx_duration_seconds"))

    conn
    |> visit("/metrics")
    |> select("Metric", option: panel.title)
    |> select("Range", option: "5m")
    |> click_button("#metric-compose-query > button", "Query", exact: true)
    |> assert_has("#composed-metric-chart svg")
    |> click_button("Pin to workbench")
    |> assert_path("/")
    |> assert_has(@metric_pin)
    |> assert_has(@run_pin)
  end

  defp geometry(conn) do
    value(conn, """
    (() => {
      const pin = document.querySelector("#{@run_pin}")
      const viewport = document.querySelector(".svelte-flow__viewport")
      return [pin.style.transform, pin.offsetWidth, pin.offsetHeight, viewport.style.transform]
    })()
    """)
  end

  defp resize_pin(conn) do
    handle = @run_pin <> " .svelte-flow__resize-control.handle.top.left"
    assert_has(conn, handle)

    [x, y] =
      value(conn, """
      (() => {
        const rect = document.querySelector("#{handle}").getBoundingClientRect()
        return [rect.x + rect.width / 2, rect.y + rect.height / 2]
      })()
      """)

    assert {:ok, _} = PlaywrightEx.Page.mouse_move(conn.page_id, x: x, y: y, timeout: 5_000)
    assert {:ok, _} = PlaywrightEx.Page.mouse_down(conn.page_id, timeout: 5_000)

    assert {:ok, _} =
             PlaywrightEx.Page.mouse_move(conn.page_id, x: x - 24, y: y - 20, timeout: 5_000)

    assert {:ok, _} = PlaywrightEx.Page.mouse_up(conn.page_id, timeout: 5_000)
  end

  # WebKit's Playwright driver inserts this exact empty rule to synchronize
  # animations during a screenshot. The hosted reader must block it. Verify
  # both the inserted rule and its policy report for this capture only.
  defp reader_digest(conn, kind) do
    if kind == :live and PhoenixTest.Playwright.Config.global()[:browser] == :webkit do
      webkit_digest(conn)
    else
      viewport_digest(conn)
    end
  end

  defp webkit_digest(conn) do
    assert_clean_browser()
    url = value(conn, "location.href")
    page = conn.page_id

    assert value(conn, """
           (() => {
             const rules = [], violations = []
             const watcher = new MutationObserver(changes => {
               for (const change of changes) {
                 for (const node of change.addedNodes) {
                   if (node.tagName === 'STYLE') rules.push(node.textContent)
                 }
               }
             })
             watcher.observe(document.head, {childList: true})
             const record = e => violations.push([e.effectiveDirective, e.blockedURI])
             window.addEventListener('securitypolicyviolation', record)
             window.finishCapture = () => {
               watcher.disconnect()
               window.removeEventListener('securitypolicyviolation', record)
               delete window.finishCapture
               return [rules, violations]
             }
             return true
           })()
           """)

    digest = viewport_digest(conn)

    message =
      "Refused to apply a stylesheet because its hash, its nonce, or 'unsafe-inline' " <>
        "does not appear in the style-src directive of the Content Security Policy."

    assert_receive {:playwright_msg,
                    %{
                      method: :console,
                      params: %{
                        type: "error",
                        text: ^message,
                        page: %{guid: ^page},
                        location: %{url: ^url} = location
                      }
                    }},
                   5_000

    assert (location[:line_number] || location["line_number"]) == 0
    assert (location[:column_number] || location["column_number"]) == 0
    assert value(conn, "window.finishCapture()") == [["body {}"], [["style-src-elem", "inline"]]]
    digest
  end

  defp select_theme(conn, url, theme, width) do
    conn =
      conn
      |> visit(url)
      |> assert_has(".lab-docs[data-doc-view]")

    narrow = width < 840
    conn = if narrow, do: click_button(conn, "Browse documentation"), else: conn

    conn =
      conn
      |> press(".doc-reader-settings > summary", "Enter")
      |> click_button(nil, theme, exact: true)
      |> assert_has(".doc-shell[data-wotex-theme='#{String.downcase(theme)}']")
      |> press(".doc-reader-settings > summary", "Enter")

    if narrow do
      conn
      |> key("Escape")
      |> assert_focus("[data-doc-nav-toggle]")
    else
      assert_focus(conn, ".doc-reader-settings > summary")
    end
  end

  defp assert_native_reader(conn, label) do
    assert_has(conn, "article")

    assert value(conn, """
           Array.from(document.querySelectorAll(
             '[data-doc-nav-toggle], [data-doc-search-open], .doc-reader-settings, .doc-catalogue-filter'
           )).filter(el => el.getClientRects().length).map(el => el.className)
           """) == [],
           "inactive controls exposed at #{inspect(label)}"

    disclosure = ".doc-native-navigation > summary"

    conn
    |> press(disclosure, "Enter")
    |> assert_focus(disclosure)
    |> assert_has("nav[aria-label='Documentation'] a")
    |> key("Tab")
    |> assert_focus(".doc-native-navigation a")

    assert value(conn, "document.querySelectorAll('nav[aria-label=Documentation]').length") == 1
    assert value(conn, "document.documentElement.scrollWidth <= innerWidth")

    conn
    |> key("Shift+Tab")
    |> assert_focus(disclosure)
    |> key("Enter")
    |> assert_has(".doc-native-navigation:not([open])")
    |> press("[data-doc-catalogue='api'] > summary", "Enter")
    |> assert_has("#doc-api a")

    refute_has(conn, "#doc-api [data-doc-catalogue-filter]")
    assert value(conn, "document.documentElement.scrollWidth <= innerWidth")
  end

  defp reader_at(conn, origin) do
    conn
    |> visit(origin <> "/docs/start/")
    |> assert_has(".lab-docs[data-doc-view]")
  end

  # Use actual keyboard input without moving focus to a selector first.
  defp key(conn, key) do
    command(conn.page_id, :keyboard_press, %{key: BrowserAccessibility.navigation_key(key)})
    conn
  end

  defp assert_focus(conn, selector) do
    assert_has(conn, selector <> ":focus")

    assert value(conn, """
           (() => {
             const field = document.activeElement
             const box = field.getBoundingClientRect()
             const x = box.left + box.width / 2
             const y = box.top + box.height / 2
             return box.width > 0 && box.height > 0 && field.contains(document.elementFromPoint(x, y))
           })()
           """),
           "focus on #{selector} is covered or outside the viewport"

    conn
  end

  defp open_with_pointer(conn, selector, mode) do
    if PhoenixTest.Playwright.Config.global()[:browser] == :chromium do
      assert value(conn, "navigator.maxTouchPoints > 0") == (mode == :touch)
    end

    # A touch-capable context may report zero touch points on desktop
    # systems. Require the actual trusted input at the requested button.
    assert value(conn, """
           (() => {
             const button = document.querySelector(#{JSON.encode!(selector)})
             button.addEventListener('pointerdown', event => {
               window.menuPointer = [event.isTrusted, event.pointerType]
             }, {once: true})
             return true
           })()
           """)

    activate(conn, selector, mode)
    expected = if mode == :touch, do: "touch", else: "mouse"
    assert value(conn, "window.menuPointer") == [true, expected]
    conn
  end

  defp activate(conn, selector, :touch), do: touch(conn, selector)

  defp activate(conn, selector, :pointer) do
    assert {:ok, _} = Frame.click(conn.frame_id, selector: selector, strict: true, timeout: 5_000)
    conn
  end

  defp touch(conn, selector) do
    command(conn.frame_id, :tap, %{selector: selector, strict: true, timeout: 5000})
    conn
  end

  defp active_result(conn) do
    value(conn, "document.activeElement.getAttribute('aria-activedescendant')")
  end

  defp assert_result_visible(conn, step) do
    assert_focus(conn, @input)

    geometry =
      value(conn, """
      (() => {
        const input = document.activeElement
        const result = document.getElementById(input.getAttribute('aria-activedescendant'))
        const range = document.createRange()
        range.selectNodeContents(result.firstChild)
        const title = range.getBoundingClientRect()
        const field = input.getBoundingClientRect()
        const header = document.querySelector('.doc-site-header').getBoundingClientRect()
        const hit = document.elementFromPoint(title.left + title.width/2, title.top + title.height/2)
        return [header.bottom, field.top, field.bottom, title.top, title.bottom, innerHeight,
                result.contains(hit), result.getBoundingClientRect().height > innerHeight]
      })()
      """)

    assert [header, field_top, field_bottom, top, bottom, height, true, true] = geometry

    assert_selected_option_name(conn)

    assert field_top >= header and top >= field_bottom and bottom > top and bottom <= height,
           inspect({step, geometry})
  end

  defp assert_selected_option_name(conn) do
    selection = @results <> " a[role=option][aria-selected=true]"

    [title, source, excerpt, first, description, count] =
      value(conn, """
      (() => {
        const input = document.activeElement
        const link = document.getElementById(input.getAttribute('aria-activedescendant'))
        const row = link.parentElement
        return [link.firstChild.textContent, link.querySelector('small')?.textContent,
                link.querySelector('.doc-search-excerpt')?.textContent, !row.previousElementSibling,
                link.getAttribute('aria-description'),
                document.querySelector('[data-doc-search-status]').textContent]
      })()
      """)

    assert title != ""
    assert is_binary(source) and source != ""

    expected =
      [title, source, excerpt]
      |> Enum.join(" ")
      |> String.split()
      |> Enum.join(" ")

    assert {"option", expected} in BrowserAccessibility.snapshot(conn.frame_id, selection)
    assert count =~ ~r/^[1-9][0-9]* results?$/
    assert description == if(first, do: count)
  end

  defp assert_message_visible(conn) do
    assert value(conn, """
           (() => {
             const status = document.querySelector('[data-doc-search-status]')
             const box = status.getBoundingClientRect()
             const field = document.activeElement.getBoundingClientRect()
             const hit = document.elementFromPoint(box.left + box.width/2, box.top + box.height/2)
             return box.top >= field.bottom && box.bottom <= innerHeight &&
               box.height > 0 && status.contains(hit)
           })()
           """)
  end

  defp assert_selection(conn) do
    assert_has(conn, @results <> " a[role=option][aria-selected=true]", count: 1)

    assert value(conn, """
           (() => {
             const field = document.activeElement
             const selected = document.getElementById(field.getAttribute('aria-activedescendant'))
             return field.matches('[data-doc-search-input]') &&
               selected?.matches('a[role=option][aria-selected=true][href]') && selected.tabIndex === -1
           })()
           """)
  end

  defp block_index(conn, origin) do
    owner = self()
    pattern = origin <> "/**/pagefind.js"

    assert {:ok, _} =
             Page.route(
               conn.page_id,
               pattern,
               fn route, request ->
                 send(owner, {:blocked_index, request.url, request.guid})
                 Route.abort(route, error_code: "blockedbyclient")
               end,
               timeout: 5_000
             )

    pattern
  end

  defp assert_no_destination(conn, state, message) do
    status = "[data-doc-search-status][role=status]"
    assert_has(conn, status, text: message)
    notice = ".doc-search-announcement[role=status][aria-atomic=true]"
    assert_has(conn, notice, text: message)
    assert {"status", message} in BrowserAccessibility.snapshot(conn.frame_id, notice)
    assert_focus(conn, @input)

    assert value(conn, """
             (() => {
               const results = document.querySelector('[data-doc-search-results]')
               return [results.dataset.docSearchState, results.querySelectorAll('a').length,
                 document.activeElement.getAttribute('aria-activedescendant') || '']
             })()
           """) == [state, 0, ""]

    conn
    |> key("ArrowDown")
    |> key("Enter")
    |> assert_focus(@input)

    assert_has(conn, status, text: message)
    refute_has(conn, "[data-doc-search-results] [aria-selected=true]")
  end

  defp fill_search(conn, query) do
    assert {:ok, _} = Frame.fill(conn.frame_id, selector: @input, value: query, timeout: 5_000)
  end

  defp search(conn, query, title) do
    fill_search(conn, query)
    assert_has(conn, @results, text: title)
  end

  defp clear_filters(conn) do
    for {name, _} <- @filters do
      assert {:ok, _} =
               Frame.select_option(conn.frame_id,
                 selector: "[data-doc-search-filter='#{name}']",
                 options: "",
                 timeout: 5_000
               )
    end
  end
end
