defmodule WotexLabWorkbenchWeb.E2E.CatalogueManagerTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  import WotexLabWorkbench.Test.DocumentationBrowser, only: [command: 3, value: 2]

  alias PlaywrightEx.{BrowserContext, Route}
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbenchWeb.Endpoint

  @moduletag :e2e
  @moduletag browser_context_opts: [service_workers: "block"]
  @open "#psb-breadcrumb-icon [role=button]"
  @close "#psb-close-sidebar-icon [role=button]"

  setup %{conn: conn} do
    {:ok, {_, port}} = Endpoint.server_info(:http)
    owner = self()

    {:ok, _} =
      BrowserContext.route(
        conn.context_id,
        "**/*",
        fn route, request ->
          case URI.parse(request.url) do
            %URI{host: "127.0.0.1", port: ^port, scheme: "http"} ->
              Route.continue(route)

            _ ->
              send(owner, :external_request)
              Route.abort(route, error_code: "blockedbyclient")
          end
        end,
        timeout: 5000
      )

    :ok
  end

  test "the complete live catalogue has accessible controls and permits zoom", %{conn: conn} do
    for width <- [1440, 320], url <- ["/storybook/review", "/storybook/islands"] do
      viewport(conn, width)

      conn =
        conn
        |> visit(url)
        |> assert_has("[data-fixture-id][data-layout-profile]")

      BrowserAccessibility.audit(conn, {width, url})

      assert value(conn, "document.querySelector('meta[name=viewport]').content") ==
               "width=device-width, initial-scale=1"

      assert_has(conn, "#psb-live-container[role=main] [role=heading][aria-level='1']", count: 1)
      assert_has(conn, "#psb-main > header button[aria-label='Choose a theme']")
      assert_has(conn, "#psb-search-button[aria-label='Quick search']")

      if width == 320 do
        assert_has(conn, "#psb-story-live select[aria-label='Story view']")
      end
    end

    refute_received :external_request
  end

  test "the compact index opens from the keyboard and restores focus on dismissal", %{conn: conn} do
    viewport(conn, 320)

    conn =
      conn
      |> visit("/storybook/review")
      |> assert_has("[data-fixture-id][data-layout-profile]")

    for key <- ["Enter", "Space"] do
      conn
      |> press(@open, key)
      |> assert_has(@close <> ":focus")
      |> assert_has("#psb-main[inert]")

      assert_control(conn, @close)

      conn
      |> press(@close, if(key == "Enter", do: "Escape", else: "Enter"))
      |> assert_has(@open <> ":focus")
      |> refute_has("#psb-main[inert]")

      assert_control(conn, @open)
    end

    conn
    |> press(@open, "Enter")
    |> assert_has(@close <> ":focus")
    |> press("#psb-sidebar nav a[href^='/storybook/islands']", "Enter")
    |> assert_has("[data-fixture-id='navigation-tabs'][data-layout-profile]")
    |> assert_has("#psb-live-container[role=main]")
    |> assert_has(@open <> ":focus")
    |> refute_has("#psb-main[inert]")

    BrowserAccessibility.audit(conn, :islands)
    refute_received :external_request
  end

  @tag browser_context_opts: [
         is_mobile: true,
         has_touch: true,
         service_workers: "block",
         viewport: %{width: 320, height: 900}
       ]
  test "a touch index cannot leave the wide catalogue inert on resize", %{conn: conn} do
    conn =
      conn
      |> visit("/storybook/review")
      |> assert_has("[data-fixture-id][data-layout-profile]")

    assert value(conn, "innerWidth") == 320
    tap_control(conn, @open)
    assert_has(conn, "#psb-main[inert]")
    assert_has(conn, @close <> ":focus")
    viewport(conn, 1440)
    assert_has(conn, "#psb-main:not([inert]) [data-fixture-id=review-denied]")
    assert_has(conn, "#psb-sidebar nav[aria-label=Stories]")
    viewport(conn, 320)
    assert_has(conn, "#psb-main[inert]")
    tap_control(conn, @close)
    assert_has(conn, "#psb-main:not([inert])")
    assert_has(conn, @open <> "[aria-expanded=false]")
    refute_received :external_request
  end

  defp tap_control(conn, selector) do
    command(conn.frame_id, :tap, %{selector: selector, strict: true, timeout: 5_000})
  end

  defp assert_control(conn, selector) do
    assert [true, true, true, true] =
             value(conn, """
             (() => {
               const el = document.querySelector("#{selector}")
               const box = el.getBoundingClientRect()
               const style = getComputedStyle(el)
               return [el.matches(":focus-visible"), style.outlineStyle !== "none",
                 box.width >= 44, box.height >= 44]
             })()
             """)
  end

  defp viewport(conn, width) do
    command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})
  end
end
