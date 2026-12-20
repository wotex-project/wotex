defmodule WotexLabWorkbench.Test.BrowserAccessibility do
  @moduledoc false

  import ExUnit.Assertions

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
