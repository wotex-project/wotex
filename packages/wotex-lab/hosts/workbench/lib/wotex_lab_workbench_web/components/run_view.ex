defmodule WotexLabWorkbenchWeb.Components.RunView do
  @moduledoc """
  Renders one run: its result, a chart, an analysis or its full details.
  """

  use WotexLabWorkbenchWeb, :html

  import WotexLabWorkbenchWeb.Components.{Insights, RunResult}

  alias Plug.Conn.Query
  alias WotexLabWorkbench.{Insights, Run, RunPin, RunPresentation}
  alias WotexLabWorkbenchWeb.Components.{PromptComposer, StatusBadge}

  attr(:run, :any, required: true)
  attr(:view, :atom, required: true)
  attr(:now, :integer, required: true)
  attr(:charts, :list, required: true)
  attr(:insights, :any, required: true)
  attr(:investigation, :map, required: true)
  attr(:disclosure, :map, required: true)
  attr(:answer, :any, required: true)
  attr(:session_id, :string, required: true)
  attr(:island_revision, :integer, required: true)

  @doc "Renders the part of a run chosen by `view`."
  @spec run_view(map()) :: Phoenix.LiveView.Rendered.t()
  def run_view(assigns) do
    assigns =
      assign(
        assigns,
        :chart_links,
        Enum.with_index(assigns.charts, fn _, index ->
          chart_path(assigns.run, assigns.insights, index)
        end)
      )

    ~H"""
    <.error_state
      :if={is_nil(@run)}
      title="Run unavailable"
      code="unknown_run"
      message="This run is not in the current session."
    />
    <div
      :if={@run}
      id={"wl-run-context-#{@run.id}-#{@view}"}
      class="wl-run-context"
    >
      <%= case @view do %>
        <% :result -> %>
          <.run_result
            run={@run}
            charts={@charts}
            chart_links={@chart_links}
            analysed={@insights != nil}
            query={RunPin.query(@insights)}
          />
        <% :data -> %>
          <.tensor_summary :if={@run.tensor} summary={@run.tensor} />
          <p :if={is_nil(@run.tensor)} class="wl-muted">No tensor was produced.</p>
        <% :analysis -> %>
          <.insights :if={@run.timeseries != []} run={@run} insights={@insights} />
          <p :if={@run.timeseries == []} class="wl-muted">No series to analyse.</p>
          <div :for={{chart, index} <- Enum.with_index(@charts)} class="wl-stack">
            <.chart
              id={"run-chart-#{index}"}
              chart={RunPresentation.display_chart(@run, chart)}
              permalink={Enum.at(@chart_links, index)}
              compact
            />
            <.run_pin_control run={@run} chart={chart} index={index} query={RunPin.query(@insights)} />
          </div>
        <% :details -> %>
          <.run_details run={@run} />
        <% :review -> %>
          <.action_approval
            :if={@run.status == :awaiting_approval}
            run={@run}
            remaining_ms={@run.decision["expires_at"] - @now}
          />
          <div :if={@run.status != :awaiting_approval} class="wl-stack">
            <.run_status run={@run} />
            <p>No pending Action.</p>
            <.link patch={RunPresentation.path(@run, :result)} class="wl-button wl-button-secondary">Return to result</.link>
          </div>
        <% :ask -> %>
          <.prompt_composer
            disabled={@investigation.state != :idle}
            running={@investigation.state == :running}
            reason={PromptComposer.reason(@investigation, true)}
            value={@investigation.prompt}
            disclosure={@disclosure}
            compact
          />
          <.answer_block :if={@answer} answer={@answer} compact />
      <% end %>
    </div>
    """
  end

  attr(:run, :any, required: true)

  defp run_details(assigns) do
    ~H"""
    <div class="wl-stack">
      <dl class="wl-meta-list">
        <dt>Run</dt><dd>{@run.id}</dd>
        <dt>State</dt><dd>{Run.state_text(@run)}</dd>
        <dt>Started</dt><dd>
          <time datetime={DateTime.to_iso8601(@run.started_at)}>{DateTime.to_iso8601(@run.started_at)}</time>
        </dd>
        <dt>Duration</dt><dd>{@run.duration_ms} ms</dd>
        <dt>Backend</dt><dd>{@run.backend}</dd>
        <dt>Source mode</dt><dd>{@run.source_mode}</dd>
        <dt>Cleanup</dt><dd>{@run.cleanup.status}</dd>
      </dl>
      <dl :if={@run.summary != []} class="wl-meta-list">
        <%= for {label, value} <- @run.summary do %>
          <dt>{label}</dt><dd>{value}</dd>
        <% end %>
      </dl>
      <details class="wl-disclosure">
        <summary>Parameters</summary>
        <dl class="wl-meta-list">
          <%= for {key, value} <- @run.params do %>
            <dt>{key}</dt><dd>{inspect(value)}</dd>
          <% end %>
        </dl>
      </details>
      <.data_table id="run-assertions" caption="Run assertions" rows={@run.assertions}>
        <:col :let={row} label="Assertion">{row.id}</:col>
        <:col :let={row} label="Status">
          <.status_badge status={Atom.to_string(row.status)} kind={StatusBadge.kind_for(row.status)} />
        </:col>
        <:col :let={row} label="Note">{row.note}</:col>
      </.data_table>
      <div class="wl-actions">
        <.link
          patch={"/evidence?" <> Query.encode(%{"run" => @run.id})}
          class="wl-button wl-button-secondary"
        >Sources</.link>
        <a href={RunPresentation.report_path(@run)} download class="wl-button wl-button-secondary">Export report</a>
      </div>
    </div>
    """
  end

  defp chart_path(run, nil, index), do: "/runs/#{URI.encode(run.id)}#run-chart-#{index}"

  defp chart_path(_, insights, index),
    do: Insights.path(insights) <> "#run-chart-#{index}"
end
