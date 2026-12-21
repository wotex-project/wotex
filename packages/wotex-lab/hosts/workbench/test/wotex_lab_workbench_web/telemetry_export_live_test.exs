defmodule WotexLabWorkbenchWeb.TelemetryExportLiveTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  alias WotexLabWorkbench.{Metrics, Room, Sessions}
  alias WotexLabWorkbenchWeb.Plugs.SessionToken

  test "Freeze retains the selected component and operation and exports its exact captured rows", %{
    conn: conn
  } do
    conn = get(conn, "/") |> track_session()
    token = get_session(conn, SessionToken.key())
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_submit(element(view, "#run-thermal"))
    render_patch(view, "/metrics")
    {:ok, session} = Sessions.verify(token)
    Metrics.record(session.id, :policy, :dispatch, %{duration: 7}, %{outcome: :ok})

    render_submit(element(view, "#metric-query"), %{
      "component" => "scenario",
      "operation" => "inference"
    })

    assert has_element?(view, "#metric-component option[value='scenario'][selected]")
    assert_push_event(view, "wotex:measurement:metric-query", %{message: "1 retained sample."})
    assert has_element?(view, "#metric-operation option[value='inference'][selected]")
    render_submit(element(view, "#freeze-dataset"))

    assert_push_event(view, "wotex:measurement:freeze-dataset", %{
      message: "Frozen dataset-1 · 1 row"
    })

    [frozen] = Room.snapshot(session.room).datasets
    assert frozen.rows > 0
    assert frozen.query.component == :scenario
    assert frozen.query.operation == :inference
    assert Enum.all?(frozen.samples, &(&1.component == :scenario and &1.operation == :inference))
    assert has_element?(view, "#metric-component option[value='scenario'][selected]")

    Metrics.record(session.id, :scenario, :inference, %{duration: 9}, %{outcome: :ok})

    render_submit(element(view, "#metric-query"), %{
      "component" => "scenario",
      "operation" => "inference"
    })

    assert_push_event(view, "wotex:measurement:metric-query", %{message: "2 retained samples."})

    assert render_submit(element(view, "#metric-query"), %{"component" => "invalid"}) =~
             "invalid_filter"

    refute_push_event(view, "wotex:measurement:metric-query", _)
    assert Room.snapshot(session.room).datasets == [frozen]

    report = get(recycle(conn), "/evidence/report.json") |> json_response(200)
    assert [dataset] = report["datasets"]
    assert dataset["rows"] == length(dataset["samples"])
    assert dataset["digest"] == frozen.digest
    assert Enum.map(dataset["samples"], & &1["sequence"]) == Enum.map(frozen.samples, & &1.sequence)
  end

  test "an empty panel is distinct from a refused range", %{conn: conn} do
    conn = get(conn, "/") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_submit(element(view, "#run-thermal"))
    render_patch(view, "/metrics")
    form = element(view, "#metric-compose-query")
    params = %{"metric" => "directory_operations_total", "range" => "1h"}

    assert render_submit(form, params) =~ "No samples in this range"

    assert_push_event(view, "wotex:measurement:metric-compose-query", %{
      message: "Metric for 1 hour. No samples in this range."
    })

    assert has_element?(view, "#metric-compose-result button[disabled]")
    assert render_submit(form, %{params | "range" => "2h"}) =~ "invalid_metric_query"
    refute_push_event(view, "wotex:measurement:metric-compose-query", _)

    assert render_submit(element(view, "#history-query"), %{"range" => "2h"}) =~ "invalid_range"
    refute_push_event(view, "wotex:measurement:history-query", _)
  end
end
