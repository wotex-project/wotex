defmodule WotexLabWorkbench.Test.BrowserAccessibility do
  @moduledoc false

  import ExUnit.Assertions

  import WotexLabWorkbench.Test.DocumentationBrowser, only: [command: 3]

  alias PlaywrightEx.Frame

  @version "4.13.0"

  @doc "Runs the local axe-core rules on the current document and labels any failing targets."
  @spec audit(PhoenixTest.Playwright.t(), term()) :: PhoenixTest.Playwright.t()
  def audit(conn, label) do
    PhoenixTest.Playwright.unwrap(conn, fn %{frame_id: frame} -> audit_frame(frame, label) end)
  end

  @doc "Audits an entire example inside a third-party catalogue manager."
  @spec audit_component(PhoenixTest.Playwright.t(), term(), String.t()) ::
          PhoenixTest.Playwright.t()
  def audit_component(conn, label, selector) do
    PhoenixTest.Playwright.unwrap(conn, fn %{frame_id: frame} ->
      encoded = JSON.encode!(selector)
      assert value(frame, "document.querySelectorAll(#{encoded}).length") == 1
      audit_frame(frame, label, "document.querySelector(#{encoded})")
    end)
  end

  defp audit_frame(frame, label, scope \\ "document") do
    unless value(frame, "window.axe?.version === '#{@version}'") do
      code = File.read!("node_modules/axe-core/axe.min.js")
      assert @version = value(frame, code <> "\n; window.axe.version")
    end

    violations =
      value(frame, """
      window.axe.run(#{scope}, {resultTypes: ["violations"]}).then(report =>
        report.violations.map(({id, nodes}) => [id, nodes.map(node => node.target)]))
      """)

    assert violations == [], inspect({label, violations})
  end

  @doc "Uses macOS WebKit's full keyboard navigation shortcut for controls and links."
  @spec navigation_key(String.t()) :: String.t()
  def navigation_key(key) when key in ["Tab", "Shift+Tab"] do
    case {:os.type(), browser()} do
      {{:unix, :darwin}, :webkit} -> "Alt+" <> key
      _ -> key
    end
  end

  def navigation_key(key), do: key

  @doc "Sets the scale at context creation when the browser has no DevTools override."
  @spec zoom_context() :: keyword()
  def zoom_context do
    case browser() do
      :chromium -> [service_workers: "block"]
      _ -> [service_workers: "block", device_scale_factor: 4.0]
    end
  end

  @doc "Checks the 320 by 225 CSS pixel viewport of a 1280 by 900 display at 400 percent."
  @spec assert_zoom(PhoenixTest.Playwright.t()) :: :ok
  def assert_zoom(conn), do: at_zoom(conn, fn -> :ok end)

  @doc "Keeps the 400 percent metrics active throughout a keyboard journey."
  @spec at_zoom(PhoenixTest.Playwright.t(), (-> term())) :: :ok
  def at_zoom(conn, journey) do
    if browser() == :chromium do
      %{session: %{guid: session}} =
        command(conn.context_id, "newCDPSession", %{page: %{guid: conn.page_id}})

      try do
        command(session, :send, %{
          method: "Emulation.setDeviceMetricsOverride",
          params: %{
            width: 320,
            height: 225,
            screenWidth: 1280,
            screenHeight: 900,
            deviceScaleFactor: 4,
            mobile: false
          }
        })

        assert_reflow(conn.frame_id)
        journey.()
        assert_reflow(conn.frame_id)
      after
        command(session, :send, %{method: "Emulation.clearDeviceMetricsOverride"})
        command(session, :detach, %{})
      end
    else
      [width, height] = value(conn.frame_id, "[innerWidth, innerHeight]")

      try do
        command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 225}})
        assert_reflow(conn.frame_id)
        journey.()
        assert_reflow(conn.frame_id)
      after
        command(conn.page_id, :set_viewport_size, %{viewport_size: %{width: width, height: height}})
      end
    end

    :ok
  end

  @doc "Checks both ends of a focused control, including clipping by its scrolling panel."
  @spec assert_focus_visible(PhoenixTest.Playwright.t()) :: PhoenixTest.Playwright.t()
  def assert_focus_visible(conn) do
    assert [_, _, _, _, true, true] =
             value(conn.frame_id, """
             (() => {
               const active = document.activeElement
               const {top, bottom, left, right} = active.getBoundingClientRect()
               const hit = y => active.contains(document.elementFromPoint((left + right) / 2, y))
               return [active.id, top, bottom, innerHeight, hit(top + 2), hit(bottom - 2)]
             })()
             """)

    conn
  end

  defp assert_reflow(frame) do
    assert value(frame, """
           [devicePixelRatio, innerWidth, innerHeight, document.documentElement.scrollWidth <= innerWidth]
           """) == [4, 320, 225, true]
  end

  defp browser, do: PhoenixTest.Playwright.Config.global()[:browser]

  @doc "Returns role and accessible name pairs in browser tree order under the selector."
  @spec snapshot(PlaywrightEx.guid(), String.t()) :: [{String.t(), String.t() | nil}]
  def snapshot(frame, selector) do
    assert {:ok, tree} =
             Frame.aria_snapshot_json(frame, selector: selector, timeout: 5_000)

    Enum.flat_map(tree, &roles/1)
  end

  defp roles(%{"role" => role} = node) do
    name = node["name"] || node["text"]
    [{role, name} | Enum.flat_map(Map.get(node, "children", []), &roles/1)]
  end

  defp roles(_), do: []

  defp value(frame, expression) do
    assert {:ok, result} = Frame.evaluate(frame, expression: expression, timeout: 15_000)
    result
  end
end
