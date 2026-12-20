defmodule WotexLabWorkbench.Test.CatalogueLayout do
  @moduledoc false

  import ExUnit.Assertions

  alias PlaywrightEx.Frame

  @profiles %{599 => "compact", 600 => "medium", 839 => "medium", 840 => "expanded"}

  @doc "Measures the task content box and checks each observed profile at a fixed viewport."
  @spec resize(PlaywrightEx.guid(), pos_integer()) :: :ok
  def resize(frame, width) do
    profile = Map.fetch!(@profiles, width)

    # Live examples have a padded frame. Its border box is wider than the
    # content rectangle delivered to the production profile observer.
    expression = """
    (async () => {
      const tasks = [...document.querySelectorAll("[data-fixture-id]")]
      for (const task of tasks) {
        task.style.width = "#{width}px"
        task.style.maxWidth = "none"
        task.style.boxSizing = "content-box"
      }
      // A touch viewport can still report the previous width after two frames.
      // Wait for each task's content box before checking the production labels.
      await new Promise(resolve => {
        const pending = new Set(tasks)
        const observer = new ResizeObserver(entries => {
          for (const entry of entries) {
            if (entry.contentRect.width === #{width}) pending.delete(entry.target)
          }
          if (pending.size === 0) {
            observer.disconnect()
            requestAnimationFrame(resolve)
          }
        })
        for (const task of tasks) observer.observe(task)
      })
      return [innerWidth, tasks.map(task => {
        const style = getComputedStyle(task)
        const padding = parseFloat(style.paddingLeft) + parseFloat(style.paddingRight)
        return [task.clientWidth - padding, task.dataset.layoutProfile]
      })]
    })()
    """

    assert {:ok, [1440, measured]} =
             Frame.evaluate(frame, expression: expression, timeout: 5_000)

    assert measured == List.duplicate([width, profile], 3)
    :ok
  end
end
