defmodule WotexLabWorkbenchWeb.Components.ExperimentsView do
  @moduledoc """
  Renders the experiment tabs, their parameter forms and the list of finished runs.

  Changing a parameter only updates the draft. An experiment runs when its form is
  submitted.
  """

  use WotexLabWorkbenchWeb, :html

  alias Phoenix.LiveView.JS
  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Experiments, Run}
  alias WotexLabWorkbenchWeb.Components.StatusBadge

  attr(:experiments, :list, required: true)
  attr(:link_error, :any, required: true)
  attr(:selected, :string, required: true)
  attr(:forms, :map, required: true)
  attr(:runs, :list, required: true)
  attr(:room, :any, required: true)

  @doc "Renders every experiment form, showing the selected one."
  @spec experiments_view(map()) :: Phoenix.LiveView.Rendered.t()
  def experiments_view(assigns) do
    ~H"""
    <.error_state
      :if={@link_error}
      title="Experiment unavailable"
      code={to_string(@link_error.code)}
      message="Choose an experiment below to review its parameters."
    />
    <nav
      class="wl-experiment-tabs"
      aria-label={
        if @link_error, do: "Experiment unavailable. Choose an experiment", else: "Choose experiment"
      }
    >
      <button
        :for={experiment <- @experiments}
        type="button"
        phx-click="select_experiment"
        phx-value-id={experiment.id}
        aria-pressed={to_string(is_nil(@link_error) and experiment.id == @selected)}
        aria-controls={if is_nil(@link_error), do: "experiment-#{experiment.id}"}
      >
        {Experiments.label(experiment.id)}
      </button>
    </nav>
    <button
      :if={is_nil(@room) and is_nil(@link_error)}
      class="wl-button wl-button-secondary"
      phx-click="start_room"
    >Start disposable room</button>
    <section
      :for={experiment <- @experiments}
      :if={is_nil(@link_error)}
      id={"experiment-#{experiment.id}"}
      aria-label={Experiments.label(experiment.id)}
      hidden={experiment.id != @selected}
    >
      <form
        id={"run-#{experiment.id}"}
        phx-change="edit_experiment"
        phx-submit="run"
        phx-hook="WotexExperimentRun"
        class="wl-stack wl-experiment-form"
      >
        <input type="hidden" name="experiment_id" value={experiment.id} />
        <.parameter_field
          :for={parameter <- experiment.parameters}
          experiment={experiment.id}
          parameter={parameter}
          state={Map.fetch!(@forms, experiment.id)}
        />
        <p class="wl-help" role="status" aria-atomic="true" tabindex="-1">
          Reconnect to run this experiment.
        </p>
        <fieldset class="wl-actions" aria-label="Experiment submission" disabled>
          <button
            class="wl-button wl-button-primary"
            type="submit"
            disabled={not is_nil(Map.fetch!(@forms, experiment.id).error)}
            phx-disable-with="Running…"
          >Run experiment</button>
        </fieldset>
      </form>
      <details
        id={"experiment-#{experiment.id}-sources"}
        class="wl-disclosure"
        phx-mounted={JS.ignore_attributes("open")}
      >
        <summary>Sources</summary>
        <p>{experiment.summary}</p>
        <dl class="wl-provenance">
          <div :for={{label, value} <- Enum.sort(experiment.provenance)}>
            <dt>{label}</dt><dd>{value}</dd>
          </div>
        </dl>
        <ul>
          <li :for={call <- experiment.public_calls}><code>{call}</code></li>
        </ul>
        <dl class="wl-meta-list">
          <%= for parameter <- experiment.parameters do %>
            <dt>{parameter.label}</dt><dd>{parameter.help}</dd>
          <% end %>
        </dl>
      </details>
    </section>
    <section :if={@runs != []} class="wl-section">
      <h3>Recent runs</h3>
      <.data_table id="recent-runs" caption="Recent experiment runs" rows={@runs}>
        <:col :let={run} label="Run"><.link patch={"/runs/#{run.id}"}>{run.id}</.link></:col>
        <:col :let={run} label="Experiment">{Experiments.label(run.experiment)}</:col>
        <:col :let={run} label="State">
          <.status_badge status={Run.state_text(run)} kind={StatusBadge.kind_for(run.status)} />
        </:col>
      </.data_table>
    </section>
    """
  end

  attr(:parameter, :map, required: true)
  attr(:experiment, :string, required: true)
  attr(:state, :map, required: true)

  defp parameter_field(assigns) do
    parameter = assigns.parameter
    value = Map.fetch!(assigns.state.values, parameter.name)
    options = Enum.map(parameter.options || [], fn {label, _} -> {label, label} end)

    options =
      if parameter.type == :select and not List.keymember?(options, value, 1),
        do: [{"Unsupported selection", value} | options],
        else: options

    assigns =
      assigns
      |> assign(
        :control_type,
        if(parameter.type == :select, do: "select", else: "number")
      )
      |> assign(:options, options)
      |> assign(:fixed, parameter.type == :select and length(options) == 1)
      |> assign(:value, value)
      |> assign(:error, parameter_error(assigns.state.error, parameter))
      |> assign(:step, parameter_step(parameter.type))

    ~H"""
    <div :if={@fixed} class="wl-config-fixed">
      <span class="wl-muted">{@parameter.label}</span><span>{@value}</span>
      <input
        type="hidden"
        id={"parameter-#{@experiment}-#{@parameter.name}"}
        name={"params[#{@parameter.name}]"}
        value={@value}
      />
    </div>
    <.field
      :if={!@fixed}
      id={"parameter-#{@experiment}-#{@parameter.name}"}
      name={"params[#{@parameter.name}]"}
      label={@parameter.label}
      type={@control_type}
      value={@value}
      options={@options}
      help={@parameter.help}
      error={@error}
      min={@parameter.min}
      max={@parameter.max}
      step={@step}
    />
    """
  end

  defp parameter_step(:integer), do: "1"
  defp parameter_step(:float), do: "any"
  defp parameter_step(:select), do: nil

  defp parameter_error(%Error{path: path}, parameter) do
    if path == "/" <> parameter.name do
      case parameter.type do
        :select -> "Choose one of: " <> Enum.map_join(parameter.options, ", ", &elem(&1, 0))
        :integer -> "Enter an integer from #{parameter.min} to #{parameter.max}."
        :float -> "Enter a number from #{parameter.min} to #{parameter.max}."
      end
    end
  end

  defp parameter_error(_, _), do: nil
end
