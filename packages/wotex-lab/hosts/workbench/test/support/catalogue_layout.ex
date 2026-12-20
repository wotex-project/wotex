defmodule WotexLabWorkbench.Test.CatalogueLayout do
  @moduledoc false

  import ExUnit.Assertions

  import ExUnit.Callbacks, only: [start_supervised!: 1]

  alias PlaywrightEx.{BrowserContext, Frame, Route}
  alias WotexLabWorkbench.Test.{DocumentationBrowser, StorybookServer}
  alias WotexLabWorkbenchWeb.Endpoint

  @profiles %{
    320 => "compact",
    599 => "compact",
    600 => "medium",
    839 => "medium",
    840 => "expanded"
  }

  @doc "Serves a separate local copy of the static catalogue."
  @spec serve(map()) :: %{port: pos_integer()}
  def serve(_) do
    directory = Path.expand("../../storybook-static", __DIR__)

    server =
      start_supervised!(
        {Bandit,
         plug: {StorybookServer, directory}, ip: {127, 0, 0, 1}, port: 0, startup_log: false}
      )

    {:ok, {_, port}} = ThousandIsland.listener_info(server)
    %{port: port}
  end

  @doc "Allows requests to the two catalogues only and sets a fixed viewport."
  @spec isolate(map()) :: :ok
  def isolate(%{conn: conn, port: port}) do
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

    DocumentationBrowser.command(conn.page_id, :set_viewport_size, %{
      viewport_size: %{width: 1440, height: 900}
    })

    :ok
  end

  @doc "Measures the task content box and checks each observed profile at a fixed viewport."
  @spec resize(PlaywrightEx.guid(), pos_integer(), pos_integer()) :: :ok
  def resize(frame, width, count \\ 3) do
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

    assert measured == List.duplicate([width, profile], count)
    :ok
  end
end
