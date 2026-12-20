defmodule WotexLabWorkbench.Test.ReaderViewport do
  @moduledoc false

  import ExUnit.Assertions

  alias PlaywrightEx.Frame
  alias WotexLabWorkbench.Test.DocumentationBrowser

  @type t :: %{png: binary(), buttons: [list()]}

  @doc "Captures a publication page and the exact positions of its visible Copy buttons."
  @spec capture(PhoenixTest.Playwright.t()) :: t()
  def capture(conn) do
    png = DocumentationBrowser.viewport_png(conn)

    buttons =
      DocumentationBrowser.value(conn, """
      Array.from(document.querySelectorAll('[data-doc-copy]'), button => {
        const {left, top, width, height} = button.getBoundingClientRect()
        const style = getComputedStyle(button)
        return [left, top, width, height, style.borderRadius, style.borderColor,
                style.backgroundColor, devicePixelRatio]
      }).filter(([x, y, w, h]) =>
        w > 0 && h > 0 && x < innerWidth && y < innerHeight && x + w > 0 && y + h > 0)
      """)

    %{png: png, buttons: buttons}
  end

  @doc "Compares every pixel, allowing a rounding level only at identical Copy button corners."
  @spec assert_same(PhoenixTest.Playwright.t(), t(), t(), String.t()) :: :ok
  def assert_same(conn, left, right, label) do
    assert left.buttons == right.buttons, "Copy buttons differ at #{label}"

    if left.png != right.png do
      result = compare_pixels(conn, left, right)
      assert result == true, "Different pixels at #{label} (#{inspect(result)})"
    end

    :ok
  end

  # PlaywrightEx 0.15 writes the message length as a UTF-32 code point.
  # Keep each frame below 0xD800, including the protocol envelope. A page
  # navigation or a dropped part must fail the comparison.
  defp compare_pixels(conn, left, right) do
    key = "wotexReader" <> Base.encode16(:crypto.strong_rand_bytes(16))
    assert true == evaluate(conn, "key => Reflect.set(window, key, ['', ''])", key)

    try do
      upload(conn, key, 0, left.png)
      upload(conn, key, 1, right.png)
      evaluate(conn, compare(), [key, left.buttons])
    after
      assert true == evaluate(conn, "key => delete window[key]", key)
    end
  end

  defp upload(conn, key, index, png) do
    encoded = Base.encode64(png)

    for offset <- 0..(byte_size(encoded) - 1)//40_000 do
      size = min(40_000, byte_size(encoded) - offset)
      part = binary_part(encoded, offset, size)
      append = "([key, i, part]) => (window[key][i] += part).length"
      assert evaluate(conn, append, [key, index, part]) == offset + size
    end
  end

  defp evaluate(conn, expression, arg) do
    assert {:ok, result} =
             Frame.evaluate(conn.frame_id,
               expression: expression,
               is_function: true,
               arg: arg,
               timeout: 10_000
             )

    result
  end

  # Chromium can round a coverage blend up or down by one RGB level at an
  # antialiased edge. Keep alpha, the icon, straight edges and text exact.
  defp compare do
    """
    async ([key, buttons]) => {
      const [left, right] = window[key]
      async function pixels(data) {
        const bytes = Uint8Array.from(atob(data), c => c.charCodeAt(0))
        const image = await createImageBitmap(new Blob([bytes], {type: 'image/png'}))
        const {width, height} = image
        const ctx = new OffscreenCanvas(width, height).getContext('2d')
        ctx.drawImage(image, 0, 0)
        image.close()
        return ctx.getImageData(0, 0, width, height)
      }

      function corner(x, y) {
        return buttons.some(([left, top, w, h, radius, , , scale]) => {
          if (w !== 28 || h !== 28 || radius !== '4px' || scale !== 1) return false
          const dx = x - Math.round(left), dy = y - Math.round(top)
          return dx >= 0 && dx < w && dy >= 0 && dy < h &&
            (dx < 4 || dx >= w - 4) && (dy < 4 || dy >= h - 4)
        })
      }

      const a = await pixels(left), b = await pixels(right)
      if (a.width !== b.width || a.height !== b.height) return 'dimensions'
      for (let i = 0; i < a.data.length; i++) {
        const delta = Math.abs(a.data[i] - b.data[i])
        if (!delta) continue
        const pixel = Math.floor(i / 4)
        const x = pixel % a.width, y = Math.floor(pixel / a.width)
        if (delta > 1 || i % 4 === 3 || !corner(x, y)) return [x, y, i % 4, delta]
      }
      return true
    }
    """
  end
end
