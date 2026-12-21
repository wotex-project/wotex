defmodule WotexLabWorkbenchWeb.E2E.ConnectionsTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PhoenixTest.Playwright.{Case, Config}
  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @temperature ".svelte-flow__edge[data-id='temperature']"
  @power ".svelte-flow__edge[data-id='power']"
  @source "#wl-connection-thing"
  @connections ".wl-canvas-tools button[aria-label='Connections']"

  setup %{conn: conn} do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)
    %{conn: attach_session(conn, session.token), token: session.token}
  end

  test "canvas descriptions name the available shortcuts before and after reconnect", %{
    conn: conn,
    token: token
  } do
    conn = start_room(conn)
    node = ".svelte-flow__node[data-id='thing-thermostat']"
    assert_shortcuts(conn, true)

    conn
    |> press("#wl-board-toggle", "Tab")
    |> assert_has(@temperature <> ":focus")
    |> refute_has(node <> ".selected")
    |> press(node, "Escape")
    |> assert_has(node <> ":focus:not(.selected)")
    |> press(":focus", "Space")
    |> assert_has(node <> ".selected")
    |> press(node, "Delete")
    |> assert_has(node <> ".selected")
    |> press(node, "Escape")
    |> assert_has(node <> ":focus:not(.selected)")
    |> press(":focus", "Shift+F10")
    |> assert_has("[role='menu'][aria-label='Thing actions']")
    |> press("[role='menuitem']:focus", "Escape")
    |> assert_has(node <> ":focus")
    |> press(@temperature, "Delete")
    |> assert_has(@temperature <> ":focus")
    |> refute_has("#wl-connections-panel")
    |> evaluate("window.liveSocket.disconnect()", fn _ -> :ok end)
    |> assert_has("[data-wotex-island='canvas'][data-wotex-island-state='disconnected']:focus")

    assert_shortcuts(conn, false)

    conn
    |> evaluate("window.liveSocket.connect()", fn _ -> :ok end)
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has("[data-wotex-island='canvas'][data-wotex-island-state='mounted']")
    |> assert_has(@temperature <> ":focus")

    assert_shortcuts(conn, true)

    conn
    |> press(@temperature, "Enter")
    |> assert_has(@source <> ":focus")
    |> press(":focus", "Escape")
    |> assert_has(@temperature <> ":focus")

    assert Room.connections(room(token)).revision == 0
    assert_inert(room(token))
  end

  test "keyboard editing retains a draft and returns to its edge without moving the board", %{
    conn: conn,
    token: token
  } do
    conn = start_room(conn)
    before = viewport(conn)

    conn
    |> press("#wl-board-toggle", "Tab")
    |> assert_has(@temperature <> ":focus")
    |> press(":focus", "Enter")
    |> assert_has(@source <> ":focus")
    |> select("Source", option: "Actuator")
    |> select("Property", option: "target · °C")
    |> press(@source, "Escape")
    |> assert_path("/")
    |> refute_has("#wl-connections-panel")
    |> assert_has(@temperature <> ":focus")
    |> press(":focus", "Space")
    |> assert_has(@source <> ":focus")
    |> evaluate("document.querySelector('#wl-connection-thing').value", &assert(&1 == "actuator"))
    |> evaluate(
      "document.querySelector('#wl-connection-affordance').value",
      &assert(&1 == "target")
    )

    room = room(token)
    assert Room.connections(room).revision == 0

    conn
    |> press("button[type='submit']", "Enter")
    |> assert_has("#wl-connection-temperature:focus")
    |> press(":focus", "Escape")
    |> assert_path("/")
    |> refute_has("#wl-connections-panel")
    |> assert_has(@temperature <> ":focus[aria-label='Configure target · °C connection']")

    assert viewport(conn) == before
    assert Room.connections(room).revision == 1
    assert_inert(room)
  end

  test "return focus survives a canvas snapshot that finishes after the panel closes", %{conn: conn} do
    conn = start_room(conn)

    conn
    |> press("#wl-board-toggle", "Tab")
    |> assert_has(@temperature <> ":focus")
    |> evaluate(
      """
      (() => {
        window.originalDigest = crypto.subtle.digest.bind(crypto.subtle)
        window.heldDigests = []
        crypto.subtle.digest = (...args) => new Promise((resolve, reject) => {
          window.heldDigests.push(() => window.originalDigest(...args).then(resolve, reject))
        })
      })()
      """,
      fn _ -> :ok end
    )
    |> press(":focus", "Enter")
    |> assert_has(@source <> ":focus")
    |> press(@source, "Escape")
    |> assert_path("/")
    |> refute_has("#wl-connections-panel")
    |> evaluate(
      """
      (async () => {
        crypto.subtle.digest = window.originalDigest
        const held = window.heldDigests.splice(0)
        await Promise.all(held.map(release => release()))
        await new Promise(requestAnimationFrame)
        await new Promise(requestAnimationFrame)
        return held.length
      })()
      """,
      &assert(&1 > 0)
    )
    |> assert_has(@temperature <> ":focus")
  end

  test "an unavailable canvas returns panel focus to the visible board menu", %{conn: conn} do
    conn
    |> start_room()
    |> visit("/things?panel=connections")
    |> assert_has("#wl-connections-panel")
    |> evaluate(
      "document.querySelector('[data-wotex-island=canvas]').dataset.wotexIslandState = 'failed'",
      fn _ -> :ok end
    )
    |> click_link("Close panel")
    |> refute_has("#wl-connections-panel")
    |> assert_has("#wl-board-toggle:focus")
  end

  test "Back, Cancel, Apply and native Remove focus the edited row and recover a removed origin", %{
    conn: conn,
    token: token
  } do
    conn = start_room(conn)

    conn
    |> press("#wl-board-toggle", "Tab")
    |> press(":focus", "Tab")
    |> assert_has(@power <> ":focus")
    |> press(":focus", "Enter")
    |> assert_has(@source <> ":focus")
    |> press("button[aria-label='Back to connections']", "Enter")
    |> assert_has("#wl-connection-power:focus")
    |> press(":focus", "Enter")
    |> press("button[phx-click='cancel_connection']", "Enter")
    |> assert_has("#wl-connection-power:focus")
    |> press(":focus", "Enter")
    |> press("button[type='submit']", "Enter")
    |> assert_has("#wl-connection-power:focus")
    |> press(":focus", "Enter")
    |> press("button[phx-click='remove_connection']", "Enter")
    |> assert_has("#wl-connection-power:focus[aria-label='Connect Power']")
    |> refute_has(@power)
    |> press(":focus", "Escape")
    |> assert_path("/")
    |> refute_has("#wl-connections-panel")
    |> assert_has(@connections <> ":focus")
    |> press(":focus", "Enter")
    |> assert_has("#wl-connections-list")
    |> click_button("Connect Power")
    |> select("Source", option: "Energy meter")
    |> select("Property", option: "power · W")
    |> press("button[type='submit']", "Enter")
    |> assert_has("#wl-connection-power:focus[aria-label='Change Power']")
    |> assert_has(@power)

    room = room(token)
    assert Room.connections(room).revision == 2
    assert_inert(room)
  end

  test "edge and Thing context menus support keyboard navigation and restore their origin", %{
    conn: conn,
    token: token
  } do
    conn = start_room(conn)

    conn
    |> press(@temperature, "Shift+F10")
    |> assert_has("[role='menu'][aria-label='Connection actions']")
    |> assert_has("[role='menuitem']:focus")
    # Firefox sends a contextmenu event to the newly focused item after Shift+F10.
    |> evaluate(
      """
      [0, 2].map(button => document.activeElement.dispatchEvent(
        new MouseEvent("contextmenu", {button, bubbles: true, cancelable: true})
      ))
      """,
      fn dispatched -> assert dispatched == [false, true] end
    )
    |> press("[role='menuitem']:focus", "Escape")
    |> assert_has(@temperature <> ":focus")
    |> press(
      ".svelte-flow__node[data-id='thing-thermostat'] button[aria-label='Actions for Thermostat']",
      "Shift+F10"
    )
    |> assert_has("[role='menu'][aria-label='Thing actions']")
    |> press("[role='menuitem']:focus", "End")
    |> assert_has("[role='menuitem']:focus", text: "Room metrics")
    |> press(":focus", "ArrowUp")
    |> assert_has("[role='menuitem']:focus", text: "Sources")
    |> press(":focus", "Home")
    |> assert_has("[role='menuitem']:focus", text: "Inspect")
    |> press(":focus", "Tab")
    |> refute_has("[role='menu']")
    |> refute_has("body:focus")

    assert_inert(room(token))
  end

  test "profile changes preserve the focused editor and use a visible fallback at 320 pixels", %{
    conn: conn,
    token: token
  } do
    conn = start_room(conn)

    conn
    |> press(@power, "Enter")
    |> assert_has(@source <> ":focus")

    before = viewport(conn)

    for {width, profile, top} <- [
          {599, "compact", 76},
          {600, "medium", 20},
          {839, "medium", 20},
          {840, "expanded", 20},
          {320, "compact", 76}
        ] do
      resize(conn, width)

      conn
      |> assert_has(".wl-main[data-layout-profile='#{profile}']")
      |> assert_has(@source <> ":focus")
      |> evaluate(
        """
        (() => {
          const box = document.querySelector('#wl-connections-panel').getBoundingClientRect();
          return [innerWidth, document.documentElement.scrollWidth <= innerWidth,
                  innerWidth - box.right, innerHeight - box.bottom, box.top];
        })()
        """,
        &assert(&1 == [width, true, 20, 20, top])
      )
    end

    conn
    |> press(@source, "Escape")
    |> assert_path("/")
    |> refute_has("#wl-connections-panel")
    |> assert_has(@connections <> ":focus")

    assert viewport(conn) == before
    assert_inert(room(token))
  end

  test "a second browser changes wiring; stale Reload and a replaced edge recover focus", context do
    %{conn: conn, token: token} = context
    conn = start_room(conn)

    peer =
      Config.global()
      |> Case.new_session(context)
      |> attach_session(token)
      |> visit("/")

    conn
    |> press(@power, "Enter")
    |> assert_has(@source <> ":focus")

    peer
    |> assert_has(@power)
    |> press(@power, "Enter")
    |> click_button("Remove")
    |> assert_has("#wl-connection-power[aria-label='Connect Power']")

    conn
    |> refute_has(@power, timeout: 8_000)
    |> assert_has(@source <> ":focus")

    peer
    |> click_button("Connect Power")
    |> select("Source", option: "Energy meter")
    |> select("Property", option: "power · W")
    |> click_button("Apply")
    |> assert_has(@power)

    conn
    |> assert_has(@power, timeout: 8_000)
    |> press(@source, "Escape")
    |> assert_path("/")
    |> refute_has("#wl-connections-panel")
    |> assert_has(@power <> ":focus")
    |> press(":focus", "Enter")
    |> click_button("Apply")
    |> assert_has("#wl-connection-editor [role='alert']", text: "Connections changed")
    |> assert_has("button:has-text('Reload draft'):not(:disabled)")
    |> press("button:has-text('Reload draft')", "Enter")
    |> refute_has("#wl-connection-editor [role='alert']")
    |> assert_has(@source <> ":focus")

    room = room(token)
    assert Room.connections(room).revision == 2
    assert_inert(room)
  end

  defp attach_session(conn, token) do
    add_session_cookie(conn, [value: %{SessionToken.key() => token}], Endpoint.session_options())
  end

  defp start_room(conn) do
    conn
    |> visit("/")
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has("[data-wotex-island='canvas'][data-wotex-island-state='mounted']")
    |> click_button("Start room")
    |> assert_has(@temperature)
    |> assert_has(@power)
  end

  defp room(token) do
    {:ok, %{room: room}} = Sessions.verify(token)
    room
  end

  defp assert_inert(room) do
    assert Room.runs(room) == []
    assert Enum.all?(Room.things(room), &(&1.stats.handler_calls == 0))
  end

  defp assert_shortcuts(conn, connected?) do
    actions = if connected?, do: "Press Shift+F10 for actions.", else: "Reconnect for actions."

    node =
      "Press Enter or Space to select. Use the arrow keys to move the selection. Press Escape to deselect. " <>
        actions

    edge =
      if connected? do
        "Press Enter or Space to edit this connection. Press Shift+F10 for actions."
      else
        "Reconnect to edit this connection."
      end

    for {kind, expected} <- [{"node", node}, {"edge", edge}] do
      {:ok, descriptions} =
        Frame.evaluate(conn.frame_id,
          expression: """
          Array.from(document.querySelectorAll('.svelte-flow__#{kind}'), element => ({
            label: element.getAttribute('aria-label'),
            tab: element.tabIndex,
            visible: element.checkVisibility(),
            description: (element.getAttribute('aria-describedby') ?? '').split(/\\s+/)
              .map(id => document.getElementById(id)?.textContent.trim()).join(' ')
          }))
          """,
          timeout: 5_000
        )

      assert descriptions != []

      for subject <- descriptions do
        assert %{"tab" => 0, "label" => label, "description" => actual} = subject
        assert subject["visible"] == connected?
        assert is_binary(label) and label != ""
        assert actual == expected
      end
    end
  end

  defp viewport(conn) do
    {:ok, transform} =
      Frame.evaluate(conn.frame_id,
        expression: "getComputedStyle(document.querySelector('.svelte-flow__viewport')).transform",
        timeout: 5_000
      )

    transform
  end

  defp resize(conn, width) do
    # The Elixir driver has no Page.set_viewport_size wrapper in this pinned cohort.
    response =
      PlaywrightEx.send(
        %{
          guid: conn.page_id,
          method: :set_viewport_size,
          params: %{viewport_size: %{width: width, height: 900}}
        },
        timeout: 5_000
      )

    refute Map.has_key?(response, :error)
  end
end
