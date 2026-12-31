defmodule WotexLabWorkbench.Test.DocumentationBrowser do
  @moduledoc false

  import ExUnit.{Assertions, Callbacks}

  alias PlaywrightEx.{BrowserContext, Connection, Frame, Route}
  alias WotexLabWorkbench.Test.DocumentationServer

  @doc "Serves a built tree over loopback alongside its built-in Workbench reader."
  @spec serve!(Path.t(), :inet.port_number()) :: keyword(String.t())
  def serve!(directory, live_port) do
    root = Path.join(directory, ".wotex")

    settings = [
      documentation_site: nil,
      documentation_site_path: Path.join(root, "site.etf"),
      documentation_search_root: Path.join(root, "search")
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
    start_supervised!(WotexLabWorkbench.Documentation.index_child())

    [live: "http://127.0.0.1:#{live_port}", static: serve_static!(directory)]
  end

  @doc "Serves one independent publication on a loopback listener."
  @spec serve_static!(Path.t()) :: String.t()
  def serve_static!(directory) do
    server =
      start_supervised!(
        {Bandit,
         plug: {DocumentationServer, directory}, ip: {127, 0, 0, 1}, port: 0, startup_log: false},
        id: {DocumentationServer, directory}
      )

    {:ok, {_, port}} = ThousandIsland.listener_info(server)
    "http://127.0.0.1:#{port}"
  end

  @doc "Reports browser errors and limits document requests to the selected local readers."
  @spec offline(map()) :: :ok
  def offline(%{conn: conn, origins: origins}) do
    owner = self()
    ids = playwright_ids(conn)
    :ok = PlaywrightEx.subscribe(ids.page_id)
    :ok = PlaywrightEx.subscribe(ids.context_id)

    {:ok, _} =
      BrowserContext.route(
        ids.context_id,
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

  @doc "Captures article and navigation semantics shared by hosted and static pages."
  @spec reader(PhoenixTest.Playwright.t()) :: map()
  def reader(conn) do
    value(conn, """
    ({
      documentTitle: document.title,
      lang: document.documentElement.lang,
      dir: document.documentElement.dir,
      title: document.querySelector('.doc-page-header h1')?.textContent?.trim(),
      article: document.querySelector('article')?.textContent?.replace(/\\s+/g, ' ').trim(),
      headings: Array.from(document.querySelectorAll('article h1, article h2, article h3'), item => item.textContent?.trim()),
      navigation: Array.from(document.querySelectorAll('nav[aria-label=Documentation] a'), item => [item.textContent?.trim(), item.getAttribute('href')]),
      searchName: document.querySelector('[data-doc-search-open]')?.textContent?.trim(),
      links: Array.from(document.querySelectorAll('article a'), item => [item.textContent?.trim(), item.getAttribute('href')]),
      renderer: document.querySelector('.doc-shell').hasAttribute('data-pa-doc-shell')
    })
    """)
  end

  @doc "Checks header geometry, target sizes and label visibility in either text direction."
  @spec assert_header(PhoenixTest.Playwright.t(), pos_integer()) :: :ok
  def assert_header(conn, width) do
    assert value(conn, "innerWidth") == width

    assert value(conn, """
           (() => {
             const header = document.querySelector('.doc-site-header')
             const bounds = header.getBoundingClientRect()
             const visible = node => node.getClientRects().length > 0

             const within = (box, rect) => rect.top >= box.top && rect.bottom <= box.bottom &&
               rect.left >= box.left && rect.right <= box.right

             const menu = header.querySelector('.doc-mobile-nav')
             const links = header.querySelector('.doc-primary-nav')
             const search = header.querySelector('.doc-search-trigger')
             const back = header.querySelector('.doc-return')
             const size = innerWidth < 600 ? 36 : 28
             const controls = [menu, search, back].filter(visible)
             const isRtl = getComputedStyle(header).direction === 'rtl'
             // Gecko rounds individual DOMRect coordinates to float32 before
             // subtraction. Bound that error to one part in 2^23 of this row.
             const precision = #{if PhoenixTest.Playwright.Config.global()[:browser] == :firefox, do: "bounds.width / 2 ** 23", else: "0"}
             const gap = isRtl
               ? search.getBoundingClientRect().left - back.getBoundingClientRect().right
               : back.getBoundingClientRect().left - search.getBoundingClientRect().right

             return bounds.top === 0 && bounds.height === 48 && bounds.width === innerWidth &&
               visible(menu) === (innerWidth < 840) && visible(links) === (innerWidth >= 840) &&
               visible(search) && visible(back) &&
               [search, back].every(node => visible(node.querySelector('span')) === (innerWidth >= 600)) &&
               Math.abs(gap - parseFloat(getComputedStyle(header).columnGap)) <= precision &&
               controls.every(node => {
                 const rect = node.getBoundingClientRect()
                 const square = node === menu || innerWidth < 600
                 return rect.height === size && (square ? rect.width === size : rect.width >= size) &&
                   visible(node.querySelector('img')) &&
                   Array.from(node.children).filter(visible).every(child =>
                     within(rect, child.getBoundingClientRect()))
               }) &&
               Array.from(header.children).filter(visible).every(node =>
                 within(bounds, node.getBoundingClientRect()))
           })()
           """),
           "Header geometry or visibility changed at #{width}px on #{value(conn, "location.pathname")}"

    :ok
  end

  @doc "Hashes the visible PNG in the current browser after fonts and layout have settled."
  @spec viewport_digest(PhoenixTest.Playwright.t()) :: binary()
  def viewport_digest(conn), do: :crypto.hash(:sha256, viewport_png(conn))

  @doc "Captures the settled viewport as PNG bytes."
  @spec viewport_png(PhoenixTest.Playwright.t()) :: binary()
  def viewport_png(conn) do
    page = settle(conn)
    assert {:ok, png} = PlaywrightEx.Page.screenshot(page, timeout: 5_000)
    assert <<137, "PNG", 13, 10, 26, 10, _::binary>> = bytes = Base.decode64!(png)
    bytes
  end

  @doc "Returns the page ID after parking the pointer and waiting for fonts and two frames."
  @spec settle(PhoenixTest.Playwright.t()) :: PlaywrightEx.guid()
  def settle(conn) do
    page = playwright_ids(conn).page_id
    assert {:ok, _} = PlaywrightEx.Page.mouse_move(page, x: 1, y: 1, timeout: 5_000)

    assert value(conn, """
           document.fonts.ready.then(() => new Promise(resolve =>
             requestAnimationFrame(() => requestAnimationFrame(() => resolve(true)))))
           """)

    page
  end

  # unwrap/2 calls its callback synchronously and returns the original session.
  defp playwright_ids(conn) do
    ref = make_ref()
    PhoenixTest.Playwright.unwrap(conn, &send(self(), {ref, &1}))
    assert_received {^ref, ids}
    ids
  end

  @doc "Evaluates a bounded read of the current reader state."
  @spec value(PhoenixTest.Playwright.t(), String.t()) :: term()
  def value(conn, expression) do
    assert {:ok, result} =
             Frame.evaluate(playwright_ids(conn).frame_id, expression: expression, timeout: 5_000)

    result
  end

  # PlaywrightEx 0.15 exposes no helpers for these driver operations. The names
  # and parameter shapes are verified against the pinned Playwright 1.66 driver.
  @doc "Sends a single bounded Playwright command, rejecting any driver error."
  @spec command(PlaywrightEx.guid(), atom() | String.t(), map()) :: map()
  def command(guid, method, params) do
    message = %{guid: guid, method: method, params: params}
    response = Connection.send(PlaywrightEx.Supervisor.Connection, message, 5_000)
    refute Map.has_key?(response, :error), inspect(response)
    Map.get(response, :result, %{})
  end

  @doc "Returns the requested paths since the previous read."
  @spec requests() :: [String.t()]
  def requests, do: requests([])

  defp requests(paths) do
    receive do
      {:documentation_request, path} -> requests([path | paths])
    after
      0 -> Enum.reverse(paths)
    end
  end

  @doc "Fails for unexpected browser errors or any attempt to fetch an external asset."
  @spec assert_clean_browser() :: :ok
  def assert_clean_browser do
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
