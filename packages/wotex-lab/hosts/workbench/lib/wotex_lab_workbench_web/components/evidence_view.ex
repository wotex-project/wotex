defmodule WotexLabWorkbenchWeb.Components.EvidenceView do
  @moduledoc """
  Renders the session report: runs, formal checks and the sources behind them.
  """

  use WotexLabWorkbenchWeb, :html

  import WotexLabWorkbenchWeb.Components.RunResult

  alias WotexLabWorkbench.{Experiments, Formal, Run}
  alias WotexLabWorkbenchWeb.Components.PromptComposer

  attr(:snapshot, :any, required: true)
  attr(:subject, :any, required: true)
  attr(:selected, :boolean, required: true)
  attr(:room, :any, required: true)
  attr(:answer, :any, required: true)
  attr(:investigation, :map, required: true)
  attr(:disclosure, :map, required: true)

  @doc "Renders the evidence collected in this session."
  @spec evidence_view(map()) :: Phoenix.LiveView.Rendered.t()
  def evidence_view(assigns) do
    properties = Enum.map(Formal.properties(), fn {id, text} -> {text, Atom.to_string(id)} end)
    variants = Enum.map(Formal.variants(), &{Atom.to_string(&1), Atom.to_string(&1)})

    snapshot =
      cond do
        not assigns.selected ->
          assigns.snapshot

        is_nil(assigns.subject) or is_nil(assigns.snapshot) ->
          nil

        true ->
          %{
            assigns.snapshot
            | runs: Enum.filter(assigns.snapshot.runs, &(&1.id == assigns.subject.id))
          }
      end

    assigns = assign(assigns, properties: properties, variants: variants, snapshot: snapshot)

    ~H"""
    <.error_state
      :if={@selected && is_nil(@subject)}
      title="Run unavailable"
      code="unknown_run"
      message="This run is not in the current session."
    />
    <button :if={is_nil(@room) && !@selected} class="wl-button wl-button-primary" phx-click="start_room">Start disposable room</button>
    <.empty_state
      :if={is_nil(@room) && !@selected}
      title="No evidence yet"
      description="Start a room; the report remains scoped to this signed session."
    />
    <.run_sources :if={@selected && @subject} run={@subject} />
    <div :if={@snapshot && !@selected} class="wl-stack">
      <h3 :if={@subject}>{Experiments.label(@subject.experiment)} · {@subject.id}</h3>
      <div class="wl-actions">
        <.evidence_link href="/evidence/report.json" label="Export session report" download={true} />
      </div>
      <.data_table id="evidence-runs" caption="Run evidence" rows={@snapshot.runs}>
        <:col :let={run} label="Run"><.link patch={"/runs/#{run.id}"}>{run.id}</.link></:col><:col
          :let={run}
          label="State"
        >
          {Run.state_text(run)}
        </:col><:col :let={run} label="Digest"><code>{run.record_digest || "missing"}</code></:col>
      </.data_table>
      <.data_table
        :if={@snapshot.datasets != []}
        id="evidence-datasets"
        caption="Frozen datasets"
        rows={@snapshot.datasets}
      >
        <:col :let={dataset} label="Dataset">{dataset.id}</:col>
        <:col :let={dataset} label="Rows">{dataset.rows}</:col>
        <:col :let={dataset} label="Digest"><code>{dataset.digest}</code></:col>
        <:col :let={dataset} label="Data">
          <a
            href={"/evidence/datasets/#{URI.encode(dataset.id)}"}
            download
            aria-label={"Download #{dataset.id}"}
          >Download</a>
        </:col>
      </.data_table>
      <.tensor_summary :if={@subject && @subject.tensor} summary={@subject.tensor} />
      <section class="wl-panel">
        <h2>Formal model evidence</h2><p>
          Results apply only to the pinned finite model and never authorize an Action.
        </p><form id="formal-verify" phx-submit="verify" class="wl-filter-bar">
          <.field
            id="formal-property"
            name="property"
            label="Property"
            type="select"
            value={elem(hd(@properties), 1)}
            options={@properties}
          /><.field
            id="formal-variant"
            name="variant"
            label="Model variant"
            type="select"
            value={elem(hd(@variants), 1)}
            options={@variants}
          /><button
            class="wl-button wl-button-secondary"
            type="submit"
            phx-disable-with="Verifying…"
          >Verify model</button>
        </form><p :if={@snapshot.formal == []} class="wl-muted">not run</p><ul>
          <li :for={result <- @snapshot.formal}>
            {result.status} · model {result.model.id} · depth {result.bounds.max_depth}
          </li>
        </ul>
      </section>
      <.prompt_composer
        disabled={@investigation.state != :idle or @snapshot.runs == []}
        running={@investigation.state == :running}
        reason={PromptComposer.reason(@investigation, @snapshot.runs != [])}
        value={@investigation.prompt}
        disclosure={@disclosure}
      /><.answer_block :if={@answer} answer={@answer} />
    </div>
    """
  end
end
