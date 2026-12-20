defmodule WotexLabWorkbenchWeb.E2E.StorybookProfilesTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.{BrowserContext, Frame, Route}
  alias WotexLabWorkbench.Storybook.DesignContract
  alias WotexLabWorkbench.Test.{BrowserAccessibility, CatalogueLayout, StorybookServer}
  alias WotexLabWorkbenchWeb.Endpoint

  @moduletag :e2e
  @moduletag browser_context_opts: [service_workers: "block"]
  @moduletag timeout: 120_000
  @tasks [
    {"reporting-chart", "tbody tr:first-child .wl-island-chart-inspect", "Enter",
     ".wl-island-chart-inspect:focus"},
    {"data-grid", "[role=gridcell][tabindex='0']", "ArrowRight",
     "[role=gridcell][aria-colindex='2']:focus"},
    {"navigation-tabs", "[role=tab][aria-selected=true]", "ArrowRight",
     "[role=tab]:nth-child(2):focus[aria-selected=true]"}
  ]

  setup_all do
    directory = Path.expand("../../storybook-static", __DIR__)

    server =
      start_supervised!(
        {Bandit,
         plug: {StorybookServer, directory}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {_, port}} = ThousandIsland.listener_info(server)
    %{port: port}
  end

  setup %{conn: conn, port: port} do
    {:ok, {_, live}} = Endpoint.server_info(:http)
    owner = self()

    {:ok, _} =
      BrowserContext.route(
        conn.context_id,
        "**/*",
        fn route, request ->
          uri = URI.parse(request.url)

          if uri.host == "127.0.0.1" and uri.scheme == "http" and uri.port in [port, live] do
            Route.continue(route)
          else
            send(owner, :external_request)
            Route.abort(route, error_code: "blockedbyclient")
          end
        end,
        timeout: 5_000
      )

    response =
      PlaywrightEx.send(
        %{
          guid: conn.page_id,
          method: :set_viewport_size,
          params: %{viewport_size: %{width: 1440, height: 900}}
        },
        timeout: 5_000
      )

    refute Map.has_key?(response, :error), inspect(response)
    :ok
  end

  test "live and static examples retain identical seeded controls and local selection", ctx do
    check_profiles(ctx, :keys)
  end

  @tag browser_context_opts: [is_mobile: true, has_touch: true, service_workers: "block"]
  test "touch selection survives every task width with reduced motion on both surfaces", ctx do
    command(ctx.conn.page_id, :emulate_media, %{reduced_motion: "reduce"})
    check_profiles(ctx, :touch)
  end

  defp check_profiles(%{conn: conn, port: port}, mode) do
    frames =
      for {surface, url} <- [
            live: "/storybook/islands",
            static:
              "http://127.0.0.1:#{port}/iframe.html?id=lab-islands-task-examples--connected&viewMode=story"
          ] do
        conn = visit(conn, url)
        assert_has(conn, "[data-fixture-id] [data-wotex-connected=true]", count: 3)

        if mode == :touch do
          assert value(
                   conn,
                   "matchMedia('(pointer: coarse) and (prefers-reduced-motion: reduce)').matches"
                 )
        end

        watch_events(conn, surface)
        assert count(conn, surface) == 0

        for {id, source, key, focus} <- @tasks do
          task = fixture(id)
          scope = task <> " [data-wotex-connected=true]"
          {:ok, seed} = DesignContract.fixture(id)
          assert payload(conn, surface, task) == seed.payload
          initial = BrowserAccessibility.snapshot(conn.frame_id, scope)
          assert initial != []
          previous = count(conn, surface)

          select(conn, mode, id, scope, source, key)
          assert_has(conn, scope <> " " <> focus)

          events = count(conn, surface)
          assert events == previous + if(mode == :keys and id == "data-grid", do: 2, else: 1)
          selected = BrowserAccessibility.snapshot(conn.frame_id, scope)
          control = value(conn, "document.activeElement.dataset.wotexFocusKey")
          assert is_binary(control) and control != ""
          before = identity(conn, task)

          for width <- [599, 600, 839, 840, 839, 600, 599] do
            CatalogueLayout.resize(conn.frame_id, width)
            assert_has(conn, scope <> " " <> focus)
            assert identity(conn, task) == before
            assert value(conn, "document.activeElement.dataset.wotexFocusKey") == control
            assert BrowserAccessibility.snapshot(conn.frame_id, scope) == selected
            assert count(conn, surface) == events
          end

          {id, initial, selected, control, events}
        end
      end

    assert [live, static] = frames
    assert live == static
    refute_received :external_request
  end

  defp select(conn, :keys, _, scope, source, key), do: press(conn, scope <> " " <> source, key)

  defp select(conn, :touch, id, scope, source, _) do
    target =
      case id do
        "data-grid" -> "[data-wotex-grid-cell='0:1']"
        "navigation-tabs" -> "[role=tab]:nth-child(2)"
        "reporting-chart" -> source
      end

    command(conn.frame_id, :tap, %{selector: scope <> " " <> target, strict: true, timeout: 5000})
  end

  defp command(guid, method, params) do
    response = PlaywrightEx.send(%{guid: guid, method: method, params: params}, timeout: 5_000)
    refute Map.has_key?(response, :error), inspect(response)
  end

  defp watch_events(conn, :live) do
    evaluate(conn, """
    (() => {
      const send = WebSocket.prototype.send
      window.taskEvents = 0
      WebSocket.prototype.send = function(message) {
        if (typeof message === "string" && message.includes("wotex:island:") && message.includes(":event")) {
          window.taskEvents++
        }
        return send.call(this, message)
      }
    })()
    """)
  end

  defp watch_events(conn, :static), do: assert_has(conn, "[data-story-events='0']")

  defp count(conn, :live), do: value(conn, "window.taskEvents")

  defp count(conn, :static),
    do: value(conn, "Number(document.querySelector('[data-story-events]').dataset.storyEvents)")

  defp identity(conn, task) do
    value(conn, """
    (() => {
      const node = document.querySelector("#{task}")
      return node.dataset.storyPayload ?? node.querySelector("[data-wotex-island-snapshot]").dataset.wotexIslandSnapshot
    })()
    """)
  end

  defp payload(conn, :static, task) do
    JSON.decode!(identity(conn, task))
  end

  defp payload(conn, :live, task) do
    conn
    |> identity(task)
    |> Base.url_decode64!(padding: false)
    |> JSON.decode!()
    |> Map.fetch!("payload")
  end

  defp fixture(id), do: "[data-fixture-id='#{id}']"

  defp value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    result
  end
end
