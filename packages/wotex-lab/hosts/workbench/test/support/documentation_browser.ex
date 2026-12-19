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

    server =
      start_supervised!(
        {Bandit,
         plug: {DocumentationServer, directory}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {_, static_port}} = ThousandIsland.listener_info(server)

    [live: "http://127.0.0.1:#{live_port}", static: "http://127.0.0.1:#{static_port}"]
  end

  @doc "Reports browser errors and limits document requests to the selected local readers."
  @spec offline(map()) :: :ok
  def offline(%{conn: conn, origins: origins}) do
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

  @doc "Captures article and navigation semantics shared by hosted and static pages."
  @spec reader(PhoenixTest.Playwright.t()) :: map()
  def reader(conn) do
    value(conn, """
    ({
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

  @doc "Evaluates a bounded read of the current reader state."
  @spec value(PhoenixTest.Playwright.t(), String.t()) :: term()
  def value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    result
  end

  # PlaywrightEx 0.15 exposes no helpers for these driver operations. The names
  # and parameter shapes are verified against the pinned Playwright 1.64 driver.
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
