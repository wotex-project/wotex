defmodule WotexLabWorkbenchWeb.E2E.RoomFocusTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @start ".wl-things-empty button[phx-click=start_room]"
  @menu "#wl-board-toggle:focus[aria-expanded=false]"
  @notice "#wl-room-status[role=status][aria-atomic=true]"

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

  test "starting on the empty board and ending from the menu return focus to Board menu", %{
    conn: conn,
    token: token
  } do
    conn =
      conn
      |> board()
      |> press(@start, "Enter")
      |> assert_has(@notice, text: "Room started.")
      |> assert_has(@menu)

    assert {:ok, %{room: room}} = Sessions.verify(token)
    assert Room.runs(room) == []
    assert Enum.all?(Room.things(room), &(&1.stats.handler_calls == 0))

    conn
    |> press("#wl-board-toggle", "Enter")
    |> assert_has("#wl-board-toggle[aria-expanded=true]")
    |> press("#wl-sidebar:not([hidden]) #wl-end-room", "Enter")
    |> assert_has(@notice, text: "Room ended.")
    |> assert_has(@menu)
    |> assert_has(@start)

    assert {:ok, %{room: nil}} = Sessions.verify(token)
    refute Process.alive?(room)
  end

  for {panel, path} <- [
        {"experiments", "/experiments"},
        {"metrics", "/metrics"},
        {"evidence", "/evidence"},
        {"connections", "/things"}
      ] do
    @tag panel: panel, path: path
    test "starting in #{panel} keeps keyboard focus inside the open panel", ctx do
      selector = "#wl-#{ctx.panel}-panel"

      conn =
        if ctx.panel == "connections" do
          ctx.conn
          |> board()
          |> press(".wl-canvas-tools button[aria-label=Connections]", "Enter")
        else
          ctx.conn
          |> visit(ctx.path)
          |> assert_has("[data-phx-main].phx-connected")
        end

      target =
        if ctx.panel == "connections",
          do: "#wl-connection-temperature:focus",
          else: selector <> " [data-canvas-close]:focus"

      conn
      |> press(selector <> " button[phx-click=start_room]", "Enter")
      |> assert_has(@notice, text: "Room started.")
      |> assert_has(target)
      |> assert_path(ctx.path)

      assert {:ok, %{room: room}} = Sessions.verify(ctx.token)
      assert Room.runs(room) == []
    end
  end

  test "starting from Add Thing Description keeps the new field's focus", %{
    conn: conn,
    token: token
  } do
    conn
    |> board()
    |> press("#wl-board-toggle", "Enter")
    |> assert_has("#wl-board-toggle[aria-expanded=true]")
    |> press("#wl-sidebar:not([hidden]) button[phx-click=import_thing]", "Enter")
    |> assert_path("/things")
    |> assert_has("#wl-thing-inspector-import [aria-label='Close inspector']:focus")
    |> press("#wl-thing-inspector-import button[phx-click=start_room]", "Enter")
    |> assert_has(@notice, text: "Room started.")
    |> assert_has("#thing-description:focus")
    |> assert_has("#wl-board-toggle[aria-expanded=false]")
    |> refute_has("#thing-description-error")

    assert {:ok, %{room: room}} = Sessions.verify(token)
    assert Room.runs(room) == []
    assert Enum.all?(Room.things(room), &(&1.stats.handler_calls == 0))
  end

  test "a delayed room reply respects a later keyboard destination", %{conn: conn, token: token} do
    conn = board(conn)
    :ok = :sys.suspend(Sessions)

    try do
      conn
      |> press(@start, "Enter")
      |> assert_has(@start <> ".phx-click-loading")
      |> press(".wl-skip", "Shift")
      |> assert_has(".wl-skip:focus")
      |> refute_has(@notice, text: "Room started.")
    after
      :ok = :sys.resume(Sessions)
    end

    conn
    |> assert_has(@notice, text: "Room started.")
    |> assert_has(".wl-skip:focus")

    assert {:ok, %{room: room}} = Sessions.verify(token)
    assert Room.runs(room) == []
  end

  defp board(conn) do
    conn
    |> visit("/")
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has("[data-wotex-island-state=mounted]")
    |> assert_has(@start)
  end
end
