defmodule WotexLabWorkbenchWeb.E2E.ExperimentReconnectTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.{Room, Sessions}
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @path "/experiments?experiment=window_anomaly"
  @form "#run-window_anomaly"
  @submit @form <> " button[type=submit]"
  @notice @form <> " [role=status]"
  @seed "#parameter-window_anomaly-seed"
  @sources "#experiment-window_anomaly details"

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

  @tag browser_context_opts: [java_script_enabled: false]
  test "a disconnected page keeps Run disabled and Sources readable", ctx do
    ctx.conn
    |> visit(@path)
    |> assert_has(@submit <> ":disabled")
    |> assert_has(@notice, text: "Reconnect")
    |> click(@sources <> " summary")
    |> assert_has(@sources <> "[open] .wl-provenance")

    assert {:ok, %{room: nil}} = Sessions.verify(ctx.token)
  end

  test "rejoining preserves the draft, disclosure, selection and field focus", ctx do
    conn =
      open(ctx.conn)
      |> fill_in("Simulator seed", with: "317")
      |> click(@sources <> " summary")
      |> assert_has(@sources <> "[open] .wl-provenance")
      |> press(@seed, "Shift")

    before = BrowserAccessibility.snapshot(conn.frame_id, @sources)
    disconnect(conn)
    assert_has(conn, @seed <> ":focus")
    reconnect(conn)
    assert_has(conn, @sources <> "[open] .wl-provenance")
    assert_has(conn, @seed <> ":focus")
    assert_has(conn, "button[phx-value-id=window_anomaly][aria-pressed=true]")
    assert value(conn, "document.querySelector('#{@seed}').value") == "317"
    assert BrowserAccessibility.snapshot(conn.frame_id, @sources) == before
    assert {:ok, %{room: nil}} = Sessions.verify(ctx.token)
    assert has_no_pushes?(conn)
  end

  test "an offline edit and Enter restore the draft without submitting it", ctx do
    conn = open(ctx.conn)
    disconnect(conn)
    assert_has(conn, @submit <> ":disabled")

    conn
    |> fill_in("Simulator seed", with: "925")
    |> press(@seed, "Enter")
    |> assert_has(@seed <> ":focus")

    inert(conn)
    reconnect(conn)
    assert_has(conn, @seed <> ":focus")
    assert_has(conn, @submit <> ":enabled")
    assert value(conn, "document.querySelector('#{@seed}').value") == "925"
    assert has_no_pushes?(conn)
    assert {:ok, %{room: nil}} = Sessions.verify(ctx.token)

    conn
    |> click(@submit)
    |> assert_has("#wl-run-panel-run-1")

    assert {:ok, %{room: room}} = Sessions.verify(ctx.token)
    assert [%{status: :completed} = run] = Room.runs(room)
    assert run.params[:seed] == 925
    assert value(conn, "window.runPushes.length") == 1
  end

  test "the offline notice returns Run focus only when the user has not moved", ctx do
    conn = open(ctx.conn) |> press(@submit, "Shift")
    disconnect(conn)
    assert_has(conn, @notice <> ":focus", text: "Reconnect")
    inert(conn)
    BrowserAccessibility.audit(conn, :offline_experiment)
    reconnect(conn)
    assert_has(conn, @submit <> ":focus")
    disconnect(conn)
    assert_has(conn, @notice <> ":focus")
    press(conn, @seed, "Shift")
    reconnect(conn)
    assert_has(conn, @seed <> ":focus")
    assert has_no_pushes?(conn)
    assert {:ok, %{room: nil}} = Sessions.verify(ctx.token)
  end

  test "offline corrections must pass server validation before Run is enabled", ctx do
    conn = open(ctx.conn)
    disconnect(conn)
    assert_has(conn, @submit <> ":disabled")

    conn
    |> fill_in("Samples", with: "3")
    |> press("#parameter-window_anomaly-count", "Enter")

    reconnect(conn)
    assert_has(conn, "#parameter-window_anomaly-count-error[role=alert]")
    assert_has(conn, @submit <> ":disabled")
    assert has_no_pushes?(conn)
    assert {:ok, %{room: nil}} = Sessions.verify(ctx.token)
  end

  test "rejoining does not enable an invalid draft or queue a later Run", ctx do
    conn = open(ctx.conn) |> fill_in("Samples", with: "3")
    assert_has(conn, "#parameter-window_anomaly-count-error[role=alert]")
    assert_has(conn, @submit <> ":disabled")
    disconnect(conn)
    reconnect(conn)
    assert_has(conn, "#parameter-window_anomaly-count-error[role=alert]")
    assert_has(conn, @submit <> ":disabled")
    assert has_no_pushes?(conn)
    assert {:ok, %{room: nil}} = Sessions.verify(ctx.token)

    conn
    |> fill_in("Samples", with: "64")
    |> assert_has(@submit <> ":enabled")
    |> click(@submit)
    |> assert_has("#wl-run-panel-run-1")

    assert {:ok, %{room: room}} = Sessions.verify(ctx.token)
    assert [%{status: :completed} = run] = Room.runs(room)
    assert run.params[:count] == 64
    assert value(conn, "window.runPushes.length") == 1
  end

  test "a lost reply leaves one Run, even after another submission attempt", ctx do
    {:ok, %{room: room}} = Sessions.admit(ctx.token, :start_room)
    conn = open(ctx.conn)
    :ok = :sys.suspend(room)

    try do
      assert value(conn, "document.querySelector('#{@submit}').click() || true")
      assert pending?(room, 100)
      assert_has(conn, @notice, text: "Waiting")
      assert_has(conn, @submit <> ":disabled")
      inert(conn)
      disconnect(conn)
      assert_has(conn, @notice, text: "Run outcome unknown")
      inert(conn)
    after
      :ok = :sys.resume(room)
    end

    assert [%{status: :completed} = run] = Room.runs(room)
    reconnect(conn)
    assert_has(conn, "#recent-runs a[href='/runs/run-1']")
    assert_has(conn, @submit <> ":enabled")
    assert value(conn, "window.runPushes.length") == 1
    assert [^run] = Room.runs(room)
  end

  defp open(conn) do
    conn =
      conn
      |> visit(@path)
      |> assert_has("[data-phx-main].phx-connected")
      |> assert_has(@submit <> ":enabled")

    assert value(conn, """
           (() => {
             window.runPushes = []
             document.addEventListener("phx:push", event => {
               if (event.detail.event === "run" && event.target.id === "run-window_anomaly")
                 window.runPushes.push(event.detail.ref)
             })
             return true
           })()
           """)

    conn
  end

  defp has_no_pushes?(conn), do: value(conn, "window.runPushes.length === 0")

  defp pending?(_, 0), do: false

  defp pending?(room, attempts) do
    {:messages, messages} = Process.info(room, :messages)

    case Enum.filter(messages, &match?({:"$gen_call", _, {:run, "window_anomaly", _}}, &1)) do
      [_] ->
        true

      [] ->
        Process.sleep(10)
        pending?(room, attempts - 1)
    end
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

  defp inert(conn) do
    assert value(conn, """
           (() => {
             const form = document.querySelector('#{@form}')
             let submitted = false
             const observe = () => { submitted = true }
             document.addEventListener('submit', observe)
             try {
               form.querySelector('button').click()
               form.requestSubmit()
               return !submitted && form.querySelector('button').matches(':disabled')
             } finally {
               document.removeEventListener('submit', observe)
             }
           })()
           """)
  end

  defp value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5000)
    result
  end
end
