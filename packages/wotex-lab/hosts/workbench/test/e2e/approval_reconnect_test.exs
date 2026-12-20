defmodule WotexLabWorkbenchWeb.E2E.ApprovalReconnectTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.{Experiments, Room, Sessions}
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @review "/runs/run-1?view=review"
  @form "#approve-run-1"
  @approve @form <> " button[type=submit]"
  @cancel @form <> " button[type=button]"
  @notice @form <> " [role=status]"
  @widths [{599, "compact"}, {600, "medium"}, {839, "medium"}, {840, "expanded"}]

  setup %{conn: conn} = context do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)
    {:ok, %{room: room}} = Sessions.admit(session.token, :run)
    {:ok, experiment} = Experiments.fetch("smart_room")
    {:ok, params} = Experiments.admit(experiment, Map.get(context, :parameters, %{}))
    {:ok, pending} = Room.start_run(room, experiment.id, params)

    conn =
      add_session_cookie(
        conn,
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )

    %{conn: conn, room: room, pending: pending, calls: calls(room), token: session.token}
  end

  test "keyboard review retains focus and scope across disconnect and every profile", ctx do
    conn = review(ctx, @approve)
    before = scope(conn)
    offline(conn)

    for {width, profile} <- @widths do
      resize(conn, width, profile)
      assert_has(conn, @notice <> ":focus")
      assert_inert(conn, ctx)
      assert scope(conn) == before
      BrowserAccessibility.audit(conn, {:approval_disconnected, width})
    end

    reconnect(conn)
    assert_has(conn, @approve <> ":enabled:focus")
    assert scope(conn) == before
    assert_unchanged(ctx)

    conn
    |> press(@approve, "Enter")
    |> refute_has(@form)

    assert [%{status: :dispatched}] = Room.runs(ctx.room)
    after_dispatch = calls(ctx.room)
    refute after_dispatch == ctx.calls
    disconnect(conn)
    reconnect(conn)
    refute_has(conn, @form)
    assert calls(ctx.room) == after_dispatch
  end

  @tag browser_context_opts: [is_mobile: true, has_touch: true, service_workers: "block"]
  test "a touch user can leave recovery and explicitly cancel after reconnect", ctx do
    command(ctx.conn.page_id, :emulate_media, %{reduced_motion: "reduce"})
    conn = review(ctx, @cancel)
    offline(conn)

    for {width, profile} <- Enum.reverse(@widths) do
      resize(conn, width, profile)
      assert_inert(conn, ctx)
    end

    conn
    |> press(@notice, "Tab")
    |> assert_has(".wl-approval summary:focus")

    reconnect(conn)
    assert_has(conn, ".wl-approval summary:focus")
    assert_unchanged(ctx)
    command(conn.frame_id, :tap, %{selector: @cancel, strict: true, timeout: 5000})
    refute_has(conn, @form)
    assert [%{status: :cancelled, dispatch: nil}] = Room.runs(ctx.room)
    assert calls(ctx.room) == ctx.calls
  end

  @tag parameters: %{"ttl_ms" => "3000"}
  test "expiry while disconnected cannot restore approval or transfer focus to cancellation", ctx do
    conn = review(ctx, @approve)
    offline(conn)
    assert_inert(conn, ctx)
    deadline = ctx.pending.decision["expires_at"]
    Process.sleep(max(0, deadline - System.monotonic_time(:millisecond) + 1))
    reconnect(conn)
    assert_has(conn, @approve <> ":disabled")
    assert_has(conn, @cancel <> ":enabled")
    assert_has(conn, "#approval-title:focus")
    assert_has(conn, ".wl-approval", text: "Expired")
    assert_unchanged(ctx)
  end

  test "a decision revoked by another view disappears without replay on reconnect", ctx do
    conn = review(ctx, @approve)
    offline(conn)
    assert_inert(conn, ctx)
    assert {:ok, %{status: :cancelled}} = Room.cancel_run(ctx.room, ctx.pending.id)
    reconnect(conn)
    refute_has(conn, @form)
    assert_has(conn, "#wl-run-panel-run-1", text: "No pending Action")
    assert [%{status: :cancelled, dispatch: nil}] = Room.runs(ctx.room)
    assert calls(ctx.room) == ctx.calls
  end

  test "a replacement room reusing the Run number does not inherit approval focus", ctx do
    conn = review(ctx, @approve)
    original = scope(conn)
    assert original["review_id"] == ctx.pending.review_id
    offline(conn)
    assert {:ok, _} = Sessions.end_room(ctx.token, ctx.room)
    {:ok, %{room: room}} = Sessions.admit(ctx.token, :run)
    {:ok, replacement} = Room.start_run(room, "smart_room", ctx.pending.params)
    assert replacement.id == ctx.pending.id
    assert replacement.decision["id"] == ctx.pending.decision["id"]
    before = calls(room)

    reconnect(conn)
    assert_has(conn, "#approval-title:focus")
    assert_has(conn, @approve <> ":enabled")
    assert scope(conn)["review_id"] == replacement.review_id
    refute replacement.review_id == original["review_id"]
    assert [^replacement] = Room.runs(room)
    assert calls(room) == before
  end

  @tag browser_context_opts: [java_script_enabled: false]
  test "without JavaScript the decision is readable and both commands start disabled", ctx do
    ctx.conn
    |> visit(@review)
    |> assert_has(@approve <> ":disabled")
    |> assert_has(@cancel <> ":disabled")
    |> assert_has(@notice, text: "Reconnect")
    |> assert_has(".wl-approval", text: ctx.pending.decision["proposal_digest"])

    assert_unchanged(ctx)
  end

  defp review(ctx, button) do
    ctx.conn
    |> visit(@review)
    |> assert_has("[data-phx-main].phx-connected")
    |> assert_has(button <> ":enabled")
    |> press(button, "Shift")
    |> assert_has(button <> ":focus")
  end

  defp offline(conn) do
    disconnect(conn)
    assert_has(conn, @approve <> ":disabled")
    assert_has(conn, @cancel <> ":disabled")
    assert_has(conn, @notice <> ":focus", text: "Reconnect")
  end

  defp disconnect(conn) do
    conn
    |> evaluate("window.liveSocket.disconnect()", fn _ -> :ok end)
    |> assert_has("[data-phx-main].phx-loading")
  end

  defp reconnect(conn) do
    conn
    |> evaluate("window.liveSocket.connect()", fn _ -> :ok end)
    |> assert_has("[data-phx-main].phx-connected")
  end

  defp assert_inert(conn, ctx) do
    assert value(conn, """
           (() => {
             const form = document.querySelector('#{@form}')
             let submitted = false
             const observe = () => { submitted = true }
             document.addEventListener('submit', observe)
             try {
               form.querySelectorAll('button').forEach(button => button.click())
               form.requestSubmit()
               return !submitted && form.querySelectorAll('button:disabled').length === 2
             } finally {
               document.removeEventListener('submit', observe)
             }
           })()
           """)

    assert_unchanged(ctx)
  end

  defp assert_unchanged(ctx) do
    assert Room.runs(ctx.room) == [ctx.pending]
    assert calls(ctx.room) == ctx.calls
  end

  defp resize(conn, width, profile) do
    evaluate(conn, "document.body.style.width = '#{width}px'", fn _ -> :ok end)
    assert_has(conn, ".wl-main[data-layout-profile='#{profile}']")
    assert value(conn, "document.querySelector('.wl-main').getBoundingClientRect().width") == width
  end

  defp scope(conn),
    do: value(conn, "Object.fromEntries(new FormData(document.querySelector('#{@form}')))")

  defp calls(room), do: Enum.map(Room.things(room), &{&1.id, &1.stats.handler_calls})

  defp command(guid, method, params) do
    response = PlaywrightEx.send(%{guid: guid, method: method, params: params}, timeout: 5000)
    refute Map.has_key?(response, :error), inspect(response)
  end

  defp value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5000)
    result
  end
end
