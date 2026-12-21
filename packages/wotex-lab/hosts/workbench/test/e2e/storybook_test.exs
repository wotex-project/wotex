defmodule WotexLabWorkbenchWeb.E2E.StorybookTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  import WotexLabWorkbench.Test.DocumentationBrowser, only: [command: 3]

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.Test.StorybookServer

  @moduletag :e2e
  @moduletag timeout: 180_000

  setup_all do
    directory = Path.expand("../../storybook-static", __DIR__)
    index = Path.join(directory, "index.json")
    assert File.regular?(index), "Build the catalogue first: pnpm run storybook:build"

    server =
      start_supervised!(
        {Bandit,
         plug: {StorybookServer, directory}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {_, port}} = ThousandIsland.listener_info(server)

    stories =
      index
      |> File.read!()
      |> JSON.decode!()
      |> Map.fetch!("entries")

    %{origin: "http://127.0.0.1:#{port}", stories: stories}
  end

  @tag :appearance
  test "system appearance follows changes without overriding explicit canvas choices", ctx do
    light = canvas(ctx, "light", "dark")
    dark = canvas(ctx, "dark", "light")
    contrast = canvas(ctx, "contrast", "dark")
    assert MapSet.size(MapSet.new([light, dark, contrast])) == 3
    assert light == canvas(ctx, "system", "light")
    media(ctx.conn, "dark")
    assert dark == canvas_paint(ctx.conn, "system", "dark")
    media(ctx.conn, "light")
    assert light == canvas_paint(ctx.conn, "system", "light")
    assert light == canvas(ctx, "unknown", "dark")
  end

  @tag :appearance
  test "keyboard selection changes the real preview and returns focus to the toolbar", ctx do
    selector = "button[aria-label^='Preview appearance ']"
    conn = visit(ctx.conn, "#{ctx.origin}/index.html?path=/story/components-canvas--connected")
    assert_has(conn, "#storybook-preview-iframe")
    preview(conn, "light")

    for {current, next, theme} <- [
          {"Light", "Dark", "dark"},
          {"Dark", "High contrast", "contrast"},
          {"High contrast", "System", "system"}
        ] do
      conn
      |> assert_has(selector, text: current)
      |> press(selector, "Enter")
      |> assert_has("[role=option]:focus", text: current)
      |> press("[role=option]:focus", "ArrowDown")
      |> assert_has("[role=option]:focus", text: next)
      |> press("[role=option]:focus", "Enter")
      |> assert_has(selector <> ":focus[aria-expanded=false]", text: next)

      preview(conn, theme)
    end

    conn
    |> press(selector, "Enter")
    |> assert_has("[role=option]:focus", text: "System")
    |> press("[role=option]:focus", "Escape")
    |> assert_has(selector <> ":focus[aria-expanded=false]", text: "System")

    preview(conn, "system")
  end

  test "canvas stories mount every connection without a resize loop or a page scrollbar", ctx do
    conn = ctx.conn
    :ok = PlaywrightEx.subscribe(conn.page_id)
    :ok = PlaywrightEx.subscribe(conn.context_id)

    for {id, nodes} <- [
          {"components-canvas--connected", 2},
          {"components-canvas--with-pins", 4},
          {"lab-islands-connected-things--connected", 2},
          {"lab-islands-connected-things--disconnected", 2},
          {"lab-islands-connected-things--empty", 0}
        ],
        width <- [1280, 320] do
      command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: 900}})

      conn
      |> story(ctx.origin, id)
      |> assert_has(".wl-connected-canvas .svelte-flow__viewport")

      if nodes == 0 do
        refute_has(conn, ".svelte-flow__node")
        refute_has(conn, ".svelte-flow__edge")
      else
        assert_has(conn, ".svelte-flow__node", count: nodes)
        assert_has(conn, ".svelte-flow__edge[role=button]", count: 1)
      end

      assert {:ok, bounds} =
               Frame.evaluate(conn.frame_id,
                 expression: """
                 new Promise(resolve => requestAnimationFrame(() => requestAnimationFrame(() => {
                   const box = document.querySelector('.wl-connected-canvas').getBoundingClientRect()
                   const page = document.documentElement
                   resolve([box.x, box.y, box.width, box.height, page.scrollWidth, page.scrollHeight])
                 })))
                 """,
                 timeout: 5_000
               )

      refute_received {:playwright_msg, %{method: :page_error}}
      assert bounds == [0, 0, width, 900, width, 900], inspect({id, width, bounds})
    end
  end

  test "reduced motion disables transitions in every published story", context do
    command(context.conn.page_id, :emulate_media, %{reduced_motion: "reduce"})

    for {id, %{"type" => "story"}} <- context.stories do
      conn = story(context.conn, context.origin, id)

      assert {:ok, true} =
               Frame.evaluate(conn.frame_id,
                 expression: """
                 (() => {
                   const items = Array.from(document.querySelectorAll('#storybook-root *'))
                   return matchMedia('(prefers-reduced-motion: reduce)').matches && items.length > 0 &&
                     items.every(item => getComputedStyle(item).transitionProperty === 'none')
                 })()
                 """,
                 timeout: 5_000
               ),
             id
    end
  end

  for {theme, system} <- [
        {"light", "dark"},
        {"dark", "light"},
        {"contrast", "dark"},
        {"system", "light"},
        {"system", "dark"}
      ] do
    @tag :appearance
    test "all stories pass the accessibility addon in #{theme} on #{system}", ctx do
      theme = unquote(theme)
      system = unquote(system)
      palette = if theme == "system", do: system, else: theme
      stories = Enum.filter(ctx.stories, fn {_, entry} -> entry["type"] == "story" end)
      assert length(stories) >= 30
      command(ctx.conn.page_id, :emulate_media, %{color_scheme: system})

      failures =
        for {id, _} <- stories do
          conn = story(ctx.conn, ctx.origin, id, theme)
          assert_has(conn, "html[data-wotex-theme='#{theme}']")
          assert_palette(conn, palette)

          assert {:ok, result} =
                   Frame.evaluate(conn.frame_id,
                     expression: accessibility_scan(id),
                     timeout: 15_000
                   )

          if result != [], do: {id, theme, system, result}
        end
        |> Enum.reject(&is_nil/1)

      assert failures == [], inspect(failures, pretty: true, limit: :infinity)
    end
  end

  test "component tabs and menus support keyboard selection and disabled buttons stay inert", %{
    conn: conn,
    origin: origin
  } do
    conn
    |> story(origin, "navigation-tabs--default")
    |> press("[role='tab'][aria-selected='true']", "End")
    |> assert_has("[role='tab']:focus[aria-selected='true']")
    |> press(":focus", "Home")
    |> assert_has("[role='tab']:first-child:focus[aria-selected='true']")

    conn
    |> story(origin, "overlays-menu--open")
    |> press("[role='menuitem']:first-child", "End")
    |> assert_has("[role='menuitem']:last-child:focus")
    |> press(":focus", "Home")
    |> assert_has("[role='menuitem']:first-child:focus")

    conn
    |> story(origin, "primitives-button--disabled")
    |> assert_has("button:disabled")
    |> press("body", "Tab")
    |> refute_has("button:focus")

    conn
    |> story(origin, "overlays-tooltip--default")
    |> assert_has(".wl-tooltip[title] button")
    |> press(".wl-tooltip button", "Space")
    |> assert_has(".wl-tooltip button:focus")
  end

  test "island grids and tabs retain keyboard focus and empty grids expose a status", %{
    conn: conn,
    origin: origin
  } do
    conn
    |> story(origin, "lab-islands-data-grid--connected")
    |> press("[role='gridcell'][tabindex='0']", "ArrowRight")
    |> assert_has("[role='gridcell'][aria-colindex='2']:focus")
    |> press(":focus", "Home")
    |> assert_has("[role='gridcell'][aria-colindex='1']:focus")
    |> press(":focus", "Enter")
    |> assert_has("[role='gridcell']:focus")

    for id <- ["lab-islands-data-grid--empty", "data-grid--empty"] do
      conn
      |> story(origin, id)
      |> assert_has("[role='status']", text: "No rows")
      |> refute_has("[role='grid']")
    end

    conn
    |> story(origin, "lab-islands-tabs--connected")
    |> press("[role='tab'][aria-selected='true']", "End")
    |> assert_has("[role='tab']:last-child:focus[aria-selected='true']")
    |> press(":focus", "Home")
    |> assert_has("[role='tab']:first-child:focus[aria-selected='true']")
  end

  test "menus skip disabled entries and native Enter activates exactly once", %{
    conn: conn,
    origin: origin
  } do
    conn
    |> story(origin, "overlays-menu--disabled-items")
    |> press("[role='menuitem']:first-child", "End")
    |> assert_has("[role='menuitem']:last-child:focus")
    |> press(":focus", "ArrowUp")
    |> assert_has("[role='menuitem']:first-child:focus")
    |> press(":focus", "Enter")
    |> assert_has("output", text: "view 1")
    |> press(":focus", "Space")
    |> assert_has("output", text: "view 2")
  end

  test "composed inputs, selects and filter rows preserve native values and keyboard actions", %{
    conn: conn,
    origin: origin
  } do
    conn
    |> story(origin, "primitives-input--default")
    |> fill_in("Name", with: "Workbench")
    |> assert_has("input", value: "Workbench")

    conn
    |> story(origin, "primitives-select-control--default")
    |> select("Region", option: "Americas")
    |> assert_has("select", selected: "Americas")

    conn
    |> story(origin, "reporting-filter--default")
    |> fill_in("Contains", with: "meter")
    |> select("State", option: "Ready", exact: false)
    |> assert_has("input", value: "meter")
    |> assert_has("select", selected: "Ready")
    |> press("#storybook-root button", "Space")
    |> assert_has("#storybook-root button:focus", text: "Apply filters")
  end

  defp preview(conn, theme) do
    assert {:ok, _} =
             Frame.wait_for_function(conn.frame_id,
               expression: """
               theme => {
                 const doc = document.querySelector('#storybook-preview-iframe')?.contentDocument
                 return doc?.documentElement.dataset.wotexTheme === theme &&
                   doc.querySelectorAll('.wl-connected-canvas .svelte-flow__node').length === 2
               }
               """,
               is_function: true,
               arg: theme,
               timeout: 5000
             )
  end

  defp media(conn, scheme) do
    command(conn.page_id, :emulate_media, %{color_scheme: scheme, reduced_motion: "reduce"})
  end

  defp canvas(ctx, requested, system) do
    media(ctx.conn, system)
    conn = story(ctx.conn, ctx.origin, "components-canvas--connected", requested)
    assert_has(conn, ".wl-connected-canvas .svelte-flow__node", count: 2)
    theme = if requested == "unknown", do: "light", else: requested
    canvas_paint(conn, theme, if(theme == "system", do: system, else: theme))
  end

  defp canvas_paint(conn, theme, expected) do
    assert_has(conn, "html[data-wotex-theme='#{theme}']")
    assert_palette(conn, expected)

    assert {:ok, [grid, icons]} =
             Frame.evaluate(conn.frame_id,
               expression: """
               (() => {
                 const grid = getComputedStyle(document.querySelector('.wl-connected-canvas')).backgroundImage
                 const icons = Array.from(document.querySelectorAll('.wl-canvas-tools img, .wl-canvas-node img'),
                   icon => [!!icon.closest('button[aria-pressed=true]'), getComputedStyle(icon).filter])
                 return [grid, icons]
               })()
               """,
               timeout: 5_000
             )

    refute grid == "none"
    assert [true, "invert(1)"] in icons
    inactive = for [false, filter] <- icons, do: filter
    assert Enum.uniq(inactive) == [if(expected == "dark", do: "invert(1)", else: "none")]
    :crypto.hash(:sha256, grid)
  end

  defp assert_palette(conn, theme) do
    tokens = Wotex.Lab.DesignSystem.tokens()[theme]

    assert {:ok, values} =
             Frame.evaluate(conn.frame_id,
               expression: """
               (() => {
                 const style = getComputedStyle(document.querySelector('#storybook-root > *'))
                 return ['canvas','surface','text','border'].map(key =>
                   style.getPropertyValue('--wotex-semantic-color-' + key).trim().toLowerCase()
                     .replace(/^#([0-9a-f])([0-9a-f])([0-9a-f])$/, '#$1$1$2$2$3$3'))
               })()
               """,
               timeout: 5_000
             )

    assert values ==
             Enum.map(~w(canvas surface text border), &Map.fetch!(tokens, "semantic.color." <> &1))
  end

  defp story(conn, origin, id, appearance \\ nil) do
    suffix = if appearance, do: "&globals=appearance:#{appearance}", else: ""
    conn = visit(conn, "#{origin}/iframe.html?id=#{id}&viewMode=story#{suffix}")

    assert {:ok, _} =
             Frame.wait_for_selector(conn.frame_id,
               selector: "#storybook-root > *",
               state: "attached",
               strict: false,
               timeout: 5_000
             )

    refute_has(conn, ".sb-errordisplay")
  end

  defp accessibility_scan(id) do
    """
    new Promise((resolve, reject) => {
      const channel = window.__STORYBOOK_ADDONS_CHANNEL__
      const timer = setTimeout(() => reject(new Error('Accessibility scan timed out')), 10000)
      channel.once('storybook/a11y/result', (result) => {
        clearTimeout(timer)
        resolve(result.violations.map(({id, nodes}) => ({id, targets: nodes.map(n => n.target)})))
      })
      channel.once('storybook/a11y/error', reject)
      channel.emit('storybook/a11y/manual', #{JSON.encode!(id)})
    })
    """
  end
end
