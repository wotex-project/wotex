defmodule WotexLabWorkbenchWeb.E2E.RunNavigationTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbench.Test.DocumentationBrowser, as: Browser
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @back "#wl-run-panel-run-1 a[aria-label='Back to result']"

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

  test "keyboard navigation stays in the selected Run", ctx do
    {conn, room} = run(ctx, "thermal")
    before = Room.snapshot(room)

    for view <- ~w(data analysis details ask) do
      round_trip(conn, view)
    end

    assert Room.snapshot(room) == before
  end

  @tag browser_context_opts: BrowserAccessibility.zoom_context()
  test "the panel reveals the invoking link again at high zoom", ctx do
    {conn, room} = run(ctx, "thermal")
    before = Room.snapshot(room)

    BrowserAccessibility.at_zoom(conn, fn ->
      assert_has(conn, ".wl-main[data-layout-profile='compact']")

      for view <- ~w(data analysis details ask) do
        round_trip(conn, view)
      end
    end)

    assert Room.snapshot(room) == before
  end

  test "opening and leaving a pending review does not choose a decision", ctx do
    {conn, room} = run(ctx, "smart_room")
    before = Room.runs(room)
    assert [%{status: :awaiting_approval, dispatch: nil}] = before
    round_trip(conn, "review")
    assert Room.runs(room) == before
  end

  test "a delayed view change respects a new focus outside the panel", ctx do
    {conn, room} = run(ctx, "thermal")
    data = tool("data")

    :ok = :sys.suspend(room)

    try do
      conn
      |> press(data, "Enter")
      |> assert_has(data <> ".phx-click-loading")
      |> press(".wl-skip", "Shift")
      |> assert_has(".wl-skip:focus")
    after
      :ok = :sys.resume(room)
    end

    conn
    |> assert_has("#wl-run-context-run-1-data")
    |> assert_has(".wl-skip:focus")
  end

  defp run(%{conn: conn, token: token}, experiment) do
    conn =
      conn
      |> visit("/experiments?experiment=#{experiment}")
      |> assert_has("[data-phx-main].phx-connected")
      |> press("#run-#{experiment} button[type=submit]", "Enter")
      |> assert_has("#wl-run-result")

    {:ok, %{room: room}} = Sessions.verify(token)
    {conn, room}
  end

  defp tool(view), do: "#wl-run-result a[href='/runs/run-1?view=#{view}']"

  defp round_trip(conn, view) do
    link = tool(view)

    conn
    |> press(link, "Enter")
    |> assert_has("#wl-run-context-run-1-#{view}")
    |> assert_has(@back <> ":focus")
    |> BrowserAccessibility.assert_focus_visible()

    assert Browser.value(conn, "document.querySelector('.wl-workbench-panel-body').scrollTop") == 0

    conn
    |> press(@back, "Enter")
    |> assert_has("#wl-run-result")
    |> assert_has(link <> ":focus")
    |> BrowserAccessibility.assert_focus_visible()
  end
end
