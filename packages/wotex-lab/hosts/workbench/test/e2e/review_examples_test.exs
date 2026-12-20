defmodule WotexLabWorkbenchWeb.E2E.ReviewExamplesTest do
  @moduledoc false

  use PhoenixTest.Playwright.Case, async: false

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.Storybook.DesignContract
  alias WotexLabWorkbench.Test.{BrowserAccessibility, CatalogueLayout}

  @moduletag :e2e
  @moduletag browser_context_opts: [service_workers: "block"]
  @moduletag timeout: 120_000
  @examples ".wl-review-example"
  @static "/iframe.html?id=lab-tasks-action-review--states&viewMode=story"
  @widths [{599, 1}, {600, 2}, {839, 2}, {840, 3}]
  @round_trip Enum.reverse(@widths, [{320, 1} | @widths])

  setup_all {CatalogueLayout, :serve}
  setup {CatalogueLayout, :isolate}

  test "keyboard notes and disclosures stay local across both review catalogues", context do
    compare(context, :keys)
  end

  @tag browser_context_opts: [is_mobile: true, has_touch: true, service_workers: "block"]
  test "touch retains every review snapshot and selection with reduced motion", context do
    command(context.conn.page_id, :emulate_media, %{reduced_motion: "reduce"})
    compare(context, :touch)
  end

  test "all themes share readable controls after reflow to a 320 pixel viewport", ctx do
    command(ctx.conn.page_id, :set_viewport_size, %{viewport_size: %{width: 320, height: 900}})

    palettes =
      for theme <- ~w(light dark contrast system) do
        live = visit(ctx.conn, "/storybook/review?theme=#{theme}")
        assert_has(live, ".wl-review-examples[data-wotex-theme='#{theme}']")
        reference = palette(live, theme)

        static =
          ctx.conn
          |> visit("http://127.0.0.1:#{ctx.port}#{@static}")
          |> assert_has(@examples <> "[data-layout-profile]", count: 10)
          |> evaluate("document.documentElement.dataset.wotexTheme = '#{theme}'")

        assert palette(static, theme) == reference
        reference
      end

    assert length(Enum.uniq(Enum.take(palettes, 3))) == 3
    refute_received :external_request
  end

  defp palette(conn, theme) do
    assert_has(conn, @examples <> "[data-layout-profile=compact]", count: 10)
    BrowserAccessibility.audit_component(conn, theme, ".wl-review-examples")

    assert value(conn, """
           document.documentElement.scrollWidth <= innerWidth &&
           [...document.querySelectorAll("#{@examples} :is(summary, input)")].every(el => {
             const box = el.getBoundingClientRect()
             return box.left >= 0 && box.right <= innerWidth && box.height >= 44 && box.width >= 44
           })
           """)

    value(conn, """
    [...document.querySelectorAll("#{@examples}")].map(el => {
      const field = getComputedStyle(el.querySelector("input"))
      const surface = getComputedStyle(el)
      return [surface.backgroundColor, surface.color, field.backgroundColor, field.color, field.borderColor]
    })
    """)
  end

  defp compare(%{conn: conn, port: port}, mode) do
    assert {:ok, examples} = DesignContract.review_examples()
    assert length(examples) == 10

    results =
      for url <- ["/storybook/review", "http://127.0.0.1:#{port}#{@static}"] do
        conn = visit(conn, url)
        assert_has(conn, @examples <> "[data-layout-profile]", count: 10)

        if mode == :touch do
          assert value(
                   conn,
                   "matchMedia('(pointer: coarse) and (prefers-reduced-motion: reduce)').matches"
                 )
        end

        watch(conn)
        assert payloads(conn) == examples
        initial = semantics(conn, examples)
        BrowserAccessibility.audit_component(conn, url, ".wl-review-examples")
        edit(conn, examples, mode)
        expanded = semantics(conn, examples)
        assert expanded != initial

        for {width, columns} <- @round_trip do
          CatalogueLayout.resize(conn.frame_id, width, 10)
          assert payloads(conn) == examples
          assert local_state(conn) == expected(examples, columns)
          assert semantics(conn, examples) == expanded
          assert value(conn, "window.reviewCommands") == 0
        end

        {initial, expanded}
      end

    assert [live, static] = results
    assert live == static
    refute_received :external_request
  end

  defp watch(conn) do
    evaluate(conn, """
    (() => {
      window.reviewCommands = 0
      for (const name of ["phx:push", "submit"]) {
        document.addEventListener(name, () => window.reviewCommands++, true)
      }
    })()
    """)
  end

  defp edit(conn, rows, mode) do
    for %{"id" => id} <- rows do
      scope = selector(id)
      open(conn, scope <> " summary", mode)
      assert_has(conn, scope <> " details[open]")

      assert {:ok, _} =
               Frame.fill(conn.frame_id,
                 selector: scope <> " input",
                 value: id,
                 strict: true,
                 timeout: 5_000
               )
    end

    conn
    |> press("#review-unknown-note", "ControlOrMeta+a")
    |> press(":focus", "ArrowRight")
    |> press(":focus", "Shift+ArrowLeft")

    assert_has(conn, "#review-unknown-note:focus")
  end

  defp open(conn, target, :keys), do: press(conn, target, "Enter")

  defp open(conn, target, :touch),
    do: command(conn.frame_id, :tap, %{selector: target, strict: true, timeout: 5_000})

  defp semantics(conn, rows) do
    for %{"id" => id, "payload" => %{"snapshot" => snapshot}} <- rows do
      scope = selector(id)
      role = if snapshot["state"] in ~w(denied invalid), do: "alert", else: "status"
      assert_has(conn, scope <> " [role=#{role}]", text: snapshot["message"])
      tree = BrowserAccessibility.snapshot(conn.frame_id, scope)
      assert {"heading", snapshot["title"]} in tree
      assert {"textbox", "Local note"} in tree
      tree
    end
  end

  defp selector(id), do: "[data-fixture-id='#{id}']"

  defp payloads(conn) do
    value(conn, """
    JSON.stringify([...document.querySelectorAll("#{@examples}")].map(({dataset}) => ({
      id: dataset.fixtureId, digest: dataset.fixturePayloadDigest, payload: JSON.parse(dataset.storyPayload)
    })))
    """)
    |> JSON.decode!()
  end

  defp local_state(conn) do
    value(conn, """
    [...document.querySelectorAll("#{@examples}")].map(example => {
      const field = example.querySelector("input")
      const content = example.querySelector(".wl-review-content")
      const columns = getComputedStyle(content).gridTemplateColumns.split(" ").length
      const fits = content.scrollWidth <= content.clientWidth && example.scrollWidth <= example.clientWidth
      const selection = field === document.activeElement ? [field.dataset.wotexFocusKey, field.selectionStart, field.selectionEnd] : null
      return [field.value, example.querySelector("details").open, columns, fits, selection]
    })
    """)
  end

  defp expected(rows, columns) do
    for %{"id" => id} <- rows do
      selection = if id == "review-unknown", do: [id <> "-note", byte_size(id) - 1, byte_size(id)]
      [id, true, columns, true, selection]
    end
  end

  defp command(guid, method, params) do
    response = PlaywrightEx.send(%{guid: guid, method: method, params: params}, timeout: 5_000)
    refute Map.has_key?(response, :error), inspect(response)
  end

  defp value(conn, expression) do
    assert {:ok, result} = Frame.evaluate(conn.frame_id, expression: expression, timeout: 5_000)
    result
  end
end
