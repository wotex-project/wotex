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
    |> assert_has("#thing-description-error[role=alert]")

    for width <- [1440, 320] do
      resize(conn, width)
      BrowserAccessibility.audit(conn, {:registration_error, width})
      assert_contrast(conn, "#thing-description-error")
    end

    assert Room.things(room) == before
  end

  test "keyboard correction registers only the corrected Thing Description", %{
    conn: conn,
    room: room
  } do
    resize(conn, 320)
    correct_description(conn, room)
  end

  @tag browser_context_opts: BrowserAccessibility.zoom_context()
  test "high zoom keeps the JSON editor, submit button and confirmation in view", %{
    conn: conn,
    room: room
  } do
    BrowserAccessibility.at_zoom(conn, fn ->
      assert_has(conn, ".wl-main[data-layout-profile='compact']")
      correct_description(conn, room)
    end)
  end

  defp correct_description(conn, room) do
    initial = Room.things(room)
    field = "#thing-description"
    message = "#thing-description-error[role=alert]"

    conn
    |> press("#wl-board-toggle", "Enter")
    |> assert_has("#wl-board-toggle[aria-expanded=true]")
    |> press("button[phx-click='import_thing']", "Enter")
    |> assert_has(field <> ":focus")
    |> BrowserAccessibility.assert_focus_visible()
    |> submit_description("{")
    |> assert_has(message, text: "Check the JSON")
    |> assert_has(field <> ":focus[aria-invalid=true]")
    |> BrowserAccessibility.assert_focus_visible()
    |> assert_has(field <> "[aria-describedby='thing-description-help thing-description-error']")
    |> refute_has(".wl-flash-error")

    assert Browser.value(conn, "document.activeElement.value") == "{"
    assert Room.things(room) == initial

    json = keyboard_description()

    conn
    |> submit_description(json)
    |> assert_has("#register-td [role=status]", text: "Registered")
    |> assert_has("#registration-result:focus")
    |> BrowserAccessibility.assert_focus_visible()
    |> assert_has(field <> "[aria-describedby='thing-description-help']")
    |> refute_has(field <> "[aria-invalid]")
    |> refute_has(message)

    assert Browser.value(conn, "document.querySelector('#thing-description').value") == ""
    BrowserAccessibility.audit(conn, :corrected_description)

    assert [%{id: "urn:test:keyboard", consumable: false, stats: %{handler_calls: 0}}] =
             Room.things(room) -- initial
  end

  test "late registration replies leave focus where the user moved it", %{
    conn: conn,
    room: room
  } do
    before = Room.things(room)
    elsewhere = "#wl-thing-inspector-import .wl-panel-close"

    conn
    |> click_button("Board menu")
    |> click_button("Add Thing Description")
    |> assert_has("#thing-description:focus")

    conn
    |> complete_elsewhere(room, "{unfinished", elsewhere)
    |> assert_has("#thing-description-error[role=alert]")
    |> assert_has(elsewhere <> ":focus")

    assert Browser.value(conn, "document.querySelector('#thing-description').value") ==
             "{unfinished"

    assert Room.things(room) == before

    conn
    |> complete_elsewhere(room, keyboard_description(), elsewhere)
    |> assert_has("#register-td [role=status]", text: "Registered")
    |> assert_has(elsewhere <> ":focus")
    |> refute_has("#thing-description-error")

    assert Browser.value(conn, "document.querySelector('#thing-description').value") == ""

    assert [%{id: "urn:test:keyboard", consumable: false, stats: %{handler_calls: 0}}] =
             Room.things(room) -- before
  end

  defp complete_elsewhere(conn, room, text, elsewhere) do
    :ok = :sys.suspend(room)

    try do
      conn
      |> submit_description(text)
      |> assert_has("#register-td button[disabled]")
      |> press("#thing-description", BrowserAccessibility.navigation_key("Shift+Tab"))
      |> assert_has(elsewhere <> ":focus")
    after
      :ok = :sys.resume(room)
    end
  end

  defp keyboard_description do
    JSON.encode!(%{
      "@context" => Wotex.td_context_1_1(),
      "id" => "urn:test:keyboard",
      "title" => "Reading desk",
      "security" => ["nosec_sc"],
      "securityDefinitions" => %{"nosec_sc" => %{"scheme" => "nosec"}}
    })
  end

  defp submit_description(conn, text) do
    conn
    |> fill_in("Thing Description JSON", with: text)
    |> press("#thing-description", BrowserAccessibility.navigation_key("Tab"))
    |> assert_has("#register-td button:focus")
    |> BrowserAccessibility.assert_focus_visible()
    |> press(":focus", "Enter")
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
