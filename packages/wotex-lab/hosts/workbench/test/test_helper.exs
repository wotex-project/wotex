Code.require_file("../tools/documentation/browser_fixture_support.exs", __DIR__)
Code.require_file("../../../test/support/child_environment.ex", __DIR__)
Code.require_file("../../../test/support/modbus_simulator.ex", __DIR__)
Code.require_file("../../../test/support/http_server.ex", __DIR__)
Code.require_file("../../../test/support/mqtt_broker.ex", __DIR__)

Code.require_file("support/mixed_room/peers.exs", __DIR__)

# The CI job uses --only simulator, which overrides other exclusions. Keep
# the mixed room and the external collector on their own opt-in tags.
grafana? = System.get_env("WOTEX_LAB_GRAFANA") == "1"
e2e? = System.get_env("WOTEX_LAB_E2E") == "1"
simulators? = System.get_env("WOTEX_LAB_SIMULATORS") == "1"
chromium? = System.get_env("WOTEX_LAB_E2E_BROWSER") in [nil, "chromium"]
agent? = System.get_env("WOTEX_LAB_PROMETHEUS") not in [nil, ""]

excluded =
  for {tag, enabled?} <- [
        grafana: grafana?,
        greptime: System.get_env("WOTEX_LAB_GREPTIME") == "1",
        e2e: e2e?,
        simulator: simulators?,
        mixed_room: simulators? and chromium?,
        external_collector: agent?,
        collector_room: agent? and simulators?,
        collector_workbench: agent? and chromium? and e2e?,
        collector_dashboard: agent? and chromium? and grafana? and e2e?,
        documentation: System.get_env("WOTEX_LAB_DOCUMENTATION") == "1"
      ],
      not enabled?,
      do: {tag, true}

ExUnit.start(
  exclude: [
    {:workbench_archive, true},
    {:documentation_batch, true},
    {:documentation_coverage, true},
    {:documentation_publication, true}
    | excluded
  ]
)

if e2e? do
  {:ok, {_, port}} = WotexLabWorkbenchWeb.Endpoint.server_info(:http)
  Application.put_env(:phoenix_test, :base_url, "http://127.0.0.1:#{port}")
  {:ok, _} = PhoenixTest.Playwright.Supervisor.start_link()
end
