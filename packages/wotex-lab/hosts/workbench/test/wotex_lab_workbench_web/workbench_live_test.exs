defmodule WotexLabWorkbenchWeb.WorkbenchLiveTest do
  @moduledoc false

  use WotexLabWorkbenchWeb.ConnCase, async: false

  alias Plug.Conn.Query
  alias WotexLabWorkbench.Observability.Supervisor, as: ObservabilitySupervisor
  alias WotexLabWorkbench.Sessions
  alias WotexLabWorkbenchWeb.{ComponentHarness, Components}
  alias WotexLabWorkbenchWeb.Components.Shell
  alias WotexLabWorkbenchWeb.Plugs.{ContentSecurityPolicy, SessionToken}

  @beamlens_registry %{
    primary: "Test",
    clients: [
      %{
        name: "Test",
        provider: "openai-generic",
        options: %{base_url: "http://127.0.0.1:1/v1", model: "test"}
      }
    ]
  }
  @beamlens_capability "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb"

  test "the endpoint issues a scoped session with restrictive headers and no room side effect", %{
    conn: conn
  } do
    before = Sessions.count()
    conn = get(conn, "/") |> track_session()
    html = html_response(conn, 200)

    assert html =~ "Lab room"
    assert html =~ ~s(data-wotex-island="canvas")
    refute html =~ ~s(id="run-thermal")
    assert html =~ "Start room"
    assert html =~ ~r/data-wotex-token-digest="sha256:[0-9a-f]{64}"/
    assert html =~ ~r/data-wotex-component-digest="sha256:[0-9a-f]{64}"/
    assert html =~ ~r/data-wotex-fixture-digest="sha256:[0-9a-f]{64}"/
    assert html =~ ~r/data-wotex-stylesheet-digest="sha256:[0-9a-f]{64}"/
    assert Sessions.count() == before + 1
    assert is_binary(get_session(conn, SessionToken.key()))

    [policy] = get_resp_header(conn, "content-security-policy")
    assert policy =~ "default-src 'self'"
    assert policy =~ "frame-ancestors 'none'"
    assert policy =~ "object-src 'none'"
    assert get_resp_header(conn, "referrer-policy") == ["no-referrer"]
    refute html =~ "https://cdn"
  end

  test "a browser flow runs an experiment and preserves Action separation", %{conn: conn} do
    conn = get(conn, "/") |> track_session()
    {:ok, view, html} = live(recycle(conn), "/experiments")
    assert html =~ "Start disposable room"
    assert html =~ ~s(phx-disable-with="Running…")

    html = render_click(element(view, "button[phx-click='start_room']"))
    assert html =~ "Thermostat"
    refute html =~ "Start disposable room"

    html =
      render_submit(element(view, "#run-thermal"), %{
        "experiment_id" => "thermal",
        "params" => %{"backend" => "binary"}
      })

    assert_patch(view, "/runs/run-1")
    run_view = view
    assert has_element?(run_view, "#wl-run-result", "22.000")
    refute html =~ "Tensor summary"
    assert has_element?(run_view, "a[href='/runs/run-1?view=data']", "Data")
    assert has_element?(run_view, "a[href='/runs/run-1?view=details']", "Run details")
    refute html =~ "Approve simulated Action"

    assert has_element?(run_view, "a[href='/runs/run-1?view=ask']", "Ask")
  end

  test "a smart-room run needs the separate exact approval form", %{conn: conn} do
    conn = get(conn, "/") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_click(element(view, "button[phx-click='start_room']"))

    html =
      render_submit(element(view, "#run-smart_room"), %{
        "experiment_id" => "smart_room",
        "params" => %{
          "power_budget" => "2000",
          "meter" => "on",
          "principal" => "operator",
          "ttl_ms" => "120000"
        }
      })

    assert_patch(view, "/runs/run-1")
    run_view = view
    assert html =~ "Review Action"
    html = render_click(element(run_view, "a[href='/runs/run-1?view=review']"))
    assert html =~ "Approve simulated Action"
    assert html =~ "Running the experiment did not dispatch it"
    assert html =~ "Proposal digest"

    html = render_submit(element(run_view, "form[phx-submit='approve']"))
    assert html =~ "dispatched"
    refute has_element?(run_view, "form[phx-submit='approve']")
    render_click(element(run_view, "a", "Return to result"))
    html = render_click(element(run_view, "a[href='/runs/run-1?view=details']"))
    assert html =~ "target read back"
  end

  test "analysis is explicit, scope-owned and cannot mutate or replay its run", %{conn: conn} do
    conn = get(conn, "/") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_click(element(view, "button[phx-click='start_room']"))
    assert render_hook(view, "inspect_run", %{}) =~ "unknown_run"

    render_submit(element(view, "#run-window_anomaly"), %{
      "experiment_id" => "window_anomaly",
      "params" => %{"backend" => "binary"}
    })

    assert_patch(view, "/runs/run-1")
    run_view = view
    render_click(element(run_view, "a[href='/runs/run-1?view=analysis']"))
    refute has_element?(run_view, "#run-insights")
    before = Map.fetch!(evidence_report(conn), "runs")

    html = render_submit(element(run_view, "#run-analysis"), %{"mark" => "point"})
    assert html =~ "Explorer.PolarsBackend"
    assert html =~ "Source preview digest" and html =~ "Analysis query digest"
    assert_push_event(run_view, "wotex:analysis:run-1", %{message: message})
    assert has_element?(run_view, "#run-insights p", message)
    assert html =~ "Nonfinite" and html =~ "Observed"
    assert has_element?(run_view, "#analysis-mark option[value='point'][selected]")
    assert has_element?(run_view, "#analysis-deep-link")
    assert html =~ "Exact chart link"
    assert html =~ "analysis[mark]=point"
    render_change(element(run_view, "#theme-settings"), %{"theme" => "dark"})
    assert has_element?(run_view, "#run-insights")
    assert has_element?(run_view, "#analysis-mark option[value='point'][selected]")

    html = render_hook(run_view, "inspect_run", %{"instance_id" => "other"})
    assert html =~ "invalid_analysis_query"
    refute_push_event(run_view, "wotex:analysis:run-1", _, 0)

    html =
      render_submit(element(run_view, "#run-analysis"), %{"from" => "1000000", "mark" => "area"})

    assert html =~ "No points match this range. This is not a measured zero."

    assert_push_event(run_view, "wotex:analysis:run-1", %{
      message: "0 matching points. 0 preview rows."
    })

    exact =
      "/runs/run-1?" <>
        Query.encode(%{
          "analysis" => %{"from" => "", "mark" => "area", "series" => "", "to" => "1000000"}
        })

    assert {:ok, linked, linked_html} = live(recycle(conn), exact)
    assert linked_html =~ "Analysis query digest"
    refute_push_event(linked, "wotex:analysis:run-1", _, 0)
    assert has_element?(linked, "#analysis-mark option[value='area'][selected]")
    assert has_element?(linked, ~s(a[href$="#run-chart-0"]))

    assert {:ok, refused, refused_html} =
             live(recycle(conn), "/runs/run-1?analysis[mark]=caller")

    assert refused_html =~ "invalid_analysis_query"
    refute has_element?(refused, "#run-insights")

    after_runs = Map.fetch!(evidence_report(conn), "runs")

    assert after_runs == before
    {:ok, reloaded, _} = live(recycle(conn), "/runs/run-1")
    refute has_element?(reloaded, "#run-insights")

    other_conn =
      build_conn()
      |> get("/")
      |> track_session()

    {:ok, other, _} = live(recycle(other_conn), "/runs/run-1")
    refute has_element?(other, "#run-analysis")
    refute render_hook(other, "inspect_run", %{}) =~ "Explorer.PolarsBackend"
  end

  test "registration errors stay with the open form and omit rejected text", %{conn: conn} do
    conn = get(conn, "/things") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/things")
    render_click(element(view, "button[phx-click='start_room']"))
    render_click(element(view, "button[phx-click='import_thing']"))

    for {invalid, reason} <- [
          {"{unparsed-sentinel", "Check the JSON"},
          {String.duplicate("é", 8193), "16,384 UTF-8 bytes"}
        ] do
      html = render_submit(element(view, "#register-td"), %{"thing_description" => invalid})
      refute html =~ invalid
      assert has_element?(view, "#thing-description-error[role=alert]", reason)
      assert has_element?(view, "#thing-description[aria-invalid=true]")
      refute has_element?(view, "#register-td [role=status]", "Registered")
    end

    render_click(element(view, "#wl-thing-inspector-import .wl-panel-close"))
    render_click(element(view, "button[phx-click='import_thing']"))
    assert has_element?(view, "#register-td")
    refute has_element?(view, "#thing-description-error")
    refute has_element?(view, "#thing-description[aria-invalid]")
  end

  test "Things escape untrusted TD text and reports stay in the caller session", %{conn: conn} do
    conn = get(conn, "/things") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/things")
    render_click(element(view, "button[phx-click='start_room']"))

    source =
      Jason.encode!(%{
        "@context" => Wotex.td_context_1_1(),
        "id" => "urn:test:web",
        "title" => "<script>alert('x')</script>",
        "security" => ["nosec_sc"],
        "securityDefinitions" => %{"nosec_sc" => %{"scheme" => "nosec"}}
      })

    render_click(element(view, "button[phx-click='import_thing']"))

    html =
      render_submit(element(view, "form[phx-submit='register_td']"), %{
        "thing_description" => source
      })

    assert html =~ "&lt;script&gt;alert"
    refute html =~ "<script>alert('x')</script>"

    render_click(element(view, "[phx-click='inspect_thing'][phx-value-id='thing-thermostat']"))
    html = render_submit(element(view, "#read-thermostat-temperature"))

    assert has_element?(
             view,
             ".wl-thing-property[aria-label='temperature'] .wl-inspector-reading",
             "21.5"
           )

    assert html =~ "21.5"

    report = get(recycle(conn), "/evidence/report.json")
    assert json_response(report, 200)["session"] =~ "session-"

    assert get_resp_header(report, "content-disposition") ==
             [~s(attachment; filename="wotex-lab-evidence.json")]
  end

  test "canvas inspection opens the scoped drawer and rejects stale or forged selections", %{
    conn: conn
  } do
    conn = get(conn, "/things") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/things")
    render_click(element(view, "button[phx-click='start_room']"))
    envelope = canvas_event(view, "thing-thermostat")
    event = "wotex:island:#{envelope["instance_id"]}:event"

    refute has_element?(view, "aside[aria-label='Thing inspector']")
    render_hook(view, event, envelope)
    assert has_element?(view, "#read-thermostat-temperature")
    refute has_element?(view, "#read-meter-power")
    render_click(element(view, "button[aria-label='Close inspector']"))

    render_hook(view, event, envelope)
    refute has_element?(view, "aside[aria-label='Thing inspector']")

    current = canvas_event(view, "thing-meter")

    for invalid <- [
          put_in(current, ["payload", "id"], "other-session"),
          put_in(current, ["payload", "id"], %{"untrusted" => true}),
          put_in(current, ["payload", "extra"], true),
          Map.put(current, "component", "tabs"),
          Map.put(current, "instance_id", "other-session--connected-things")
        ] do
      render_hook(view, event, invalid)
      refute has_element?(view, "aside[aria-label='Thing inspector']")
    end

    other_conn =
      build_conn()
      |> get("/")
      |> track_session()

    {:ok, other, _} = live(recycle(other_conn), "/things")
    render_click(element(other, "button[phx-click='start_room']"))
    render_hook(other, event, current)
    refute has_element?(other, "aside[aria-label='Thing inspector']")

    render_hook(view, event, current)
    assert has_element?(view, "#read-meter-power")
    refute has_element?(view, "#read-thermostat-temperature")
    render_submit(element(view, "#read-meter-power"))
    assert has_element?(view, "aside strong", "2500.0")
  end

  test "generated tokens, host CSS and optional investigation state are explicit", %{conn: conn} do
    token_conn = get(conn, "/css/tokens.css")
    css = response(token_conn, 200)
    assert get_resp_header(token_conn, "content-type") |> hd() =~ "text/css"
    assert css =~ ".wotex-lab"
    assert css =~ "--wl-color-bg"

    host_css = File.read!(Application.app_dir(:wotex_lab_workbench, "priv/static/css/host.css"))
    assert host_css =~ "prefers-reduced-motion"
    assert host_css =~ "container: workbench-content / inline-size"
    assert host_css =~ "@container workbench-content (width < 600px)"
    assert host_css =~ "@container workbench-content (width < 840px)"
    assert host_css =~ "@container workbench-shell (width < 840px)"
    refute host_css =~ ~r/@media \(max-width:/
    assert host_css =~ ~r/\.wl-stack > \* \{\s*min-width: 0;/
    refute host_css =~ "gradient"

    conn = get(conn, "/evidence") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/evidence")
    render_click(element(view, "button[phx-click='start_room']"))
    html = render(view)
    assert html =~ "No investigation provider is configured"
    assert html =~ "not run"
  end

  test "trusted-local browser investigation is owner-bound and renders structured evidence", %{
    conn: conn
  } do
    start_beamlens_tree(fn ->
      %{digest: digest} =
        WotexLabWorkbench.Investigation.Skill.callbacks()["lab_run_summary"].("current")

      {:ok,
       [
         %{
           context: "Run <script>run-1</script>",
           observation: "Metric nx_duration_seconds increased (run summary #{digest}).",
           hypothesis: "Backend contention might explain the increase.",
           snapshots: [%{id: "snapshot-1"}]
         }
       ]}
    end)

    provider = Application.get_env(:wotex_lab_workbench, :beamlens_provider)
    Application.put_env(:wotex_lab_workbench, :beamlens_provider, :codex_then_ollama)
    on_exit(fn -> Application.put_env(:wotex_lab_workbench, :beamlens_provider, provider) end)

    conn = get(conn, "/") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_click(element(view, "button[phx-click='start_room']"))

    _ =
      render_submit(element(view, "#run-thermal"), %{
        "experiment_id" => "thermal",
        "params" => %{"backend" => "binary"}
      })

    assert_patch(view, "/runs/run-1")
    run_view = view
    html = render_click(element(run_view, "a[href='/runs/run-1?view=ask']"))
    assert html =~ "Trusted-local only"
    assert html =~ "Data leaves this host"
    assert has_element?(run_view, "#investigation-disclosure li", "node name, operating system")
    refute has_element?(run_view, "#investigation textarea[disabled]")

    _ = render_submit(element(run_view, "#investigation"), %{"prompt" => "Explain this run"})
    html = render_until(run_view, "Observed facts")
    assert html =~ "Observed facts"
    assert html =~ ~r/Metric nx_duration_seconds increased \(run summary \[\d+\]\)/
    assert html =~ "Backend contention might explain the increase."
    assert html =~ "BeamLens snapshot snapshot-1"
    assert html =~ "Recorded evidence sha256:"
    assert html =~ "&lt;script&gt;run-1&lt;/script&gt;"
    refute html =~ "<script>run-1</script>"
    refute has_element?(run_view, "form[phx-submit='approve']")

    assert_receive {:fake_investigation_context, %{available: true, summary: %{"id" => "run-1"}},
                    %{available: false}},
                   1_000
  end

  test "browser cancellation terminates the worker and clears its prompt context", %{conn: conn} do
    start_beamlens_tree(:block)
    conn = get(conn, "/") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_click(element(view, "button[phx-click='start_room']"))

    render_submit(element(view, "#run-thermal"), %{
      "experiment_id" => "thermal",
      "params" => %{"backend" => "binary"}
    })

    assert_patch(view, "/runs/run-1")
    run_view = view
    render_click(element(run_view, "a[href='/runs/run-1?view=ask']"))
    html = render_submit(element(run_view, "#investigation"), %{"prompt" => "Wait for me"})
    assert html =~ "Cancel investigation"
    assert_receive {:fake_investigation_started, worker, "Wait for me"}, 1_000

    _ = render_click(element(run_view, "button[phx-click='cancel_investigation']"))
    html = render_until(run_view, "context was cleared")
    assert html =~ "cancelled"
    assert html =~ "context was cleared"
    refute Process.alive?(worker)
  end

  test "session revocation terminates an active investigation", %{conn: conn} do
    start_beamlens_tree(:block)
    conn = get(conn, "/") |> track_session()
    token = get_session(conn, SessionToken.key())
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_click(element(view, "button[phx-click='start_room']"))

    render_submit(element(view, "#run-thermal"), %{
      "experiment_id" => "thermal",
      "params" => %{"backend" => "binary"}
    })

    assert_patch(view, "/runs/run-1")
    run_view = view
    render_click(element(run_view, "a[href='/runs/run-1?view=ask']"))
    _ = render_submit(element(run_view, "#investigation"), %{"prompt" => "Wait for me"})
    assert_receive {:fake_investigation_started, worker, "Wait for me"}, 1_000

    assert :ok = Sessions.revoke(token)
    html = render_until(run_view, "Session denied")
    assert html =~ "Session denied"
    refute has_element?(run_view, "[data-wotex-island='canvas']")
    refute Process.alive?(worker)
  end

  test "the component family renders semantic names and text alternatives" do
    html = render_component(&ComponentHarness.render/1, %{})
    assert html =~ "Run"
    assert html =~ ~s(aria-label="Open menu")
    assert html =~ "Run context"
    assert html =~ ~s(aria-describedby="name-help")
    assert html =~ ~s(role="tablist")
    assert html =~ ~s(role="alert")
    assert html =~ "sha256:abc"
    assert html =~ "unavailable"
    assert html =~ "Observed"
  end

  defp start_beamlens_tree(result) do
    saved_runner = Application.get_env(:wotex_lab_workbench, :beamlens_operator_runner)
    saved_owner = Application.get_env(:wotex_lab_workbench, :fake_investigation_owner)
    saved_result = Application.get_env(:wotex_lab_workbench, :fake_investigation_result)

    Application.put_env(
      :wotex_lab_workbench,
      :beamlens_operator_runner,
      WotexLabWorkbench.FakeInvestigationRunner
    )

    Application.put_env(:wotex_lab_workbench, :fake_investigation_owner, self())
    Application.put_env(:wotex_lab_workbench, :fake_investigation_result, result)

    on_exit(fn ->
      restore_env(:beamlens_operator_runner, saved_runner)
      restore_env(:fake_investigation_owner, saved_owner)
      restore_env(:fake_investigation_result, saved_result)
    end)

    start_supervised!(
      {ObservabilitySupervisor,
       history: [interval_ms: 60_000], beamlens: beamlens_options(@beamlens_registry)}
    )
  end

  defp beamlens_options(registry) do
    registry =
      put_in(
        registry,
        [:clients, Access.at(0), :options, :api_key],
        @beamlens_capability
      )

    %{capability: @beamlens_capability, registry: registry}
  end

  defp restore_env(key, nil), do: Application.delete_env(:wotex_lab_workbench, key)
  defp restore_env(key, value), do: Application.put_env(:wotex_lab_workbench, key, value)

  defp evidence_report(conn), do: json_response(get(recycle(conn), "/evidence/report.json"), 200)

  defp render_until(view, expected, attempts \\ 50)
  defp render_until(view, _, 0), do: render(view)

  defp render_until(view, expected, attempts) do
    html = render(view)

    if html =~ expected do
      html
    else
      Process.sleep(5)
      render_until(view, expected, attempts - 1)
    end
  end

  test "unknown and stale browser sessions render denial rather than replacement", %{conn: conn} do
    conn = init_test_session(conn, %{SessionToken.key() => "forged"})
    {:ok, _, html} = live(conn, "/experiments")
    assert html =~ "Session denied"
    assert html =~ "unknown_session"
    assert html =~ "New session"
  end

  test "window, metric, dataset and investigation controls remain separate and bounded", %{
    conn: conn
  } do
    conn = get(conn, "/") |> track_session()
    browser = recycle(conn)
    {:ok, view, _} = live(browser, "/experiments")

    assert has_element?(view, "#wl-sidebar[hidden]")
    render_click(element(view, "button[phx-click='toggle_sidebar']"))
    refute has_element?(view, "#wl-sidebar[hidden]")
    render_hook(view, "close_board_menu", %{})
    assert has_element?(view, "#wl-sidebar[hidden]")

    html = render_change(element(view, "#theme-settings"), %{"theme" => "dark"})
    assert html =~ ~s(data-theme="dark")

    html = render_hook(view, "run", %{})
    assert html =~ "invalid_parameters"
    assert html =~ "Start disposable room"

    render_click(element(view, "button[phx-click='start_room']"))

    html =
      render_submit(element(view, "#run-window_anomaly"), %{
        "experiment_id" => "window_anomaly",
        "params" => %{
          "seed" => "7",
          "count" => "32",
          "window_count" => "8",
          "threshold" => "1.5",
          "fill" => "18.0",
          "backend" => "binary"
        }
      })

    assert_patch(view, "/runs/run-1")
    assert html =~ "window_anomaly"
    assert html =~ "simulated temperature (Cel)"
    assert html =~ "Prediction"
    assert html =~ "Data table alternative"

    {:ok, metrics, html} = live(recycle(conn), "/metrics")
    assert html =~ "Session measurements"

    html =
      render_submit(element(metrics, "#metric-query"), %{
        "component" => "scenario",
        "operation" => "inference"
      })

    assert html =~ "Retained samples"
    assert html =~ "Bounded session metric samples"

    html =
      render_submit(element(metrics, "#metric-query"), %{
        "component" => "caller",
        "operation" => "inference"
      })

    assert html =~ "invalid_filter"
    render_click(element(metrics, "button[phx-click='export_dataset']"))

    {:ok, evidence, html} = live(recycle(conn), "/evidence")
    assert html =~ "Session report"

    html = render_submit(element(evidence, "#investigation"), %{"prompt" => "status?"})
    assert html =~ "No investigation provider is configured"

    report = evidence_report(conn)
    assert [%{"rows" => rows}] = report["datasets"]
    assert rows > 0 and Map.fetch!(hd(report["runs"]), "experiment") == "window_anomaly"
  end

  @tag :reference_formal
  test "the evidence page distinguishes model results from an unavailable engine", %{conn: conn} do
    conn = get(conn, "/evidence") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/evidence")
    render_click(element(view, "button[phx-click='start_room']"))

    check = fn variant ->
      render_submit(element(view, "#formal-verify"), %{
        "property" => "no_simultaneous_heat_cool",
        "variant" => variant
      })
    end

    safe = check.("safe")

    if System.get_env("WOTEX_LAB_MAUDE") do
      assert safe =~ "verified_in_model · model thermal_control_v1"
      assert check.("broken_both") =~ "counterexample · model thermal_control_v1"

      assert [
               %{"variant" => "safe", "status" => "verified_in_model", "counterexample" => nil},
               %{
                 "variant" => "broken_both",
                 "status" => "counterexample",
                 "counterexample" => [_ | _]
               }
             ] = evidence_report(conn)["formal"]
    else
      assert safe =~ "unsupported"
      refute safe =~ "verified_in_model"
      assert evidence_report(conn)["formal"] == []
    end
  end

  defp canvas_event(view, id) do
    [encoded] =
      view
      |> render()
      |> LazyHTML.from_fragment()
      |> LazyHTML.query("[data-wotex-island-component='canvas']")
      |> LazyHTML.attribute("data-wotex-island-snapshot")

    snapshot =
      encoded
      |> Base.url_decode64!(padding: false)
      |> Jason.decode!()

    %{
      "schema" => "wotex-lab-island-event/v1",
      "component" => "canvas",
      "instance_id" => snapshot["instance_id"],
      "client_revision" => snapshot["revision"],
      "event" => "inspect",
      "payload" => %{"id" => id}
    }
  end

  test "cancel, session reset, token overrides and hostile Host text have explicit outcomes", %{
    conn: conn
  } do
    conn = get(conn, "/") |> track_session()
    {:ok, view, _} = live(recycle(conn), "/experiments")
    render_click(element(view, "button[phx-click='start_room']"))

    render_submit(element(view, "#run-smart_room"), %{
      "experiment_id" => "smart_room",
      "params" => %{}
    })

    assert_patch(view, "/runs/run-1")
    run_view = view
    html = render_click(element(run_view, "button[phx-click='cancel']"))
    assert html =~ "cancelled"
    refute html =~ "Approve this simulated Action"

    reset = get(recycle(conn), "/session/new") |> track_session()
    assert redirected_to(reset) == "/"

    previous = Application.get_env(:wotex_lab_workbench, :token_overrides)

    on_exit(fn ->
      if previous do
        Application.put_env(:wotex_lab_workbench, :token_overrides, previous)
      else
        Application.delete_env(:wotex_lab_workbench, :token_overrides)
      end
    end)

    Application.put_env(:wotex_lab_workbench, :token_overrides, %{
      "semantic.color.accent" => "#123456",
      "semantic.color.canvas" => "red; color: transparent",
      "caller" => "#ffffff"
    })

    css = get(build_conn(), "/css/tokens.css") |> response(200)
    assert css =~ "--wotex-semantic-color-accent:#123456;"
    refute css =~ "transparent"
    refute css =~ "--wotex-caller"

    hostile = %{
      build_conn()
      | host: "safe.test",
        req_headers: [{"host", "example.test; script-src *"}]
    }

    hostile = ContentSecurityPolicy.call(hostile, ContentSecurityPolicy.init([]))

    [policy] = get_resp_header(hostile, "content-security-policy")
    refute policy =~ "example.test;"

    assert length(Components.modules()) == 15

    assert Enum.map(Shell.items(), &elem(&1, 0)) == [
             :workbench,
             :experiments,
             :metrics,
             :docs
           ]

    assert :ok = WotexLabWorkbench.Application.config_change([], [], [])
  end
end
