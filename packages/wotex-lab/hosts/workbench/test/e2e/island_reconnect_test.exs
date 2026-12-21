defmodule WotexLabWorkbenchWeb.E2E.IslandReconnectTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @canvas "[data-wotex-island='canvas']"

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

  test "a restarted LiveView accepts a fresh generation without replaying a completed Run", %{
    conn: conn,
    token: token
  } do
    conn =
      conn
      |> visit("/experiments")
      |> assert_has("[data-phx-main].phx-connected")
      |> click_button("#run-thermal", "Run experiment", exact: true)
      |> assert_has("#wl-run-panel-run-1")
      |> click_link("Close panel")
      |> assert_path("/")
      |> assert_has(@canvas <> "[data-wotex-island-state='mounted']")

    target = ".svelte-flow__node[data-id='thing-thermostat']"
    expression = "document.querySelector(\"#{target}\").style.transform"
    {:ok, start} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    press(conn, target, "Enter")
    press(conn, target, "ArrowRight")
    {:ok, moved} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    assert is_binary(moved) and moved != "" and moved != start
    viewport = "getComputedStyle(document.querySelector('.svelte-flow__viewport')).transform"
    {:ok, position} = Frame.evaluate(conn.frame_id, expression: viewport, timeout: 5_000)

    node = "[data-id='thing-thermostat'] [aria-label='Actions for Thermostat']"

    conn
    |> press(node, "Escape")
    |> assert_has(node <> ":focus")

    evaluate(conn, "void (window.canvasControl = document.activeElement)")
    before = snapshot(conn)
    {:ok, %{room: room}} = Sessions.verify(token)
    runs = Room.runs(room)
    assert [%{id: "run-1"}] = runs
    handlers = Enum.map(Room.things(room), &{&1.id, &1.stats.handler_calls})

    conn
    |> evaluate("window.liveSocket.disconnect()", fn _ -> :ok end)
    |> assert_has(@canvas <> "[data-wotex-island-state='disconnected']:focus")
    |> evaluate("window.liveSocket.connect()", fn _ -> :ok end)
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has(@canvas <> "[data-wotex-island-state='mounted']")
    |> assert_has(".svelte-flow__node[data-id='thing-thermostat']")
    |> assert_has(node <> ":focus")
    |> evaluate("window.canvasControl === document.activeElement", fn same -> assert same end)
    |> evaluate(expression, fn transform -> assert transform == moved end)
    |> evaluate(viewport, fn transform -> assert transform == position end)
    |> click_button("Actions for Thermostat")
    |> click("[role='menuitem']", "Inspect")
    |> assert_has("[aria-label='Thing inspector']")

    after_mount = snapshot(conn)
    assert after_mount["instance_id"] == before["instance_id"]
    assert String.to_integer(after_mount["generation"]) > String.to_integer(before["generation"])
    assert after_mount["capabilities"] == before["capabilities"]
    assert Room.runs(room) == runs
    assert Enum.map(Room.things(room), &{&1.id, &1.stats.handler_calls}) == handlers
  end

  defp snapshot(conn) do
    {:ok, encoded} =
      Frame.evaluate(conn.frame_id,
        expression:
          "document.querySelector('[data-wotex-island-component=canvas]').dataset.wotexIslandSnapshot",
        timeout: 5_000
      )

    encoded
    |> Base.url_decode64!(padding: false)
    |> JSON.decode!()
  end
end
