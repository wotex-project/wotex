defmodule WotexLabWorkbenchWeb.E2E.LayoutProfilesTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @touch [is_mobile: true, has_touch: true, service_workers: "block"]
  @approve "#approve-run-1 button[type=submit]"
  @cancel "#approve-run-1 button[type=button]"
  @source "#wl-connection-thing"
  @pairs [{599, "compact", 76}, {600, "medium", 20}, {839, "medium", 20}, {840, "expanded", 20}]

  setup %{conn: conn} do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)

    command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 1440, height: 900}})

    conn =
      add_session_cookie(
        conn,
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )

    %{conn: conn, token: session.token}
  end

  test("a narrower parent preserves the empty board and its island", ctx, do: empty(ctx, :keys))

  @tag browser_context_opts: @touch
  test("touch opens empty search without allocating a room in any layout", ctx,
    do: empty(ctx, :touch)
  )

  test("parent boundary pairs preserve the connection draft and graph revision", ctx,
    do: draft(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("a touch screen retains the draft and focused source with reduced motion", ctx,
    do: draft(ctx, :touch)
  )

  test("parent boundary pairs preserve the exact pending Action scope", ctx,
    do: approval(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("touch can cancel a pending Action after every layout change", ctx,
    do: approval(ctx, :touch)
  )

  defp empty(%{conn: conn, token: token}, mode) do
    motion(conn, mode)

    conn =
      conn
      |> visit("/")
      |> assert_has("[data-wotex-island='canvas'][data-wotex-island-state='mounted']")

    before = canvas_snapshot(conn)

    for {width, profile, _} <- @pairs do
      resize_parent(conn, width, profile)
      BrowserAccessibility.audit(conn, {mode, :empty, width})
      assert canvas_snapshot(conn) == before
      assert {:ok, %{room: nil}} = Sessions.verify(token)
      refute_has(conn, ".svelte-flow__node")
    end

    if mode == :touch do
      for {width, profile, _} <- @pairs do
        resize_parent(conn, width, profile)

        conn
        |> touch("#wl-board-toggle")
        |> touch("#wl-board-search")
        |> assert_has("#wl-board-search-query:focus")
        |> assert_has("#wl-board-search-content", text: "Your board is empty")
        |> BrowserAccessibility.audit({mode, :search, width})
        |> press("#wl-board-search-query", "Escape")
        |> assert_has("#wl-board-toggle:focus")

        assert {:ok, %{room: nil}} = Sessions.verify(token)
        assert canvas_content(canvas_snapshot(conn)) == canvas_content(before)
      end
    end
  end

  defp draft(%{conn: conn, token: token}, mode) do
    motion(conn, mode)

    conn =
      conn
      |> visit("/")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, "button[phx-click=start_room]:visible")
      |> assert_has(".svelte-flow__edge[data-id='temperature']")
      |> press(".svelte-flow__edge[data-id='temperature']", "Enter")
      |> select("Source", option: "Actuator")
      |> select("Property", option: "target · °C")
      |> press("#wl-connection-affordance", "Shift+Tab")
      |> assert_has(@source <> ":focus")

    before = canvas_snapshot(conn)
    {:ok, %{room: room}} = Sessions.verify(token)
    model = Room.connections(room)

    for {width, profile, top} <- @pairs do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-connections-panel", width, top)
      assert_focus(conn, @source, mode)
      controls = BrowserAccessibility.snapshot(conn.frame_id, "#wl-connections-panel")
      assert {"combobox", "Source"} in controls
      assert {"combobox", "Property"} in controls
      assert {"button", "Apply"} in controls
      BrowserAccessibility.audit(conn, {mode, :draft, width})
      assert value(conn, "document.querySelector('#wl-connection-thing').value") == "actuator"
      assert value(conn, "document.querySelector('#wl-connection-affordance').value") == "target"
      assert canvas_snapshot(conn) == before
      assert Room.connections(room) == model
      assert Room.runs(room) == []
      assert Enum.all?(Room.things(room), &(&1.stats.handler_calls == 0))
    end

    conn
    |> press(@source, "Escape")
    |> refute_has("#wl-connections-panel")
    |> assert_has(".svelte-flow__edge[data-id='temperature']:focus")
  end

  defp approval(%{conn: conn, token: token}, mode) do
    motion(conn, mode)

    conn =
      conn
      |> visit("/experiments?experiment=smart_room")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, "#run-smart_room button[type=submit]")
      |> assert_path("/runs/run-1")
      |> activate(mode, "a:has-text('Review Action')")
      |> assert_has("#approve-run-1")
      |> press(@cancel, "Shift+Tab")
      |> assert_has(@approve <> ":focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    [pending] = Room.runs(room)
    calls = handler_calls(room)

    decision =
      value(conn, "Object.fromEntries(new FormData(document.querySelector('#approve-run-1')))")

    for {width, profile, top} <- @pairs do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-run-panel-run-1", width, top)
      assert_focus(conn, @approve, mode)
      assert_has(conn, @approve <> ":enabled")
      controls = BrowserAccessibility.snapshot(conn.frame_id, ".wl-approval")
      assert {"definition", pending.decision["thing_id"]} in controls
      assert {"definition", pending.decision["action_name"]} in controls
      assert {"code", pending.decision["proposal_digest"]} in controls
      assert {"button", "Approve Action"} in controls
      assert {"button", "Cancel run"} in controls
      BrowserAccessibility.audit(conn, {mode, :approval, width})
      assert_has(conn, ".wl-approval", text: pending.decision["thing_id"])
      assert_has(conn, ".wl-approval", text: pending.decision["action_name"])
      assert_has(conn, ".wl-approval", text: pending.decision["proposal_digest"])

      assert value(
               conn,
               "Object.fromEntries(new FormData(document.querySelector('#approve-run-1')))"
             ) == decision

      assert [%{status: :awaiting_approval, dispatch: nil, decision: current}] = Room.runs(room)
      assert current == pending.decision
      assert handler_calls(room) == calls
    end

    conn
    |> press(@approve, "Tab")
    |> assert_has(@cancel <> ":focus")
    |> activate(mode, @cancel)
    |> refute_has("#approve-run-1")

    assert [%{status: :cancelled, dispatch: nil}] = Room.runs(room)
    assert handler_calls(room) == calls
  end

  defp motion(_, :keys), do: :ok

  defp motion(conn, :touch) do
    command(conn.page_id, :emulate_media, %{reduced_motion: "reduce"})
  end

  defp activate(conn, :keys, selector), do: press(conn, selector, "Enter")
  defp activate(conn, :touch, selector), do: touch(conn, selector)

  defp touch(conn, selector) do
    command(conn.frame_id, :tap, %{selector: selector, strict: true, timeout: 5000})
    conn
  end

  defp command(guid, method, params) do
    response = PlaywrightEx.send(%{guid: guid, method: method, params: params}, timeout: 5_000)
    refute Map.has_key?(response, :error), inspect(response)
  end

  defp assert_focus(conn, selector, mode) do
    assert_has(conn, selector <> ":focus")

    assert value(conn, """
           (() => {
             const field = document.activeElement
             const box = field.getBoundingClientRect()
             const x = box.left + box.width / 2
             const y = box.top + box.height / 2
             return box.width > 0 && box.height > 0 && field.contains(document.elementFromPoint(x,y))
           })()
           """)

    if mode == :touch do
      assert value(conn, """
             (() => {
               const style = getComputedStyle(document.activeElement)
               return matchMedia('(pointer: coarse)').matches && matchMedia('(prefers-reduced-motion: reduce)').matches &&
                 style.scrollBehavior === 'auto' && parseFloat(style.transitionDuration) <= 0.00001 &&
                 parseFloat(style.animationDuration) <= 0.00001
             })()
             """)
    end
  end

  defp resize_parent(conn, width, profile) do
    # The body survives LiveView patches when the search panel opens or closes.
    evaluate(conn, "document.body.style.width = '#{width}px'", fn _ ->
      :ok
    end)

    assert_has(conn, ".wl-main[data-layout-profile='#{profile}']")
    assert value(conn, "innerWidth") == 1440
    assert value(conn, "document.querySelector('.wl-main').getBoundingClientRect().width") == width
  end

  defp assert_panel_bounds(conn, selector, width, top) do
    assert value(conn, """
           (async () => {
             const node = document.querySelector(#{JSON.encode!(selector)})
             await Promise.allSettled(node.getAnimations().map(motion => motion.finished))
             const shell = document.querySelector('.wl-shell').getBoundingClientRect()
             const panel = node.getBoundingClientRect()
             return [shell.width, shell.right - panel.right, innerHeight - panel.bottom, panel.top]
           })()
           """) == [width, 20, 20, top]

    assert value(conn, """
           (() => {
             const body = document.querySelector(#{JSON.encode!(selector <> " .wl-workbench-panel-body")})
             return body.scrollWidth <= body.clientWidth
           })()
           """)
  end

  # Opening and closing search are explicit navigation events. They may advance
  # the presentation revision. Resizing alone must preserve the entire snapshot.
  defp canvas_content(encoded) do
    encoded
    |> Base.url_decode64!(padding: false)
    |> JSON.decode!()
    |> Map.delete("revision")
  end

  defp canvas_snapshot(conn),
    do:
      value(
        conn,
        "document.querySelector('[data-wotex-island=canvas] [data-wotex-island-mount]').dataset.wotexIslandSnapshot"
      )

  defp value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    result
  end

  defp handler_calls(room), do: Enum.map(Room.things(room), &{&1.id, &1.stats.handler_calls})
end
