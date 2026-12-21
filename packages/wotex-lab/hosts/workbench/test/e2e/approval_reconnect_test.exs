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

    assert_outcome(conn, :dispatched)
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

  test "a finished review leaves focus on the panel control the user chose", ctx do
    conn = review(ctx, @cancel)
    offline(conn)
    back = "#wl-run-panel-run-1 [aria-label='Back to result']"

    conn
    |> press(back, "Shift")
    |> assert_has(back <> ":focus")

    assert {:ok, %{status: :cancelled}} = Room.cancel_run(ctx.room, ctx.pending.id)
    reconnect(conn)
    refute_has(conn, @form)
    assert_has(conn, back <> ":focus")
    assert [%{status: :cancelled, dispatch: nil}] = Room.runs(ctx.room)
    assert calls(ctx.room) == ctx.calls
  end

  test "a decision revoked by another view disappears without replay on reconnect", ctx do
    conn = review(ctx, @approve)
    offline(conn)
    assert_inert(conn, ctx)
    assert {:ok, %{status: :cancelled}} = Room.cancel_run(ctx.room, ctx.pending.id)
    reconnect(conn)
    refute_has(conn, @form)
    assert_has(conn, "#wl-run-panel-run-1", text: "No pending Action")
    assert_outcome(conn, :cancelled)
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

  for {control, event, result, word} <- [
        {@approve, "approve", :dispatched, "Approval"},
        {@cancel, "cancel", :cancelled, "Cancellation"}
      ] do
    @tag :interrupted_review
    test "#{event} remains unknown after a lost reply until the room is current", ctx do
      conn = review(ctx, unquote(control))
      key = ctx.pending.review_id
      assert scope(conn)["review_id"] == key

      assert value(conn, """
             (() => {
               window.reviewPushes = []
               document.addEventListener("phx:push", event => {
                 if (["approve", "cancel"].includes(event.detail.event))
                   window.reviewPushes.push([event.detail.ref, event.detail.event])
               })
               return true
             })()
             """)

      :ok = :sys.suspend(ctx.room)

      try do
        assert value(conn, "document.querySelector('#{unquote(control)}').click() || true")
        assert eventually_pending(ctx.room, key)
        assert_has(conn, @notice, text: "Waiting")
        assert_has(conn, @approve <> ":disabled")
        assert_has(conn, @cancel <> ":disabled")
        try_again(conn)
        disconnect(conn)
        assert_has(conn, @notice, text: unquote(word) <> " outcome unknown")

        for {width, profile} <- @widths do
          resize(conn, width, profile)
          assert_has(conn, @notice, text: "Reconnect")
          assert scope(conn)["review_id"] == key
          assert_has(conn, @approve <> ":disabled")
          assert_has(conn, @cancel <> ":disabled")
        end
      after
        :ok = :sys.resume(ctx.room)
      end

      assert [%{status: unquote(result), review_id: nil} = run] = Room.runs(ctx.room)
      after_command = calls(ctx.room)
      unchanged = after_command == ctx.calls
      assert unchanged == (unquote(result) == :cancelled)
      reconnect(conn)
      refute_has(conn, @form)
      assert_has(conn, "#wl-run-panel-run-1", text: "No pending Action")
      assert_outcome(conn, unquote(result))
      assert [^run] = Room.runs(ctx.room)
      assert calls(ctx.room) == after_command
      assert [[_, unquote(event)]] = value(conn, "Array.from(new Map(window.reviewPushes))")
    end
  end

  @tag :interrupted_review
  test "the result page cancels only once even if the reply is lost", ctx do
    button = "#cancel-run-1 button"
    notice = "#cancel-run-1 [role=status]"

    conn =
      ctx.conn
      |> visit("/runs/run-1")
      |> assert_has("[data-phx-main].phx-connected")
      |> assert_has(button <> ":enabled")
      |> press(button, "Shift")

    disconnect(conn)
    assert_has(conn, button <> ":disabled")
    assert_has(conn, notice <> ":focus", text: "Reconnect")
    assert_unchanged(ctx)
    reconnect(conn)
    assert_has(conn, button <> ":enabled:focus")

    :ok = :sys.suspend(ctx.room)

    try do
      assert value(conn, "document.querySelector('#{button}').click() || true")
      assert eventually_pending(ctx.room, ctx.pending.review_id)
      assert_has(conn, notice, text: "Waiting")
      assert_has(conn, button <> ":disabled")
      disconnect(conn)
      assert_has(conn, notice, text: "Cancellation outcome unknown")
      assert_has(conn, button <> ":disabled")
    after
      :ok = :sys.resume(ctx.room)
    end

    assert [%{status: :cancelled} = run] = Room.runs(ctx.room)
    reconnect(conn)
    refute_has(conn, button)
    assert_has(conn, "#wl-run-result", text: "cancelled")
    assert_outcome(conn, :cancelled)
    assert [^run] = Room.runs(ctx.room)
    assert calls(ctx.room) == ctx.calls
  end

  defp eventually_pending(room, key, attempts \\ 100)
  defp eventually_pending(_, _, 0), do: false

  defp eventually_pending(room, key, attempts) do
    {:messages, messages} = Process.info(room, :messages)

    case Enum.filter(messages, &match?({:"$gen_call", _, {:review, _, ^key, _}}, &1)) do
      [_] ->
        true

      [] ->
        Process.sleep(10)
        eventually_pending(room, key, attempts - 1)
    end
  end

  defp assert_outcome(conn, status) do
    label = "Smart room result, run-1, #{status}"
    target = "#wl-run-panel-run-1 h3#wl-run-status"

    for {width, profile} <- [{320, "compact"} | @widths] do
      resize(conn, width, profile)
      assert_has(conn, target <> ":focus", text: label)
      assert {"heading", label} in BrowserAccessibility.snapshot(conn.frame_id, target)

      assert value(conn, """
             (() => {
               const heading = document.activeElement
               const {left, top, width, height} = heading.getBoundingClientRect()
               const center = document.elementFromPoint(left + width / 2, top + height / 2)
               return width > 0 && height > 0 && heading.contains(center)
             })()
             """)
    end

    BrowserAccessibility.audit(conn, {:review_outcome, status})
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
    try_again(conn)
    assert_unchanged(ctx)
  end

  defp try_again(conn) do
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
