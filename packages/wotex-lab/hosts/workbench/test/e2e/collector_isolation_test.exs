Code.require_file("../../../../test/support/remote_write_decoder.ex", __DIR__)
Code.require_file("../support/external_collector/receiver.exs", __DIR__)

defmodule WotexLabWorkbenchWeb.E2E.CollectorIsolationTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.{BrowserContext, Route}
  alias WotexLabWorkbench.{Metrics, Room, Sessions}
  alias WotexLabWorkbench.Test.{Collector, CollectorReceiver}
  alias WotexLabWorkbench.Test.CollectorObservations, as: Observations
  alias WotexLabWorkbenchWeb.{Endpoint, Plugs.SessionToken}

  @moduletag e2e: true, collector_workbench: true, timeout: 180_000
  @moduletag browser_context_opts: [service_workers: "block"]

  @count "section[aria-label='Retained samples'] .wl-metric-value > span"
  @duration "section[aria-label='Latest duration'] .wl-metric-value > span"

  test "a session can freeze measurements during a collector outage and keep running after shutdown",
       %{conn: conn} do
    credentials = Collector.credentials()
    receiver = CollectorReceiver.start(credentials)
    port = Collector.listener(credentials)
    {collector, url} = Collector.start(receiver, port)
    capture = Observations.capture(receiver, port, url)

    owner = start_room()
    other = start_room()
    assert_empty(owner)
    assert_empty(other)
    restrict_browser(conn)

    conn =
      conn
      |> add_session_cookie(
        [value: %{SessionToken.key() => owner.token}],
        Endpoint.session_options()
      )
      |> open_measurements()
      |> assert_has(".wl-empty", text: "No session measurements")
      |> refute_has(@count)
      |> run_experiment("run-1")

    samples = measurements(owner)
    assert [_ | _] = samples

    assert :ok =
             Observations.interrupt(receiver, capture, url, fn ->
               conn
               |> show_samples(samples)
               |> click_button("Freeze visible measurements as dataset")
               |> assert_has("#freeze-dataset-notice[role=status]", text: "Frozen dataset-1")

               assert_empty(other)
               :ok
             end)

    assert [dataset] = Room.snapshot(owner.room).datasets
    fields = [:sequence, :at, :component, :operation, :event, :duration_ms, :outcome]
    assert dataset.samples == Enum.map(samples, &Map.take(&1, fields))
    assert dataset.rows == length(samples)

    assert :ok = Collector.stop(collector)
    conn = run_experiment(conn, "run-2")
    later = measurements(owner)
    assert length(later) > length(samples)
    show_samples(conn, later)
    assert Room.snapshot(owner.room).datasets == [dataset]
    assert_empty(other)
    refute_received :unexpected_request
  end

  defp start_room do
    {:ok, session} = Sessions.open()
    on_exit(fn -> Sessions.revoke(session.token) end)
    {:ok, %{room: room}} = Sessions.admit(session.token, :start_room)
    %{id: session.id, token: session.token, room: room}
  end

  defp assert_empty(session) do
    assert {:error, :unavailable} = Metrics.query(scope: session.id)
    assert [] == Room.runs(session.room)
    assert [] == Room.snapshot(session.room).datasets
  end

  defp measurements(session) do
    {:ok, result} = Metrics.query(scope: session.id, component: :scenario, operation: :inference)
    result.samples
  end

  defp run_experiment(conn, id) do
    conn
    |> visit("/experiments")
    |> click_button("#run-thermal", "Run experiment", exact: true)
    |> assert_path("/runs/#{id}")
    |> assert_has("#wl-run-result")
  end

  defp open_measurements(conn) do
    conn
    |> visit("/metrics")
    |> click("details > summary", "Session measurements")
  end

  defp show_samples(conn, samples) do
    conn
    |> open_measurements()
    |> select("Component", option: "scenario")
    |> select("Operation", option: "inference")
    |> click_button("#metric-query > button", "Refresh", exact: true)
    |> assert_has(@count, text: to_string(length(samples)), exact: true)
    |> assert_has(@duration, text: to_string(List.last(samples).duration_ms), exact: true)
  end

  defp restrict_browser(conn) do
    owner = self()
    {:ok, {_, port}} = Endpoint.server_info(:http)
    :ok = PlaywrightEx.subscribe(conn.context_id)

    {:ok, _} =
      BrowserContext.route(
        conn.context_id,
        "**/*",
        fn route, request ->
          case URI.parse(request.url) do
            %URI{scheme: "http", host: "127.0.0.1", port: ^port} ->
              Route.continue(route)

            _ ->
              send(owner, :unexpected_request)
              Route.abort(route, error_code: "blockedbyclient")
          end
        end,
        timeout: 5000
      )
  end
end
