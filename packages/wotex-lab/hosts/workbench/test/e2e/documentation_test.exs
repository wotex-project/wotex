defmodule WotexLabWorkbenchWeb.E2E.DocumentationTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.{BrowserContext, Frame, Route}
  alias WotexLabWorkbench.Documentation.BrowserFixture
  alias WotexLabWorkbench.Sessions
  alias WotexLabWorkbench.Test.{BrowserAccessibility, DocumentationServer}
  alias WotexLabWorkbenchWeb.Endpoint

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

    settings = [
      documentation_site_path: built.hosted_artifact,
      documentation_search_root: Path.join(Path.dirname(built.hosted_artifact), "search")
    ]

    previous = for {key, _} <- settings, do: {key, Application.fetch_env(:wotex_lab_workbench, key)}

    on_exit(fn ->
      for {key, value} <- previous do
        case value do
          {:ok, value} -> Application.put_env(:wotex_lab_workbench, key, value)
          :error -> Application.delete_env(:wotex_lab_workbench, key)
        end
      end
    end)

    Application.put_all_env(wotex_lab_workbench: settings)

    server =
      start_supervised!(
        {Bandit,
         plug: {DocumentationServer, directory}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {_, static_port}} = ThousandIsland.listener_info(server)

    %{
      origins: [live: "http://127.0.0.1:#{live_port}", static: "http://127.0.0.1:#{static_port}"],
      cohort_digest: built.site.cohort_digest
    }
  end

  setup %{conn: conn, origins: origins} do
    owner = self()
    :ok = PlaywrightEx.subscribe(conn.page_id)
    :ok = PlaywrightEx.subscribe(conn.context_id)

    {:ok, _} =
      BrowserContext.route(
        conn.context_id,
        "**/*",
        fn route, request ->
          uri = URI.parse(request.url)
          origin = "#{uri.scheme}://#{uri.host}:#{uri.port}"
          send(owner, {:documentation_request, uri.path})

          if origin in Keyword.values(origins) do
            {:ok, _} = Route.continue(route)
          else
            send(owner, {:documentation_external, request.url})
            {:ok, _} = Route.abort(route, error_code: "blockedbyclient")
          end
        end,
        timeout: 5_000
      )

    :ok
  end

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

  test "narrow navigation opens on a link and never covers keyboard search", ctx do
    for {_, origin} <- ctx.origins, width <- [320, 820] do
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

      assert value(conn, "navigator.maxTouchPoints > 0 && matchMedia('(pointer: coarse)').matches")
      assert value(conn, "innerWidth === 360 && document.documentElement.scrollWidth <= innerWidth")

      conn
      |> touch("[data-doc-nav-toggle]")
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

      %{session: %{guid: session}} =
        command(conn.context_id, "newCDPSession", %{page: %{guid: conn.page_id}})

      command(session, :send, %{
        method: "Emulation.setDeviceMetricsOverride",
        params: %{
          width: 320,
          height: 225,
          screenWidth: 1280,
          screenHeight: 900,
          deviceScaleFactor: 4,
          mobile: false
        }
      })

      assert value(
               conn,
               "[devicePixelRatio, innerWidth, document.documentElement.scrollWidth <= innerWidth]"
             ) == [4, 320, true]

      command(session, :send, %{method: "Emulation.clearDeviceMetricsOverride"})
      command(session, :detach, %{})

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

      conn =
        conn
        |> visit(origin <> "/docs/not-present/")
        |> assert_has("h1", text: "Page not found")
        |> assert_has("nav[aria-label='Documentation']")
        |> assert_has("[data-doc-search-open]", count: 1)
        |> assert_has("a[aria-label='Return to workbench'][href='/']")

      assert value(conn, "performance.getEntriesByType('navigation')[0].responseStatus") ==
               if(kind == :static, do: 404, else: 200)

      assert_clean_browser()
    end
  end

  @tag browser_context_opts: [java_script_enabled: false, service_workers: "block"]
  test "both surfaces retain article and native navigation without JavaScript", %{
    conn: conn,
    origins: origins
  } do
    for {_, origin} <- origins do
      conn
      |> visit(origin <> "/docs/start/")
      |> assert_has("article")
      |> assert_has("nav[aria-label='Documentation']")
      |> press("noscript summary", "Enter")
      |> assert_has("noscript nav a")

      assert_clean_browser()
    end
  end

  defp reader_at(conn, origin) do
    conn
    |> visit(origin <> "/docs/start/")
    |> assert_has(".lab-docs[data-doc-view]")
  end

  # Use actual keyboard input without moving focus to a selector first.
  defp key(conn, key) do
    command(conn.page_id, :keyboard_press, %{key: key})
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

  defp touch(conn, selector) do
    command(conn.frame_id, :tap, %{selector: selector, strict: true, timeout: 5000})
    conn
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

  defp search(conn, query, title) do
    assert {:ok, _} = Frame.fill(conn.frame_id, selector: @input, value: query, timeout: 5_000)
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

  defp reader(conn) do
    value(conn, """
    ({
      title: document.querySelector('h1')?.textContent?.trim(),
      article: document.querySelector('article')?.textContent?.replace(/\\s+/g, ' ').trim(),
      headings: Array.from(document.querySelectorAll('article h1, article h2, article h3'), item => item.textContent?.trim()),
      navigation: Array.from(document.querySelectorAll('nav[aria-label=Documentation] a'), item => [item.textContent?.trim(), item.getAttribute('href')]),
      searchName: document.querySelector('[data-doc-search-open]')?.textContent?.trim(),
      renderer: document.querySelector('.doc-shell').hasAttribute('data-pa-doc-shell')
    })
    """)
  end

  defp value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    result
  end

  # PlaywrightEx 0.15 exposes no helpers for these driver operations. The names
  # and parameter shapes are verified against the pinned Playwright 1.64 driver.
  defp command(guid, method, params) do
    response = PlaywrightEx.send(%{guid: guid, method: method, params: params}, timeout: 5_000)
    refute Map.has_key?(response, :error), inspect(response)
    Map.get(response, :result, %{})
  end

  defp requests(paths \\ []) do
    receive do
      {:documentation_request, path} -> requests([path | paths])
    after
      0 -> Enum.reverse(paths)
    end
  end

  defp assert_clean_browser do
    refute_received {:documentation_external, _}
    refute_received {:playwright_msg, %{method: :page_error}}

    receive do
      {:playwright_msg,
       %{method: :console, params: %{type: "error", location: %{url: url}}} = event} ->
        assert URI.parse(url).path == "/docs/not-present/", inspect(event)
        assert_clean_browser()
    after
      0 -> :ok
    end
  end
end
