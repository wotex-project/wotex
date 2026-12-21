defmodule WotexLabWorkbenchWeb.E2E.InspectionAppearanceTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbench.Test.DocumentationBrowser, as: Browser
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @widths [1440, 840, 839, 600, 599, 320, 1440]

  setup %{conn: conn} do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)

    resize(conn, 1440)

    conn =
      conn
      |> add_session_cookie(
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )
      |> visit("/")
      |> assert_has("[data-phx-main].phx-connected")
      |> click_button("Start room")
      |> assert_has(".svelte-flow__node[data-id='thing-thermostat']")

    {:ok, %{room: room}} = Sessions.verify(session.token)
    %{conn: conn, room: room}
  end

  test "the complete Thing Description reflows without a nested scroll area", %{
    conn: conn,
    room: room
  } do
    thing = Enum.find(Room.things(room), &(&1.key == "thermostat"))
    source = Jason.encode!(thing.document, pretty: true)

    conn
    |> press("button[aria-label='Actions for Thermostat']", "Shift+F10")
    |> assert_has("[role='menuitem']:focus", text: "Inspect")
    |> press(":focus", "End")
    |> press(":focus", "ArrowUp")
    |> assert_has("[role='menuitem']:focus", text: "Sources")
    |> press(":focus", "Enter")
    |> assert_has("#wl-thing-inspector-thing-thermostat details[open] .wl-thing-source")

    for width <- @widths do
      resize(conn, width)
      BrowserAccessibility.audit(conn, {:thing_source, width})

      assert Browser.value(conn, """
             (() => {
               const pre = document.querySelector("details[open] pre.wl-thing-source")
               return [pre.textContent, pre.scrollWidth <= pre.clientWidth,
                       pre.scrollHeight <= pre.clientHeight, document.documentElement.scrollWidth]
             })()
             """) == [source, true, true, width]
    end

    assert Enum.find(Room.things(room), &(&1.key == "thermostat")).stats.handler_calls ==
             thing.stats.handler_calls
  end

  test "a Run awaiting review uses the contrast palette without dispatch", %{
    conn: conn,
    room: room
  } do
    conn
    |> visit("/experiments?experiment=smart_room")
    |> click_button("#run-smart_room", "Run experiment", exact: true)
    |> assert_has("#wl-run-status .wl-badge-warning")
    |> contrast()

    for width <- @widths do
      resize(conn, width)
      BrowserAccessibility.audit(conn, {:review_status, width})
      assert_contrast(conn, "#wl-run-status .wl-badge-warning")
    end

    assert [%{status: :awaiting_approval, dispatch: nil}] = Room.runs(room)
  end

  test "the Thing Description error is legible in contrast mode", %{conn: conn, room: room} do
    before = Room.things(room)

    conn
    |> contrast()
    |> click_button("Board menu")
    |> click_button("Add Thing Description")
    |> fill_in("Thing Description JSON", with: "{")
    |> click_button("Register TD")
    |> assert_has(".wl-flash-error[role=alert]")

    for width <- [1440, 320] do
      resize(conn, width)
      BrowserAccessibility.audit(conn, {:registration_error, width})
      assert_contrast(conn, ".wl-flash-error")
    end

    assert Room.things(room) == before
  end

  defp contrast(conn) do
    conn
    |> click_button("Board menu")
    |> select("Appearance", option: "contrast")
    |> assert_has(".wl-shell[data-wotex-theme='contrast']")
    |> press("#wl-theme", "Escape")
    |> assert_has("#wl-board-toggle:focus[aria-expanded=false]")
  end

  defp assert_contrast(conn, selector) do
    assert Browser.value(conn, """
           (() => {
             const style = getComputedStyle(document.querySelector("#{selector}"))
             return [style.color, style.backgroundColor, style.borderTopColor]
           })()
           """) == ["rgb(24, 29, 39)", "rgb(255, 255, 255)", "rgb(24, 29, 39)"]
  end

  defp resize(conn, width) do
    Browser.command(conn.page_id, :set_viewport_size, %{
      viewport_size: %{width: width, height: 900}
    })
  end
end
