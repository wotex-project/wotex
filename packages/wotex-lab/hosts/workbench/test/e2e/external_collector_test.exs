defmodule WotexLabWorkbenchWeb.E2E.ExternalCollectorTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.{BrowserContext, Frame, Route}
  alias WotexLabWorkbench.Observability.{Panels, Scrape}
  alias WotexLabWorkbench.{Room, Sessions}

  alias WotexLabWorkbench.Test.{
    Collector,
    CollectorDashboard,
    GrafanaCohort,
    MixedPeers,
    ScriptedModbusPeer
  }

  alias WotexLabWorkbench.Test.CollectorObservations, as: Observations
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag e2e: true, grafana: true, external_collector: true, timeout: 600_000

  test "a viewer can check local collector captures and outages", %{conn: conn} do
    credentials = Collector.credentials()
    cohort = GrafanaCohort.start(credentials)
    assert GrafanaCohort.version(cohort) == "13.2.2"
    source = GrafanaCohort.create_datasource(cohort)
    password = GrafanaCohort.viewer(cohort)
    port = listener(credentials)
    {collector, url} = Collector.start(cohort, port)
    capture = Observations.capture(cohort, port, url)
    restrict_browser(conn, cohort)
    dashboards = import_all(conn, cohort, source)
    first = hd(dashboards)
    gauge = hd(first.panels)
    visit(conn, cohort.grafana_url <> "/login")
    assert {401, %{} = denied} = query(conn, gauge, capture)
    refute Map.has_key?(denied, "results")
    login(conn, password)

    for dashboard <- dashboards do
      open_range(conn, dashboard, capture)
      for panel <- dashboard.panels, do: check_panel(conn, panel, capture)
    end

    empty = %{from: capture.from - 600_000, to: capture.from - 300_000}
    open_range(conn, first, empty)
    assert {200, body} = query(conn, gauge, empty)
    assert CollectorDashboard.frames(body) == []
    assert panel_text(conn, gauge, :empty) =~ "unavailable"
    :ok = Observations.interrupt(cohort, capture, url)
    Collector.stop(collector)
    :ok = GrafanaCohort.stop_receiver(cohort)
    open_range(conn, first, capture)
    assert {400, %{"results" => %{"A" => %{"error" => error}}}} = query(conn, gauge, capture)
    assert is_binary(error)
    refute panel_text(conn, gauge, :error) =~ "0 rows"
    refute_received :unexpected_request
  end

  defp restrict_browser(conn, cohort) do
    owner = self()
    {:ok, {_, port}} = Endpoint.server_info(:http)
    ports = [port, URI.parse(cohort.grafana_url).port]
    :ok = PlaywrightEx.subscribe(conn.context_id)

    {:ok, _} =
      BrowserContext.route(
        conn.context_id,
        "**/*",
        fn route, request ->
          uri = URI.parse(request.url)

          if uri.scheme == "http" and uri.host == "127.0.0.1" and uri.port in ports do
            Route.continue(route)
          else
            send(owner, :unexpected_request)
            Route.abort(route, error_code: "blockedbyclient")
          end
        end,
        timeout: 5000
      )
  end

  @tag simulator: true
  test "owner loss at startup and a collector stop during a read leave the room isolated" do
    credentials = Collector.credentials()
    cohort = GrafanaCohort.start(credentials)
    port = listener(credentials)
    owner = spawn_link(fn -> Process.sleep(:infinity) end)
    {starting, url} = Collector.start(cohort, port, owner)
    ref = Process.monitor(starting)
    Process.unlink(owner)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^ref, :process, ^starting, :normal}, 7_000
    assert {:error, :econnrefused} = :gen_tcp.connect({127, 0, 0, 1}, URI.parse(url).port, [], 500)

    {collector, url} = Collector.start(cohort, port)

    Observations.await(fn ->
      match?({:ok, %{status: 200}}, Req.get(url <> "/-/ready", retry: false))
    end)

    peers = MixedPeers.start(ScriptedModbusPeer.start(lose_ack: false))
    lab = start_supervised!({Wotex.Lab, id: "collector", max_children: 128})

    registry =
      start_supervised!(
        {Sessions,
         [lab: lab, ttl_ms: 60_000, sweep_ms: 50, max_sessions: 8, name: __MODULE__.Registry] ++
           peers.options}
      )

    {:ok, session} = Sessions.open(registry)
    {:ok, %{room: room}} = Sessions.admit(registry, session.token, {:start_room, "zone"})
    read_while_stopping(room, peers.http.controller, collector)
    assert {:ok, %{value: 420}} = Room.read_property(room, "meter", "power")
    refute_received {:scripted_modbus, <<1, 16, _::binary>>}
    assert {:ok, _} = Sessions.end_room(registry, session.token, room)
  end

  defp read_while_stopping(room, controller, collector) do
    :ok = :sys.suspend(controller)
    read = Task.async(fn -> Room.read_property(room, "thermostat", "temperature") end)

    try do
      Observations.await(
        fn -> Process.info(controller, :message_queue_len) != {:message_queue_len, 0} end,
        5
      )

      :ok = Collector.stop(collector)
    after
      :sys.resume(controller)
    end

    assert {:ok, %{value: 21.5}} = Task.await(read)
    assert_received {:http_get, "/temperature"}
  end

  defp listener(credentials) do
    options = [port: 0, token_digest: :crypto.hash(:sha256, credentials.token)]

    start_supervised!(
      {WotexLabWorkbench.Observability.Supervisor, scrape: options, external_collector: true}
    )

    {:ok, {{127, 0, 0, 1}, port}} = ThousandIsland.listener_info(Scrape)
    port
  end

  defp import_all(conn, cohort, source) do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)

    conn =
      conn
      |> add_session_cookie(
        [value: %{SessionToken.key() => session.token}],
        Endpoint.session_options()
      )
      |> visit("/")

    panels = Panels.all()
    assert length(panels) == 43
    ids = ["nx_batch_rows" | List.delete(Enum.map(panels, & &1.id), "nx_batch_rows")]

    dashboards =
      for {batch, index} <- Enum.with_index(Enum.chunk_every(ids, 16)) do
        exported = downloaded(conn, batch)
        {:ok, expected} = Panels.dashboard(batch)
        assert exported == Jason.decode!(Jason.encode!(expected))
        folder = GrafanaCohort.create_folder(cohort, "Lab readings #{index}")

        assert %{status: 200, body: %{"uid" => uid}} =
                 GrafanaCohort.import(cohort, accessible_legend(exported), source, folder)

        stored = GrafanaCohort.dashboard(cohort, uid)
        assert stored["meta"]["folderUid"] == folder
        assert CollectorDashboard.matches?(exported, stored["dashboard"], source)
        panels = Enum.zip_with(stored["dashboard"]["panels"], batch, &Map.put(&1, "metric", &2))
        %{url: cohort.grafana_url <> stored["meta"]["url"], panels: panels}
      end

    clear_cookies(conn)
    dashboards
  end

  # Request the last value as accessible text instead of sampling graph pixels.
  defp accessible_legend(data) do
    legend = %{
      "displayMode" => "table",
      "placement" => "bottom",
      "calcs" => ["lastNotNull"],
      "showLegend" => true
    }

    update_in(data["panels"], fn list ->
      Enum.map(list, &put_in(&1, ["options", "legend"], legend))
    end)
  end

  defp login(conn, password) do
    result =
      value(conn, """
      async () => {
        const r = await fetch('/login',{method:'POST',headers:{'Content-Type':'application/json'},
          body:JSON.stringify({user:'viewer', password:#{Jason.encode!(password)}})})
        if (!r.ok) return false
        const orgs = await (await fetch('/api/user/orgs')).json()
        return orgs.length === 1 && orgs[0].role === 'Viewer'
      }
      """)

    assert result
  end

  defp check_panel(conn, panel, capture) do
    started = System.monotonic_time(:millisecond)
    assert {200, body} = query(conn, panel, capture)
    frames = CollectorDashboard.frames(body)
    text = panel_text(conn, panel, if(frames == [], do: :empty, else: :values))
    CollectorDashboard.check(panel["metric"], frames, text, capture)
    assert System.monotonic_time(:millisecond) - started <= 15_000
  end

  defp panel_text(conn, panel, state) do
    expression = """
    (() => {
      const node = document.querySelector('[data-testid=timeseries-panel-#{panel["id"]}]')
      if (!node) return ''
      node.scrollIntoView({block:'center'})
      const rect = node.getBoundingClientRect()
      if (rect.top >= innerHeight || rect.bottom <= 0) return ''
      const error = node.querySelector('[aria-label="Panel status"]')?.getClientRects().length > 0
      if (error !== #{state == :error}) return ''
      return node.innerText
    })()
    """

    required = if state == :values, do: "Last *", else: "unavailable"

    Observations.await(
      fn ->
        text = value(conn, expression)
        if text =~ panel["title"] and text =~ required, do: text
      end,
      145
    )
  end

  defp query(conn, panel, range) do
    [target] = panel["targets"]

    request = %{
      from: to_string(range.from),
      to: to_string(range.to),
      queries: [
        Map.merge(target, %{
          "range" => true,
          "instant" => false,
          "intervalMs" => 1000,
          "maxDataPoints" => 200
        })
      ]
    }

    response =
      value(conn, """
      async () => {
        const r = await fetch('/api/ds/query',{method:'POST',headers:{'Content-Type':'application/json'},
          body:JSON.stringify(#{Jason.encode!(request)})})
        return JSON.stringify([r.status, await r.json()])
      }
      """)

    [status, body] = Jason.decode!(response)
    {status, body}
  end

  defp open_range(conn, dashboard, range),
    do: visit(conn, dashboard.url <> "?from=#{range.from}&to=#{range.to}")

  defp downloaded(conn, ids) do
    path = "/metrics/dashboard.json?" <> Plug.Conn.Query.encode(%{"panels" => ids})
    data = value(conn, "async () => (await fetch(#{Jason.encode!(path)})).text()")
    Jason.decode!(data)
  end

  defp value(conn, expression) do
    expression =
      if String.starts_with?(expression, "async "), do: "(" <> expression <> ")()", else: expression

    {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    result
  end
end
