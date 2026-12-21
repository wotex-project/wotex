defmodule WotexLabWorkbenchWeb.E2E.ArchiveJourneysTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.{BrowserContext, Frame, Route}

  @moduletag :e2e
  @moduletag :workbench_archive
  @moduletag browser_context_opts: [service_workers: "block"]
  @moduletag timeout: 90_000
  @canvas "[data-wotex-island=canvas]"

  setup %{conn: conn} = context do
    port = System.fetch_env!("WOTEX_LAB_ARCHIVE_PORT") |> String.to_integer()
    assert port in 1..65_535
    origin = "http://127.0.0.1:#{port}"
    fallback = Map.get(context, :fallback, false)
    blocked = lazy_chunks()
    owner = self()

    {:ok, _} =
      BrowserContext.route(
        conn.context_id,
        "**/*",
        fn route, request ->
          uri = URI.parse(request.url)

          cond do
            uri.scheme != "http" or uri.host != "127.0.0.1" or uri.port != port ->
              send(owner, :outside_archive)
              Route.abort(route, error_code: "blockedbyclient")

            fallback and MapSet.member?(blocked, uri.path) ->
              send(owner, {:blocked, uri.path})
              Route.abort(route, error_code: "blockedbyclient")

            true ->
              Route.continue(route)
          end
        end,
        timeout: 5_000
      )

    %{origin: origin}
  end

  test "the extracted Workbench runs all experiments with local islands", context do
    journey(context, :mounted)
  end

  @tag fallback: true
  test "the extracted Workbench retains server operations when island chunks fail", context do
    journey(context, :fallback)
  end

  defp journey(%{conn: conn, origin: origin}, mode) do
    conn =
      conn
      |> open(origin, "/")
      |> click_button("Start room")
      |> refute_has(".wl-things-empty")
      |> open(origin, "/experiments")
      |> click_button("#run-thermal", "Run experiment", exact: true)
      |> assert_has("#wl-run-panel-run-1 #wl-run-result")
      |> open(origin, "/experiments?experiment=window_anomaly")
      |> click_button("#run-window_anomaly", "Run experiment", exact: true)
      |> assert_has("#wl-run-panel-run-2 #wl-run-result")
      |> open(origin, "/experiments?experiment=smart_room")
      |> click_button("#run-smart_room", "Run experiment", exact: true)
      |> assert_has("#wl-run-panel-run-3")
      |> click_link("Review Action")
      |> assert_has("#approve-run-3 button[type=submit]:enabled")
      |> click_button("Cancel run")
      |> refute_has("#approve-run-3")

    conn
    |> open(origin, "/metrics")
    |> click("details > summary", "Session measurements")
    |> select("#history-range", "Range", option: "5m")
    |> click_button("Load history")
    |> assert_has("#history-chart-nx_duration_seconds .wl-chart-svg")
    |> open(origin, "/runs/run-1?view=ask")
    |> assert_has("#investigation-prompt[disabled]")
    |> assert_has("#investigation button[type=submit][disabled]")
    |> assert_has("#investigation", text: "No investigation provider is configured.")
    |> open(origin, "/")
    |> canvas(mode)
    |> click_button("Board menu")
    |> click_link("Docs")
    |> assert_has("a", text: "Return to workbench")
    |> click_link("Return to workbench")
    |> canvas(mode)
    |> inspect_thermostat(mode)
    |> assert_has(".wl-thing-inspector h2", text: "Thermostat")
    |> click_button("#read-thermostat-temperature", "Read temperature")
    |> assert_has("section[aria-label=temperature] time")
    |> open(origin, "/evidence")
    |> assert_has("#evidence-runs", text: "run-3")
    |> click_link("Export session report")
    |> assert_download(&verify_report/1)

    if mode == :fallback, do: assert_received({:blocked, "/assets/island-canvas-" <> _})
    refute_received :outside_archive
    Mix.shell().info("WORKBENCH_JOURNEY #{mode}")
  end

  # Vite also names the shared LiveSocket hook "island-*". Preserve the
  # shell's static graph and block every lazy component and private import.
  defp lazy_chunks do
    manifest =
      System.fetch_env!("WOTEX_LAB_ARCHIVE_MANIFEST")
      |> File.read!()
      |> JSON.decode!()

    shell = imports(manifest, ["assets/app.ts"], MapSet.new())
    lazy = Enum.flat_map(shell, &Map.get(Map.fetch!(manifest, &1), "dynamicImports", []))

    assert Enum.sort(lazy) ==
             Enum.map(~w(canvas chart data-grid tabs), &"assets/islands/#{&1}/#{&1}.svelte")

    chunks = imports(manifest, lazy, shell)
    assert Enum.all?(lazy, &(&1 in chunks and &1 not in shell))

    chunks
    |> MapSet.difference(shell)
    |> MapSet.new(&("/" <> Map.fetch!(manifest, &1)["file"]))
  end

  defp imports(_, [], seen), do: seen

  defp imports(manifest, [name | rest], seen) do
    if name in seen do
      imports(manifest, rest, seen)
    else
      children = Map.get(Map.fetch!(manifest, name), "imports", [])
      imports(manifest, children ++ rest, MapSet.put(seen, name))
    end
  end

  defp inspect_thermostat(conn, :mounted) do
    conn
    |> click_button("Actions for Thermostat")
    |> click("[role=menuitem]", "Inspect")
  end

  defp inspect_thermostat(conn, :fallback) do
    click_button(conn, "[data-wotex-island-fallback]", "Thermostat")
  end

  defp verify_report(download) do
    assert download.name == "wotex-lab-evidence.json"
    runs = JSON.decode!(download.content)["runs"]
    assert Enum.sort(Enum.map(runs, & &1["id"])) == ~w(run-1 run-2 run-3)
    assert Enum.all?(runs, &match?("sha256:" <> _, &1["record_digest"]))
  end

  defp open(conn, origin, path) do
    conn = visit(conn, origin <> path)
    assert_has(conn, "[data-phx-main].phx-connected")

    assert {:ok, ^origin} =
             Frame.evaluate(conn.frame_id, expression: "location.origin", timeout: 5_000)

    conn
  end

  defp canvas(conn, :mounted) do
    refute_received {:blocked, _}
    assert_has(conn, @canvas <> "[data-wotex-island-state=mounted]")
  end

  defp canvas(conn, :fallback) do
    assert_has(conn, @canvas <> "[data-wotex-island-state=failed]")

    assert_has(conn, "[data-wotex-island-fallback] [aria-label='Connected Things']",
      text: "Thermostat"
    )

    refute_has(conn, ".svelte-flow__node")
  end
end
