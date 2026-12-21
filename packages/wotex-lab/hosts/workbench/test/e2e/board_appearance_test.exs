defmodule WotexLabWorkbenchWeb.E2E.BoardAppearanceTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias WotexLabWorkbench.Sessions
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbench.Test.DocumentationBrowser, as: Browser
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @mark "db6988632bafbc369ccf12cbb939a0b097886b424d8135d7e6a5cd4fbc19bc9c"
  @paint %{
    "light" => ["#f4f5f7", "#ffffff", "#181d27", "#d6dbe3"],
    "dark" => ["#181d27", "#232936", "#d6dbe3", "#444b5a"],
    "contrast" => ["#ffffff", "#ffffff", "#181d27", "#181d27"]
  }

  setup %{conn: conn} do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)

    conn =
      add_session_cookie(
        conn,
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )

    %{conn: conn, token: session.token}
  end

  for width <- [320, 768, 1440] do
    @tag width: width
    test "board appearance follows the system and explicit overrides at #{width}px", ctx do
      %{conn: conn, width: width, token: token} = ctx

      Browser.command(conn.page_id, :set_viewport_size, %{
        viewport_size: %{width: width, height: 900}
      })

      conn
      |> visit("/")
      |> assert_has("[data-phx-main].phx-connected")
      |> assert_has("[data-wotex-island='canvas'][data-wotex-island-state='mounted']")

      assert_mark(conn)
      compare(conn, width)
      assert {:ok, %{room: nil}} = Sessions.verify(token)

      conn
      |> click_button("Start room")
      |> assert_has(".svelte-flow__node[data-id='thing-thermostat']")
      |> assert_has(".svelte-flow__node[data-id='thing-actuator']")

      compare(conn, width)
    end
  end

  test "the board title uses the new palette from the first frame with reduced motion", %{
    conn: conn,
    token: token
  } do
    Browser.command(conn.page_id, :emulate_media, %{color_scheme: "light", reduced_motion: "reduce"})

    conn =
      conn
      |> visit("/")
      |> assert_has("[data-phx-main].phx-connected")
      |> assert_has("[data-wotex-island-state=mounted]")

    for theme <- ~w(dark contrast dark light) do
      conn = click_button(conn, "Board menu")
      assert Browser.value(conn, watch_title(theme))
      conn = select(conn, "Appearance", option: theme)

      [_, panel, text, _] = Map.fetch!(@paint, theme)
      colors = [rgb(panel), rgb(text)]
      assert Browser.value(conn, "window.titlePaint") == [colors, colors, colors]

      conn
      |> press("#wl-theme", "Escape")
      |> assert_has("#wl-board-toggle:focus[aria-expanded=false]")
      |> BrowserAccessibility.audit(theme)
    end

    assert {:ok, %{room: nil}} = Sessions.verify(token)
  end

  # Capture the applied theme and its first two frames before driver polling
  # or a settled screenshot can hide a one-frame contrast failure.
  defp watch_title(theme) do
    """
    (() => {
      const shell = document.querySelector('.wl-shell')
      const colors = () => {
        const button = shell.querySelector('#wl-board-toggle')
        return [getComputedStyle(button).backgroundColor, getComputedStyle(button.querySelector('span')).color]
      }
      window.titlePaint = new Promise(resolve => {
        const changes = new MutationObserver(() => {
          if (shell.dataset.wotexTheme !== '#{theme}') return
          changes.disconnect()
          const applied = colors()
          requestAnimationFrame(() => {
            const first = colors()
            requestAnimationFrame(() => resolve([applied, first, colors()]))
          })
        })
        changes.observe(shell, {attributeFilter: ['data-wotex-theme']})
      })
      return matchMedia('(prefers-reduced-motion: reduce)').matches
    })()
    """
  end

  defp compare(conn, width) do
    light = capture(conn, "light", "dark", width)
    dark = capture(conn, "dark", "light", width)
    contrast = capture(conn, "contrast", "dark", width)

    assert MapSet.size(MapSet.new([light, dark, contrast])) == 3
    assert contrast == capture(conn, "contrast", "light", width)
    assert light == capture(conn, "system", "light", width)
    assert dark == capture(conn, "system", "dark", width)
    assert light == capture(conn, "system", "light", width)
  end

  defp capture(conn, theme, system, width) do
    Browser.command(conn.page_id, :emulate_media, %{color_scheme: system, reduced_motion: "reduce"})

    selector =
      if theme == "system",
        do: ".wl-shell:not([data-wotex-theme])",
        else: ".wl-shell[data-wotex-theme='#{theme}']"

    conn
    |> click_button("Board menu")
    |> select("Appearance", option: theme)
    |> assert_has(selector)
    |> press("#wl-theme", "Escape")
    |> assert_has("#wl-board-toggle:focus[aria-expanded=false]")

    digest = settled_viewport(conn)
    effective = if theme == "system", do: system, else: theme

    assert Browser.value(conn, geometry()) == [
             width,
             900,
             20,
             20,
             38,
             "12px",
             "12px",
             "4px",
             28,
             20,
             true
           ]

    assert Browser.value(conn, paint()) == Enum.map(Map.fetch!(@paint, effective), &rgb/1)
    digest
  end

  defp rgb("#" <> hex) do
    <<r, g, b>> = Base.decode16!(hex, case: :lower)
    "rgb(#{r}, #{g}, #{b})"
  end

  # WebKit can paint a previous theme for a frame after computed colors
  # change. Settle each view independently, before comparing any themes.
  defp settled_viewport(conn), do: settle(conn, Browser.viewport_digest(conn), 7)

  defp settle(_, _, 0), do: flunk("board pixels did not settle within eight captures")

  defp settle(conn, previous, remaining) do
    case Browser.viewport_digest(conn) do
      ^previous -> previous
      current -> settle(conn, current, remaining - 1)
    end
  end

  defp geometry do
    """
    (() => {
      const button = document.querySelector('#wl-board-toggle')
      const box = button.getBoundingClientRect()
      const style = getComputedStyle(button)
      const mark = button.querySelector('img[alt="WoTEx"]').getBoundingClientRect()
      const tools = Array.from(document.querySelectorAll('.wl-canvas-tools button'))
      const compact = tools.length > 0 && tools.every(tool => {
        const {width, height} = tool.getBoundingClientRect()
        return width === 28 && height === 28 && getComputedStyle(tool).borderRadius === '4px'
      })
      return [innerWidth, innerHeight, box.left, box.top, box.height, style.paddingLeft,
              style.paddingRight, style.borderRadius, mark.width, mark.height, compact]
    })()
    """
  end

  defp paint do
    """
    (() => {
      const button = getComputedStyle(document.querySelector('#wl-board-toggle'))
      const shell = getComputedStyle(document.querySelector('.wl-shell'))
      return [shell.backgroundColor, button.backgroundColor, button.color, button.borderColor]
    })()
    """
  end

  defp assert_mark(conn) do
    assert @mark ==
             Browser.value(conn, """
             (async () => {
               const mark = document.querySelector('#wl-board-toggle img[alt="WoTEx"]')
               await mark.decode()
               const response = await fetch(mark.currentSrc, {mode: 'same-origin'})
               if (!response.ok || !response.headers.get('content-type').startsWith('image/svg+xml')) return null
               const hash = await crypto.subtle.digest('SHA-256', await response.arrayBuffer())
               return Array.from(new Uint8Array(hash), x => x.toString(16).padStart(2, '0')).join('')
             })()
             """)
  end
end
