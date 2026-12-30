defmodule WotexLabWorkbenchWeb.E2E.RehearsalTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias WotexLabWorkbench.Sessions
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbench.Test.DocumentationBrowser, as: Browser
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e

  test "keyboard review and independent feedback stay within this view", %{conn: conn} do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)

    conn =
      conn
      |> add_session_cookie(
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )
      |> visit("/")
      |> click_button("Board menu")
      |> click_link("Rehearse a change")
      |> assert_has("[data-phx-main].phx-connected")
      |> assert_has("h1", text: "Rehearse a change")
      |> press("#rehearse-example-split", "Enter")
      |> assert_has("#reading-light", text: "light-meter")
      |> press("#rehearse-sample-motion-1", "Space")
      |> assert_has("#rehearsal-outcome", text: "Set the lamp level to 65%?")

    for width <- [1280, 320] do
      Browser.command(conn.page_id, :set_viewport_size, %{
        viewport_size: %{width: width, height: 900}
      })

      Browser.settle(conn)
      assert_fits(conn)
      BrowserAccessibility.audit(conn, {:review, width})
    end

    conn =
      conn
      |> press(".wl-rehearsal-jump", "Enter")
      |> assert_has("#rehearsal-outcome:focus")
      |> press("#rehearse-lose", "Enter")
      |> assert_has("#rehearsal-outcome", text: "Reply lost")
      |> press("#rehearse-advance-1", "Enter")
      |> assert_has("#rehearsal-outcome", text: "Clock advanced")
      |> press("#rehearse-sample-level-1", "Enter")
      |> assert_has("#rehearsal-outcome", text: "Feedback matches")
      |> press(".wl-rehearsal summary", "Enter")
      |> press("#rehearse-disconnect-light-meter", "Space")
      |> assert_has("#reading-light", text: "offline")
      |> BrowserAccessibility.audit(:offline)

    assert_fits(conn)

    conn
    |> press("#rehearse-reset", "Enter")
    |> refute_has("#step-4")
    |> press("#rehearse-example-monitor", "Enter")
    |> assert_has("#reading-energy")
    |> press("#rehearse-sample-energy-1", "Enter")
    |> assert_has("#reading-energy", text: "resets 1")
    |> click_link("Back to board")
    |> assert_has("#wl-board-toggle")
    |> visit("/rehearsal")
    |> assert_has("#reading-motion")
    |> refute_has("#step-4")

    assert {:ok, %{room: nil}} = Sessions.verify(session.token)
  end

  defp assert_fits(conn) do
    assert [] ==
             Browser.value(conn, """
             Array.from(document.querySelectorAll('main button, main a, main summary, main section'))
               .filter(element => {
                 const {left, right, width} = element.getBoundingClientRect()
                 return width > 0 && (left < 0 || right > document.documentElement.clientWidth ||
                   element.scrollWidth > element.clientWidth + 1)
               })
               .map(element => element.id || element.localName)
             """)
  end
end
