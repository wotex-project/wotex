defmodule WotexLabWorkbenchWeb.Components.BoardMetrics do
  @moduledoc """
  Chooses between the room query builder, a pinned metric and a pinned run.
  The caller supplies the room's measurements and investigation controls.
  """

  use Phoenix.Component

  import WotexLabWorkbenchWeb.Components.{MetricComposer, RunPin, Workspace}

  alias Phoenix.LiveView.JS

  attr :menu_open, :boolean, required: true
  attr :search_return, :boolean, required: true
  attr :selected_pin, :any, required: true
  attr :pin, :any, required: true
  attr :room, :any, required: true
  attr :draft, :map, required: true
  attr :result, :any, required: true
  attr :open_builder, :boolean, required: true
  slot :prompt, required: true
  slot :measurements, required: true

  @doc "Shows one tool at a time and preserves the user's disclosure choices on updates."
  @spec board_metrics(map()) :: Phoenix.LiveView.Rendered.t()
  def board_metrics(assigns) do
    assigns = assign(assigns, :run_pin, match?(%{kind: :run}, assigns.pin))

    ~H"""
    <.tool_panel
      id="wl-metrics-panel"
      title={if @run_pin, do: "Pinned result", else: "Metrics"}
      menu_open={@menu_open}
      back_event={if @search_return, do: "back_to_board_search"}
      return_label="Back to search"
      restore_canvas_focus={not @search_return}
    >
      <%= cond do %>
        <% @run_pin -> %>
          <.run_pin pin={@pin} />
        <% @selected_pin -> %>
          <.metric_composer
            room={@room}
            draft={@draft}
            result={@result}
            pin={@pin}
            selected_pin={@selected_pin}
          />
        <% true -> %>
          <div class="wl-stack">{render_slot(@prompt)}</div>
          <details
            id="metric-query-builder"
            class="wl-disclosure"
            phx-mounted={JS.ignore_attributes("open")}
            open={@open_builder}
          >
            <summary>Build query</summary>
            <.metric_composer room={@room} draft={@draft} result={@result} pin={nil} selected_pin={nil} />
          </details>
          <details
            id="wl-session-measurements"
            class="wl-disclosure"
            phx-mounted={JS.ignore_attributes("open")}
          >
            <summary>Session measurements</summary>
            {render_slot(@measurements)}
          </details>
      <% end %>
    </.tool_panel>
    """
  end
end
