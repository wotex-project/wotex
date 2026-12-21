defmodule WotexLabWorkbenchWeb.E2E.BackendJourneysTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.{Metrics, Room, Sessions}
  alias WotexLabWorkbench.Observability.Panels
  alias WotexLabWorkbench.Test.BrowserAccessibility
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag :e2e
  @metric_pin ".svelte-flow__node-metric"
  @menu "[role='menu'][aria-label='Metric actions']"

  setup %{conn: conn} do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)

    conn =
      add_session_cookie(
        conn,
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )

    %{conn: conn, token: session.token, session_id: session.id}
  end

  test "an executed metric query pins backend measurements and restores its saved capture paused",
       %{
         conn: conn,
         token: token
       } do
    panel = Enum.find(Panels.all(), &(&1.id == "nx_duration_seconds"))

    conn = pin_measurement(conn, panel)

    {:ok, %{room: room}} = Sessions.verify(token)
    runs = Room.runs(room)
    {:ok, %{pins: [pin]}} = Sessions.board(token)
    assert pin.metric == "nx_duration_seconds"

    assert Enum.any?(pin.result.chart.series, fn series ->
             Enum.any?(series.points, fn {_, value} -> is_number(value) end)
           end)

    conn =
      conn
      |> click_button("Save layout")
      |> assert_has("button[aria-label='Save layout'][title='Layout saved']")
      |> visit("/")
      |> assert_has(@metric_pin, text: "Paused")
      |> click_button("Actions for #{pin.title}")
      |> click(@menu <> " [role='menuitem']", "Rename / sources")
      |> assert_has("#rename-pin")
      |> fill_in("Title", with: "Measured duration")
      |> click_button("Rename")
      |> click_link("Close panel")
      |> assert_has(@metric_pin, text: "Measured duration")

    {:ok, %{pins: [restored]}} = Sessions.board(token)
    assert restored.result == pin.result
    assert restored.window == pin.window
    assert Map.delete(restored, :title) == Map.delete(pin, :title)
    assert Room.runs(room) == runs

    actions = @metric_pin <> " button[aria-label='Actions for Measured duration']"
    selected = @menu <> " [role='menuitem']:focus"

    conn
    |> click_button("Actions for Measured duration")
    |> press(selected, "End")
    |> press(selected, "ArrowUp")
    |> assert_has(selected, text: "Resume")
    |> press(selected, "Enter")
    |> assert_has(@metric_pin, text: "Auto")
    |> assert_has("#wl-pin-status", text: "Automatic refresh resumed.")
    |> assert_has(actions <> ":focus")
    |> press(":focus", "Enter")
    |> press(selected, "End")
    |> press(selected, "ArrowUp")
    |> assert_has(selected, text: "Pause")
    |> press(selected, "Enter")
    |> assert_has(@metric_pin, text: "Paused")
    |> assert_has("#wl-pin-status", text: "Automatic refresh paused.")
    |> assert_has(actions <> ":focus")
    |> press(":focus", "Enter")
    |> press(selected, "End")
    |> assert_has(selected, text: "Remove")
    |> press(selected, "Enter")
    |> refute_has(@metric_pin)
    |> assert_has("#wl-pin-status", text: "Metric removed from the board.")
    |> assert_has(".wl-canvas-tools [aria-label='Connections']:focus")

    assert {:ok, %{pins: []}} = Sessions.board(token)
    assert Room.runs(room) == runs
  end

  test "a late manual pin refresh keeps the user's new focus and the saved pause", %{
    conn: conn,
    token: token
  } do
    panel = Enum.find(Panels.all(), &(&1.id == "nx_duration_seconds"))
    conn = pin_measurement(conn, panel)
    {:ok, %{room: room}} = Sessions.verify(token)
    {:ok, %{pins: [original]}} = Sessions.board(token)
    runs = Room.runs(room)
    trigger = @metric_pin <> " button[aria-label='Actions for #{original.title}']"
    details = @metric_pin <> " summary:focus"

    conn =
      conn
      |> visit("/")
      |> assert_has(@metric_pin, text: "Paused")
      |> press(trigger, "Enter")
      |> press("[role='menuitem']:focus", "ArrowDown")
      |> assert_has("[role='menuitem']:focus", text: "Refresh")

    snapshot =
      "document.querySelector('[data-wotex-island-component=canvas]').dataset.wotexIslandSnapshot"

    assert {:ok, before} = Frame.evaluate(conn.frame_id, expression: snapshot, timeout: 5_000)
    assert is_binary(before)

    :ok = :sys.suspend(room)

    try do
      conn
      |> press(":focus", "Enter")
      |> assert_has(trigger <> ":focus")
      |> assert_has(@metric_pin <> "[aria-label$=', Updating']")
      |> refute_has("#wl-pin-status", text: "Metric refreshed.")
      |> press(":focus", BrowserAccessibility.navigation_key("Tab"))
      |> assert_has(details)
    after
      :ok = :sys.resume(room)
    end

    assert {:ok, _} =
             Frame.wait_for_function(conn.frame_id,
               expression: "before => #{snapshot} !== before",
               is_function: true,
               arg: before,
               timeout: 5_000
             )

    {:ok, %{pins: [updated]}} = Sessions.board(token)
    assert updated.id == original.id and updated.checked_at > original.checked_at
    assert is_nil(updated.error)

    conn
    |> assert_has("#wl-pin-status", text: "Metric refreshed.")
    |> assert_has(details)
    |> assert_has(@metric_pin <> "[aria-label$=', Paused']", text: "Paused")
    |> click_button("Actions for #{original.title}")
    |> assert_has(@menu <> " [role='menuitem']", text: "Resume")
    |> click(@menu <> " [role='menuitem']", "Remove")
    |> refute_has(@metric_pin)
    |> assert_has("#wl-pin-status", text: "Metric removed from the board.")
    |> assert_has(".wl-canvas-tools [aria-label='Connections']:focus")

    assert {:ok, %{pins: []}} = Sessions.board(token)
    assert Room.runs(room) == runs
  end

  test "metrics freeze and downloaded evidence contain only the owning backend records", %{
    conn: conn,
    token: token,
    session_id: session_id
  } do
    conn =
      conn
      |> visit("/experiments")
      |> click_button("#run-thermal", "Run experiment", exact: true)
      |> assert_path("/runs/run-1")
      |> assert_has("#wl-run-result")
      |> click_link("Export report")
      |> assert_download(fn download ->
        assert download.name == "wotex-lab-run-evidence.json"
        report = JSON.decode!(download.content)
        assert report["session"] == session_id
        assert report["scope"] == %{"kind" => "run", "run_id" => "run-1"}
        assert [%{"id" => "run-1", "record_digest" => "sha256:" <> _}] = report["runs"]
        assert report["datasets"] == []
      end)
      |> visit("/metrics")
      |> click("details > summary", "Session measurements")
      |> select("Component", option: "scenario")
      |> select("Operation", option: "inference")
      |> click_button("#metric-query > button", "Refresh", exact: true)
      |> click_button("Freeze visible measurements as dataset")
      |> assert_has(".wl-flash", text: "Frozen dataset-1")
      |> assert_has("#freeze-dataset-notice[role=status]", text: "Frozen dataset-1")

    {:ok, %{room: room}} = Sessions.verify(token)
    assert [dataset] = Room.snapshot(room).datasets
    {:ok, measurements} = Metrics.query(scope: session_id)

    expected =
      Enum.map(
        measurements.samples,
        &Map.take(&1, [:sequence, :at, :component, :operation, :event, :duration_ms, :outcome])
      )

    assert Enum.all?(dataset.samples, &(&1 in expected))
    assert length(dataset.samples) == dataset.rows
    assert dataset.rows > 0
    assert %DateTime{} = dataset.frozen_at

    conn =
      conn
      |> visit("/experiments")
      |> click_button("#run-thermal", "Run experiment", exact: true)
      |> assert_path("/runs/run-2")
      |> assert_has("#wl-run-result")

    {:ok, later_measurements} = Metrics.query(scope: session_id)
    assert length(later_measurements.samples) > length(measurements.samples)
    assert Room.snapshot(room).datasets == [dataset]

    conn
    |> visit("/evidence")
    |> assert_has("#evidence-runs", text: "run-1")
    |> assert_has("#evidence-datasets", text: dataset.digest)
    |> click_link("a[href='/evidence/datasets/dataset-1']", "Download")
    |> assert_download(fn download ->
      assert download.name == "wotex-lab-dataset-1.json"
      capture = JSON.decode!(download.content)
      assert capture["digest"] == dataset.digest
      assert capture["rows"] == length(capture["samples"])
      assert capture["source"]["scope"] == session_id
    end)
    |> click_link("Export session report")
    |> assert_download(fn download ->
      assert download.name == "wotex-lab-evidence.json"
      report = JSON.decode!(download.content)
      assert report["session"] == session_id
      assert length(report["runs"]) == 2
      assert length(report["datasets"]) == 1
      assert hd(report["datasets"])["samples"] != []
    end)

    assert [%{id: "run-2"}, %{id: "run-1"}] = Room.runs(room)
  end

  test "review and cancellation stay inert and an explicit approval dispatches only once", %{
    conn: conn,
    token: token
  } do
    conn =
      conn
      |> visit("/experiments?experiment=smart_room")
      |> click_button("#run-smart_room", "Run experiment", exact: true)
      |> assert_path("/runs/run-1")
      |> click_link("Review Action")
      |> assert_path("/runs/run-1", query_params: %{"view" => "review"})
      |> assert_has("#approve-run-1")

    {:ok, %{room: room}} = Sessions.verify(token)
    assert [%{status: :awaiting_approval, dispatch: nil}] = Room.runs(room)
    before = handler_calls(room)

    conn =
      conn
      |> click_link("Back to result")
      |> click_link("Review Action")
      |> assert_has("#approve-run-1")

    assert handler_calls(room) == before

    conn =
      conn
      |> click_button("Cancel run")
      |> refute_has("#approve-run-1")
      |> reconnect()
      |> refute_has("#approve-run-1")
      |> visit("/experiments?experiment=smart_room")
      |> click_button("#run-smart_room", "Run experiment", exact: true)
      |> assert_path("/runs/run-2")
      |> click_link("Review Action")
      |> assert_path("/runs/run-2", query_params: %{"view" => "review"})
      |> assert_has("#approve-run-2 button[type='submit']:enabled")
      |> reconnect()
      |> assert_has("#approve-run-2 button[type='submit']:enabled")
      |> press("#approve-run-2 button[type='submit']", "Enter")
      |> refute_has("#approve-run-2")
      |> assert_has("#wl-run-panel-run-2", text: "No pending Action")

    assert [%{status: :dispatched}, %{status: :cancelled, dispatch: nil}] = Room.runs(room)
    after_dispatch = handler_calls(room)

    conn
    |> reconnect()
    |> visit("/runs/run-2?view=review")
    |> assert_has("#wl-run-panel-run-2", text: "No pending Action")
    |> refute_has("#approve-run-2")

    assert handler_calls(room) == after_dispatch
  end

  defp pin_measurement(conn, panel) do
    conn
    |> visit("/experiments")
    |> click_button("#run-thermal", "Run experiment", exact: true)
    |> assert_path("/runs/run-1")
    |> assert_has("#wl-run-result")
    |> visit("/metrics")
    |> select("Metric", option: panel.title)
    |> select("Range", option: "5m")
    |> click_button("#metric-compose-query > button", "Query", exact: true)
    |> assert_has("#composed-metric-chart svg")
    |> click_button("Pin to workbench")
    |> assert_path("/")
    |> assert_has(@metric_pin)
    |> assert_has("#wl-board-toggle:focus")
    |> assert_has("#wl-pin-status[role=status]", text: "Metric pinned to the board.")
  end

  defp handler_calls(room), do: Enum.map(Room.things(room), &{&1.id, &1.stats.handler_calls})

  defp reconnect(conn) do
    conn
    |> evaluate("window.liveSocket.disconnect()", fn _ -> :ok end)
    |> assert_has("[data-wotex-island='canvas'][data-wotex-island-state='disconnected']")
    |> evaluate("window.liveSocket.connect()", fn _ -> :ok end)
    |> assert_has("[data-phx-main].phx-connected")
  end
end
