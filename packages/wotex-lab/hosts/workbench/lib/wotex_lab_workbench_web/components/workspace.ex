defmodule WotexLabWorkbenchWeb.Components.Workspace do
  @moduledoc """
  Lays out the workbench: the canvas of connected Things and the panel beside it.

  The canvas is a browser island. Its fallback lists the same Things and pins, so the
  page stays usable while the island loads or if it fails. Escape closes the panel and
  returns focus to the canvas, or to the board button when the canvas is not mounted.
  """

  use WotexLabWorkbenchWeb, :html

  alias Phoenix.LiveView.JS
  alias WotexLabWorkbench.{Board, Canvas}
  alias WotexLabWorkbenchWeb.Islands

  attr(:things, :list, required: true)
  attr(:runs, :list, required: true)
  attr(:readings, :map, required: true)
  attr(:selection, :string, default: nil)
  attr(:connections, :map, required: true)
  attr(:session_id, :string, required: true)
  attr(:island_revision, :integer, required: true)
  attr(:island_generation, :string, required: true)
  attr(:empty, :boolean, required: true)
  attr(:board, :map, required: true)
  attr(:active_pins, :any, required: true)

  @doc "Renders connected Things and pins, or an invitation to start a room."
  @spec canvas_view(map()) :: Phoenix.LiveView.Rendered.t()
  def canvas_view(assigns) do
    props =
      Canvas.props(
        assigns.things,
        assigns.runs,
        assigns.readings,
        assigns.selection,
        assigns.connections
      )
      |> Board.decorate(assigns.board, assigns.active_pins)

    assigns = assign(assigns, :props, props)

    ~H"""
    <Islands.canvas_island
      id={Islands.id(@session_id, "connected-things")}
      props={@props}
      revision={@island_revision}
      generation={@island_generation}
    >
      <:fallback>
        <ul aria-label="Connected Things">
          <li :for={node <- @props["nodes"]}>
            <button type="button" phx-click="inspect_thing" phx-value-id={node["id"]}>{node["title"]}</button>
            <span>{node["value"]} {node["unit"]} · {node["status"]}</span>
          </li>
        </ul>
        <ul :if={@props["pins"] != []} aria-label="Workbench pins">
          <li :for={pin <- @props["pins"]}>
            <button type="button" phx-click="inspect_thing" phx-value-id={pin["id"]}>{pin["title"]}</button>
            <span>{pin["state"]}</span>
          </li>
        </ul>
      </:fallback>
    </Islands.canvas_island>
    <div :if={@empty} class="wl-things-empty">
      <h2>Connect your room</h2>
      <button class="wl-button wl-button-primary" phx-click="start_room">Start room</button>
    </div>
    """
  end

  attr(:id, :string, required: true)
  attr(:title, :string, required: true)
  attr(:menu_open, :boolean, required: true)
  attr(:return_path, :string, default: "/")
  attr(:return_label, :string, default: "Back to experiment")
  attr(:back_event, :string, default: nil)
  attr(:restore_canvas_focus, :boolean, default: true)
  attr(:autofocus, :boolean, default: true)
  attr(:run_view, :atom, default: nil)
  slot(:inner_block, required: true)

  @doc "Renders one titled panel with its back and close controls."
  @spec tool_panel(map()) :: Phoenix.LiveView.Rendered.t()
  def tool_panel(assigns) do
    ~H"""
    <aside
      id={@id}
      class="wl-workbench-panel"
      data-run-view={@run_view}
      phx-hook={@run_view && "WotexRunFocus"}
      aria-labelledby={@id <> "-title"}
      phx-mounted={if @autofocus, do: JS.focus_first(to: "##{@id}")}
      phx-window-keydown={
        if !@menu_open,
          do:
            JS.patch("/")
            |> restore_canvas_focus(@restore_canvas_focus)
      }
      phx-key="Escape"
    >
      <header class="wl-workbench-panel-header">
        <button
          :if={@back_event}
          type="button"
          phx-click={@back_event}
          class="wl-panel-close"
          aria-label={@return_label}
        >
          <img class="wl-menu-icon" src="/icons/chevron-left.svg" alt="" width="14" height="14" />
        </button>
        <.link
          :if={is_nil(@back_event) && @return_path != "/"}
          patch={@return_path}
          class="wl-panel-close"
          aria-label={@return_label}
        >
          <img class="wl-menu-icon" src="/icons/chevron-left.svg" alt="" width="14" height="14" />
        </.link>
        <h2 id={@id <> "-title"}>{@title}</h2>
        <.link
          patch="/"
          class="wl-panel-close"
          data-canvas-close
          aria-label="Close panel"
          phx-click={restore_canvas_focus(%JS{}, @restore_canvas_focus)}
        ><img class="wl-menu-icon" src="/icons/x.svg" alt="" width="14" height="14" /></.link>
      </header>
      <div class="wl-workbench-panel-body">{render_slot(@inner_block)}</div>
    </aside>
    """
  end

  defp restore_canvas_focus(js, true) do
    js
    |> JS.focus(
      to:
        ".wl-shell-canvas:has([data-wotex-island='canvas']:not([data-wotex-island-state='mounted'])) #wl-board-toggle"
    )
    |> JS.dispatch("wotex:restore-canvas-focus",
      to: "[data-wotex-island='canvas'][data-wotex-island-state='mounted']"
    )
  end

  defp restore_canvas_focus(js, false), do: JS.focus(js, to: "#wl-board-toggle")
end
