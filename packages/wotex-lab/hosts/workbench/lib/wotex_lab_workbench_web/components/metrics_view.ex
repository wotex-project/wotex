defmodule WotexLabWorkbenchWeb.Components.MetricsView do
  @moduledoc """
  Renders room measurements: current values, history and the filterable table.
  """

  use WotexLabWorkbenchWeb, :html

  import WotexLabWorkbenchWeb.Components.{HistoryPanels, MetricCatalogue}

  alias WotexLabWorkbenchWeb.Islands

  attr(:metrics, :any, required: true)
  attr(:room, :any, required: true)
  attr(:dashboard_panels, :list, required: true)
  attr(:history, :any, required: true)
  attr(:history_range, :string, required: true)
  attr(:session_id, :string, required: true)
  attr(:query, :list, required: true)
  attr(:island_revision, :integer, required: true)
  attr(:island_generation, :string, required: true)

  @doc "Renders the measurements of a room."
  @spec metrics_view(map()) :: Phoenix.LiveView.Rendered.t()
  def metrics_view(assigns) do
    latest = assigns.metrics && List.last(assigns.metrics.samples)
    {grid_columns, grid_rows} = metric_grid(assigns.metrics)

    assigns =
      assign(assigns, latest: latest, grid_columns: grid_columns, grid_rows: grid_rows)

    ~H"""
    <div :if={@room} class="wl-stack">
      <form
        id="metric-query"
        phx-submit="query_metrics"
        phx-hook="WotexMeasurement"
        class="wl-filter-bar"
      >
        <.field
          id="metric-component"
          name="component"
          label="Component"
          type="select"
          value={query_value(@query, :component)}
          options={
            [{"all", ""}] ++
              Enum.map(Wotex.Lab.Telemetry.components(), &{Atom.to_string(&1), Atom.to_string(&1)})
          }
        /><.field
          id="metric-operation"
          name="operation"
          label="Operation"
          type="select"
          value={query_value(@query, :operation)}
          options={
            [{"all", ""}] ++
              Enum.map(Wotex.Lab.Telemetry.operations(), &{Atom.to_string(&1), Atom.to_string(&1)})
          }
        /><button
          class="wl-button wl-button-secondary"
          type="submit"
          phx-disable-with="Refreshing…"
        >Refresh</button>
        <.form_notice id="metric-query-notice" />
      </form>
      <.empty_state
        :if={is_nil(@metrics)}
        title="No session measurements"
        description="Missing data is unavailable, never rendered as zero."
      />
      <div :if={@metrics} class="wl-metric-grid">
        <.metric_panel
          title="Retained samples"
          value={length(@metrics.samples)}
          unit="samples"
          status="available"
          note={"watermark #{@metrics.watermark}; overwritten #{@metrics.loss.overwritten}"}
        />
        <.metric_panel
          title="Freshness"
          value={@metrics.freshness_ms}
          unit="ms"
          status={if is_nil(@metrics.freshness_ms), do: "unavailable", else: "available"}
        />
        <.metric_panel
          title="Latest duration"
          value={@latest && @latest.duration_ms}
          unit="ms"
          status={if @latest, do: "available", else: "unavailable"}
        />
      </div>
      <.data_grid_island
        :if={@metrics}
        id={Islands.id(@session_id, "metric-samples")}
        label="Bounded session metric samples"
        columns={@grid_columns}
        rows={@grid_rows}
        revision={@island_revision}
        generation={@island_generation}
      >
        <:fallback>
          <.data_table
            id="metric-samples"
            caption="Bounded session metric samples"
            rows={@metrics.samples}
          >
            <:col :let={row} label="Sequence">{row.sequence}</:col><:col :let={row} label="Event">
              {row.component}.{row.operation}.{row.event}
            </:col><:col :let={row} label="Duration">
              {if is_nil(row.duration_ms), do: "not measured", else: "#{row.duration_ms} ms"}
            </:col><:col :let={row} label="Outcome">{row.outcome || "none"}</:col>
          </.data_table>
        </:fallback>
      </.data_grid_island>
      <form id="freeze-dataset" phx-submit="export_dataset" phx-hook="WotexMeasurement" class="wl-stack">
        <button
          class="wl-button wl-button-secondary"
          type="submit"
          phx-disable-with="Freezing…"
        >Freeze visible measurements as dataset</button>
        <.form_notice id="freeze-dataset-notice" />
      </form>
    </div>
    <.history_panels :if={@room} history={@history} range={@history_range} />
    <.metric_catalogue selected={@dashboard_panels} />
    """
  end

  @doc "Builds the columns and newest rows of the measurement table."
  @spec metric_grid(map() | nil) :: {[map()], [map()]}
  def metric_grid(nil), do: {[], []}

  def metric_grid(metrics) do
    columns = [
      %{"key" => "sequence", "label" => "Sequence"},
      %{"key" => "event", "label" => "Event"},
      %{"key" => "duration", "label" => "Duration"},
      %{"key" => "outcome", "label" => "Outcome"}
    ]

    rows =
      metrics.samples
      |> Enum.take(100)
      |> Enum.map(fn row ->
        %{
          "key" => "sample-#{row.sequence}",
          "values" => %{
            "sequence" => to_string(row.sequence),
            "event" => "#{row.component}.#{row.operation}.#{row.event}",
            "duration" =>
              if(is_nil(row.duration_ms), do: "not measured", else: "#{row.duration_ms} ms"),
            "outcome" => to_string(row.outcome || "none")
          }
        }
      end)

    {columns, rows}
  end

  defp query_value(query, key) do
    case Keyword.get(query, key) do
      nil -> ""
      value -> Atom.to_string(value)
    end
  end
end
