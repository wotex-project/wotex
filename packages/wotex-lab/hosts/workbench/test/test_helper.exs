Code.require_file("../tools/documentation/browser_fixture_support.exs", __DIR__)
Code.require_file("../../../test/support/child_environment.ex", __DIR__)
Code.require_file("../../../test/support/modbus_simulator.ex", __DIR__)
Code.require_file("../../../test/support/http_server.ex", __DIR__)
Code.require_file("../../../test/support/mqtt_broker.ex", __DIR__)

Code.require_file("support/mixed_room/peers.exs", __DIR__)

grafana = if System.get_env("WOTEX_LAB_GRAFANA") == "1", do: [], else: [grafana: true]
greptime = if System.get_env("WOTEX_LAB_GREPTIME") == "1", do: [], else: [greptime: true]
e2e = if System.get_env("WOTEX_LAB_E2E") == "1", do: [], else: [e2e: true]

# The CI job uses --only simulator, which overrides other exclusions. Keep
# the mixed room and the external collector on their own opt-in tags.
simulators? = System.get_env("WOTEX_LAB_SIMULATORS") == "1"
chromium? = System.get_env("WOTEX_LAB_E2E_BROWSER") in [nil, "chromium"]
simulators = if simulators?, do: [], else: [simulator: true]
mixed = if simulators? and chromium?, do: [], else: [mixed_room: true]

collector =
  if simulators? and chromium? and System.get_env("WOTEX_LAB_PROMETHEUS"),
    do: [],
    else: [external_collector: true]

documentation =
  if System.get_env("WOTEX_LAB_DOCUMENTATION") == "1", do: [], else: [documentation: true]

ExUnit.start(
  exclude: [
    {:workbench_archive, true},
    {:documentation_batch, true},
    {:documentation_coverage, true},
    {:documentation_publication, true}
    | mixed ++ collector ++ grafana ++ greptime ++ e2e ++ simulators ++ documentation
  ]
)

if System.get_env("WOTEX_LAB_E2E") == "1" do
  {:ok, {_, port}} = WotexLabWorkbenchWeb.Endpoint.server_info(:http)
  Application.put_env(:phoenix_test, :base_url, "http://127.0.0.1:#{port}")
  {:ok, _} = PhoenixTest.Playwright.Supervisor.start_link()
end
