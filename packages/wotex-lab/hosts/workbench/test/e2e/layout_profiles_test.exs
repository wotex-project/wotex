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

  @round_trip Enum.reverse(@pairs, [{320, "compact", 76} | @pairs])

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

  test "a DOM patch during layout restores the profile without another resize", %{conn: conn} do
    :ok = PlaywrightEx.subscribe(conn.page_id)
    :ok = PlaywrightEx.subscribe(conn.context_id)

    conn =
      conn
      |> visit("/")
      |> assert_has("[data-phx-main].phx-connected")
      |> assert_has(".wl-main[data-layout-profile='expanded']")

    # A patch can remove the client-owned attributes during a canvas measurement.
    assert value(conn, """
           new Promise(resolve => {
             const content = document.querySelector(".wl-main")
             const shell = content.closest(".wotex-lab")
             const measurement = new ResizeObserver(() => {
               measurement.disconnect()
               delete content.dataset.layoutProfile
               delete shell.dataset.layoutProfile
               requestAnimationFrame(() => requestAnimationFrame(() =>
                 resolve([content.dataset.layoutProfile, shell.dataset.layoutProfile])))
             })
             measurement.observe(content)
           })
           """) == ["expanded", "expanded"]

    resize_parent(conn, 599, "compact")
    assert_has(conn, ".wotex-lab[data-layout-profile='compact']")
    refute_received {:playwright_msg, %{method: :page_error}}
    refute_received {:playwright_msg, %{method: :console, params: %{type: "error"}}}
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

  test("a Thing retains its Property receipt and error through reflow", ctx,
    do: inspect_thing(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("touch retains the selected Thing, units and recovery without another read", ctx,
    do: inspect_thing(ctx, :touch)
  )

  test("a history result and its exact query survive a narrower task", ctx, do: history(ctx, :keys))

  @tag browser_context_opts: @touch
  test("reflow with a coarse pointer keeps query scope, focus and digests", ctx,
    do: history(ctx, :touch)
  )

  test("an analysis preserves its exact result while editing a new range", ctx,
    do: analysis(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("touch reflow keeps the inspected result separate from the unfinished draft", ctx,
    do: analysis(ctx, :touch)
  )

  test("reflow preserves the selected experiment, draft and sources", ctx,
    do: experiment(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("touch resizes an experiment draft without starting a room", ctx,
    do: experiment(ctx, :touch)
  )

  test("a selected Run keeps its exact inputs and report link while resizing", ctx,
    do: sources(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("touch keeps the full record open through every layout", ctx, do: sources(ctx, :touch))

  test("a metric selection, frozen dataset and both Run records survive reflow", ctx,
    do: monitoring(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("touch preserves the measurement scope and report comparison", ctx,
    do: monitoring(ctx, :touch)
  )

  test("Run parameters and tensor values remain tied to the selected record", ctx,
    do: details(ctx, :keys)
  )

  @tag browser_context_opts: @touch
  test("the data preview stays readable with touch and reduced motion", ctx,
    do: details(ctx, :touch)
  )

  defp details(%{conn: conn, token: token}, mode) do
    motion(conn, mode)
    summary = ".wl-run-context summary"

    conn =
      conn
      |> two_runs(mode)
      |> visit("/runs/run-1?view=details")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, summary)
      |> assert_has(".wl-run-context details[open] .wl-meta-list")
      |> press(
        ".wl-run-context a[href='/evidence?run=run-1']",
        BrowserAccessibility.navigation_key("Shift+Tab")
      )
      |> assert_has(summary <> ":focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    snapshot = Room.snapshot(room)
    roles = BrowserAccessibility.snapshot(conn.frame_id, ".wl-run-context")
    assert {"definition", "run-1"} in roles
    assert {"term", "Cleanup"} in roles
    assert {"link", "Sources"} in roles
    assert {"table", "Run assertions"} in roles

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-run-panel-run-1", width, top)
      assert_focus(conn, summary, mode)
      assert_has(conn, ".wl-run-context details[open]")
      assert BrowserAccessibility.snapshot(conn.frame_id, ".wl-run-context") == roles
      BrowserAccessibility.audit(conn, {mode, :details, width})
      assert Room.snapshot(room) == snapshot
    end

    preview = "[role=region][aria-label='Bounded value preview']"

    conn =
      conn
      |> visit("/runs/run-1?view=data")
      |> assert_has("[data-phx-main].phx-connected")
      |> press(
        "[role=region][aria-label='Feature metadata']",
        BrowserAccessibility.navigation_key("Tab")
      )
      |> assert_has(preview <> ":focus")

    data = BrowserAccessibility.snapshot(conn.frame_id, ".wl-run-context")
    assert {"term", "Quality shape"} in data
    assert {"columnheader", "unit"} in data
    assert {"columnheader", "observed"} in data
    assert {"columnheader", "filled"} in data
    assert_has(conn, preview <> " td", text: "quality")

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-run-panel-run-1", width, top)
      assert_focus(conn, preview, mode)
      assert BrowserAccessibility.snapshot(conn.frame_id, ".wl-run-context") == data
      BrowserAccessibility.audit(conn, {mode, :data, width})
      assert Room.snapshot(room) == snapshot
    end
  end

  defp experiment(%{conn: conn, token: token}, mode) do
    motion(conn, mode)
    field = "#parameter-window_anomaly-seed"

    conn =
      conn
      |> visit("/experiments")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, "button[phx-value-id=window_anomaly]")
      |> assert_has("#run-window_anomaly")
      |> fill_in("Simulator seed", with: "317")
      |> activate(mode, "#experiment-window_anomaly summary")
      |> assert_has("#experiment-window_anomaly details[open] .wl-provenance")
      |> press("#parameter-window_anomaly-count", BrowserAccessibility.navigation_key("Shift+Tab"))
      |> assert_has(field <> ":focus")

    provenance = BrowserAccessibility.snapshot(conn.frame_id, "#experiment-window_anomaly details")
    assert {"term", "dataset"} in provenance

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-experiments-panel", width, top)
      assert_focus(conn, field, mode)
      assert_has(conn, "button[phx-value-id=window_anomaly][aria-pressed=true]")
      assert_has(conn, "#run-window_anomaly button[type=submit]:enabled")
      assert value(conn, "document.querySelector('#{field}').value") == "317"

      assert BrowserAccessibility.snapshot(conn.frame_id, "#experiment-window_anomaly details") ==
               provenance

      BrowserAccessibility.audit(conn, {mode, :experiment, width})
      assert {:ok, %{room: nil}} = Sessions.verify(token)
    end
  end

  defp thermal(conn, mode) do
    conn
    |> visit("/experiments")
    |> assert_has("[data-phx-main].phx-connected")
    |> activate(mode, "#run-thermal button[type=submit]")
    |> assert_has("#wl-run-result .wl-run-value", text: "°C")
    |> assert_has("#wl-run-result", text: "Inert proposal")
  end

  defp two_runs(conn, mode) do
    conn
    |> thermal(mode)
    |> visit("/experiments?experiment=window_anomaly")
    |> assert_has("[data-phx-main].phx-connected")
    |> activate(mode, "#run-window_anomaly button[type=submit]")
    |> assert_path("/runs/run-2")
    |> assert_has("#wl-run-result")
  end

  defp sources(%{conn: conn, token: token}, mode) do
    motion(conn, mode)
    summary = "#wl-run-sources summary"

    conn =
      conn
      |> two_runs(mode)
      |> visit("/evidence?run=run-1")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, summary)
      |> assert_has("#wl-run-sources details[open] pre")
      |> press(
        "#wl-run-sources .wl-actions a:first-child",
        BrowserAccessibility.navigation_key("Shift+Tab")
      )
      |> assert_has(summary <> ":focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    snapshot = Room.snapshot(room)
    run = Enum.find(snapshot.runs, &(&1.id == "run-1"))
    other = Enum.find(snapshot.runs, &(&1.id == "run-2"))
    assert run.record_digest != other.record_digest
    record = value(conn, "document.querySelector('#wl-run-sources pre').textContent")
    assert JSON.decode!(record) == Wotex.Lab.Evidence.Record.to_map(run.record)

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-evidence-panel", width, top)
      assert_focus(conn, summary, mode)
      assert_has(conn, "#wl-run-sources details[open] pre")
      assert value(conn, "document.querySelector('#wl-run-sources pre').textContent") == record
      assert_has(conn, "#wl-run-sources .wl-meta-list code", text: run.record_digest)
      refute_has(conn, "#wl-run-sources .wl-meta-list code", text: other.record_digest)
      assert_has(conn, "#wl-run-sources a[download][href='/evidence/report.json?run=run-1']")
      roles = BrowserAccessibility.snapshot(conn.frame_id, "#wl-run-sources")
      assert {"link", "Export report"} in roles
      assert {"code", run.record_digest} in roles
      BrowserAccessibility.audit(conn, {mode, :sources, width})
      assert Room.snapshot(room) == snapshot
    end
  end

  defp monitoring(%{conn: conn, token: token}, mode) do
    motion(conn, mode)
    grid = "#wl-session-measurements [role=grid]"
    cell = grid <> " [role=gridcell][aria-colindex='2']"

    conn =
      conn
      |> two_runs(mode)
      |> visit("/metrics")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, "#wl-session-measurements > summary")
      |> select("Component", option: "scenario")
      |> select("Operation", option: "inference")
      |> activate(mode, "#metric-query > button")
      |> assert_has("#metric-query:not(.phx-submit-loading) button:enabled")
      |> assert_has(grid <> " [role=gridcell][aria-colindex='2']", text: "scenario.inference")
      |> press(grid <> " [role=gridcell][tabindex='0']", "ArrowRight")
      |> assert_has(cell <> ":focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    snapshot = Room.snapshot(room)
    assert snapshot.datasets == []
    samples = BrowserAccessibility.snapshot(conn.frame_id, grid)
    panels = BrowserAccessibility.snapshot(conn.frame_id, ".wl-metric-grid")
    assert_has(conn, ".wl-metric-grid", text: "Freshness")
    assert_has(conn, ".wl-metric-grid", text: "overwritten")
    assert_has(conn, ".wl-metric-grid", text: "ms")
    assert_has(conn, cell <> ":focus", text: "scenario.inference")

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-metrics-panel", width, top)
      assert_focus(conn, cell, mode)

      assert value(conn, """
             (() => {
               const table = document.querySelector('#wl-session-measurements [role=grid]')
               const value = document.querySelector('.wl-metric-value span')
               const unit = document.querySelector('.wl-metric-value small')
               return table.scrollWidth <= table.clientWidth &&
                 parseFloat(getComputedStyle(unit).fontSize) >= 12 &&
                 value.getBoundingClientRect().top <= unit.getBoundingClientRect().top &&
                 value.getBoundingClientRect().bottom >= unit.getBoundingClientRect().bottom
             })()
             """)

      assert value(conn, "document.querySelector('#metric-component').value") == "scenario"
      assert value(conn, "document.querySelector('#metric-operation').value") == "inference"
      assert BrowserAccessibility.snapshot(conn.frame_id, grid) == samples
      assert BrowserAccessibility.snapshot(conn.frame_id, ".wl-metric-grid") == panels
      BrowserAccessibility.audit(conn, {mode, :monitor, width})
      assert Room.snapshot(room) == snapshot
    end

    conn
    |> activate(mode, "#freeze-dataset button")
    |> assert_has(".wl-flash", text: "Frozen dataset-1")
    |> assert_has("#freeze-dataset-notice[role=status]", text: "Frozen dataset-1")
    |> visit("/evidence")
    |> assert_has("[data-phx-main].phx-connected")
    |> compare_report(mode, room)
  end

  defp compare_report(conn, mode, room) do
    snapshot = Room.snapshot(room)
    assert [dataset] = snapshot.datasets
    assert dataset.rows > 0
    assert Enum.all?(dataset.samples, &(&1.component == :scenario and &1.operation == :inference))
    assert length(snapshot.runs) == 2
    assert snapshot.formal == []
    download = "#evidence-datasets a[download]"
    press(conn, "#formal-property", BrowserAccessibility.navigation_key("Shift+Tab"))
    assert_has(conn, download <> ":focus")
    roles = BrowserAccessibility.snapshot(conn.frame_id, "#wl-evidence-panel")
    assert {"link", "Export session report"} in roles
    assert {"link", "Download dataset-1"} in roles
    assert {"code", dataset.digest} in roles

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-evidence-panel", width, top)
      assert_focus(conn, download, mode)

      for run <- snapshot.runs do
        assert_has(conn, "#evidence-runs a[href='/runs/#{run.id}']", text: run.id)
        assert_has(conn, "#evidence-runs code", text: run.record_digest)
        assert {"code", run.record_digest} in roles
      end

      assert BrowserAccessibility.snapshot(conn.frame_id, "#wl-evidence-panel") == roles
      BrowserAccessibility.audit(conn, {mode, :compare, width})
      assert Room.snapshot(room) == snapshot
    end
  end

  defp analysis(%{conn: conn, token: token}, mode) do
    motion(conn, mode)

    conn =
      conn
      |> visit("/experiments")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, "#run-thermal button[type=submit]")
      |> assert_has("#wl-run-result")
      |> visit("/runs/run-1?view=analysis")
      |> assert_has("[data-phx-main].phx-connected")
      |> select("Chart mark", option: "area")
      |> activate(mode, "#run-analysis button[type=submit]")
      |> assert_has("#run-chart-0 .wl-chart-series polygon")
      |> activate(mode, "#run-insights > details > summary")
      |> assert_has("#run-insights .wl-provenance code", count: 2)
      |> fill_in("Event time from", with: "3.5")
      |> press("#analysis-series", BrowserAccessibility.navigation_key("Tab"))
      |> assert_has("#analysis-from:focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    [run] = Room.runs(room)
    link = value(conn, "document.querySelector('#analysis-deep-link').href")
    digests = BrowserAccessibility.snapshot(conn.frame_id, "#run-insights .wl-provenance")
    assert {"term", "Analysis query digest"} in digests
    assert {"term", "Source preview digest"} in digests

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, "#wl-run-panel-run-1", width, top)
      assert_focus(conn, "#analysis-from", mode)
      assert value(conn, "document.querySelector('#analysis-from').value") == "3.5"
      assert value(conn, "document.querySelector('#analysis-mark').value") == "area"
      assert value(conn, "document.querySelector('#analysis-deep-link').href") == link
      assert BrowserAccessibility.snapshot(conn.frame_id, "#run-insights .wl-provenance") == digests
      assert_has(conn, "#run-chart-0 .wl-chart-series polygon")
      assert_has(conn, "#analysis-summary th", text: "Unit")
      assert_has(conn, "#analysis-summary th", text: "Missing")
      assert_has(conn, "#analysis-summary th", text: "Nonfinite")
      BrowserAccessibility.audit(conn, {mode, :analysis, width})
      assert Room.runs(room) == [run]
    end
  end

  defp inspect_thing(%{conn: conn, token: token}, mode) do
    motion(conn, mode)
    inspector = ".wl-thing-inspector"
    label = "#read-actuator-label button"
    target = "#read-actuator-target button"

    conn =
      conn
      |> visit("/")
      |> assert_has("[data-wotex-island-state=mounted]")
      |> click_button("Start room")
      |> click_button("Actions for Actuator")
      |> click("[role=menuitem]", "Inspect")
      |> assert_has(inspector <> " h2", text: "Actuator")
      |> activate(mode, target)
      |> assert_has("section[aria-label=target] time")
      |> activate(mode, label)
      |> assert_has("#wl-property-error-actuator-label", text: "Invalid numeric reading")
      |> press(target, BrowserAccessibility.navigation_key("Shift+Tab"))
      |> assert_has(label <> ":focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    receipt = value(conn, "document.querySelector('section[aria-label=target] time').dateTime")
    calls = handler_calls(room)
    before = canvas_snapshot(conn)

    for {width, profile, top} <- @round_trip do
      resize_parent(conn, width, profile)
      assert_panel_bounds(conn, inspector, width, top, inspector)
      assert_focus(conn, label, mode)
      assert_has(conn, label <> "[aria-describedby=wl-property-error-actuator-label]")
      assert_has(conn, "section[aria-label=target] .wl-inspector-reading", text: "21.0°C")

      assert value(conn, "document.querySelector('section[aria-label=target] time').dateTime") ==
               receipt

      controls = BrowserAccessibility.snapshot(conn.frame_id, inspector)
      assert {"button", "Read label"} in controls
      assert {"button", "Read target"} in controls
      assert {"heading", "Actuator"} in controls
      BrowserAccessibility.audit(conn, {mode, :property_failure, width})
      assert canvas_snapshot(conn) == before
      assert handler_calls(room) == calls
      assert Room.runs(room) == []
    end

    conn
    |> press(label, "Escape")
    |> refute_has(inspector)
    |> assert_has(".svelte-flow__node[data-id=thing-actuator]:focus")
  end

  defp history(%{conn: conn, token: token}, mode) do
    motion(conn, mode)
    submit = "#history-query button[type=submit]"

    conn =
      conn
      |> visit("/experiments")
      |> assert_has("[data-phx-main].phx-connected")
      |> activate(mode, "#run-thermal button[type=submit]")
      |> assert_has("#wl-run-result")
      |> visit("/metrics")
      |> assert_has("[data-phx-main].phx-connected")
      |> click("details > summary", "Session measurements")
      |> select("#history-range", "Range", option: "5m")
      |> activate(mode, submit)
      |> assert_has("#history-chart-nx_duration_seconds .wl-chart-svg")
      |> activate(mode, "#history-results details:has(.wl-query-code) > summary >> nth=0")
      |> assert_has("#history-results details[open] .wl-query-code")
      |> press("#history-range", BrowserAccessibility.navigation_key("Tab"))
      |> assert_has(submit <> ":focus")

    {:ok, %{room: room}} = Sessions.verify(token)
    {:ok, %{history: history}} = Room.history(room)
    trace = :trace.session_create(__MODULE__, self(), [])

    try do
      1 = :trace.process(trace, history, true, [:receive])
      runs = Room.runs(room)
      result = value(conn, "document.querySelector('#history-results').textContent")
      assert result =~ "Range 5m"
      assert result =~ "sha256:"

      for {width, profile, top} <- @round_trip do
        resize_parent(conn, width, profile)
        assert_panel_bounds(conn, "#wl-metrics-panel", width, top)
        assert_focus(conn, submit, mode)
        assert_has(conn, "#history-results details[open] .wl-query-code", text: "sha256:")
        assert value(conn, "document.querySelector('#history-range').value") == "5m"
        assert value(conn, "document.querySelector('#history-results').textContent") == result
        controls = BrowserAccessibility.snapshot(conn.frame_id, "#history-query")
        assert {"combobox", "Range"} in controls
        assert {"button", "Load history"} in controls
        BrowserAccessibility.audit(conn, {mode, :history, width})
        assert Room.runs(room) == runs
      end

      ref = :trace.delivered(trace, history)
      assert_receive {:trace_delivered, ^history, ^ref}, 1_000
      refute_received {:trace, ^history, :receive, {:"$gen_call", _, {:acquire, _, _}}}
    after
      :trace.session_destroy(trace)
    end
  end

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
      |> press("#wl-connection-affordance", BrowserAccessibility.navigation_key("Shift+Tab"))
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
      |> press(@cancel, BrowserAccessibility.navigation_key("Shift+Tab"))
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
    |> press(@approve, BrowserAccessibility.navigation_key("Tab"))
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

  defp assert_panel_bounds(conn, selector, width, top, body_selector \\ nil) do
    body_selector = body_selector || selector <> " .wl-workbench-panel-body"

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
             const body = document.querySelector(#{JSON.encode!(body_selector)})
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
