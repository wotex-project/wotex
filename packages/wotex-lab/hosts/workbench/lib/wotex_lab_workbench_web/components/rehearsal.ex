defmodule WotexLabWorkbenchWeb.Components.Rehearsal do
  @moduledoc """
  Native controls and a readable trace for one Workbench simulation.
  """

  use Phoenix.Component

  alias WotexLabWorkbench.Rehearsals

  attr(:session, :map, required: true)
  attr(:revision, :string, required: true)

  @doc "Change examples or start over."
  @spec choices(map()) :: Phoenix.LiveView.Rendered.t()
  def choices(assigns) do
    ~H"""
    <div class="wl-rehearsal-actions" role="group" aria-label="Examples">
      <.control
        :for={{id, name} <- Rehearsals.examples()}
        name={name}
        choice={"example-#{id}"}
        revision={@revision}
        pressed={to_string(@session.id == id)}
      />
      <.control name="Reset trace" choice="reset" revision={@revision} />
    </div>
    """
  end

  attr(:session, :map, required: true)
  attr(:revision, :string, required: true)

  @doc "Display simulated channels with their source, freshness and possible next readings."
  @spec readings(map()) :: Phoenix.LiveView.Rendered.t()
  def readings(assigns) do
    ~H"""
    <section
      :for={field <- @session.fields}
      id={"reading-#{field.id}"}
      class="wl-rehearsal-row"
      aria-labelledby={"label-#{field.id}"}
    >
      <div class="wl-card-heading">
        <h3 id={"label-#{field.id}"}>{field.name}</h3>
        <strong>{value(field, @session.snapshot.readings[field.id])}</strong>
      </div>
      <p class="wl-muted">
        {field.channel.source} · {age(@session.snapshot, field)}
      </p>
      <div class="wl-rehearsal-actions">
        <.control
          :for={{choice, name, _} <- field.samples}
          name={name}
          choice={choice}
          revision={@revision}
          disabled={!Map.has_key?(@session.choices, choice)}
        />
      </div>
    </section>
    """
  end

  attr(:session, :map, required: true)
  attr(:revision, :string, required: true)

  @doc "Announce the latest outcome and offer a decision only while a ticket is open."
  @spec decision(map()) :: Phoenix.LiveView.Rendered.t()
  def decision(assigns) do
    assigns =
      assign(assigns, state: assigns.session.snapshot, pending: assigns.session.snapshot.pending)

    ~H"""
    <section class="wl-card wl-rehearsal-status" aria-labelledby="outcome-title">
      <div class="wl-card-heading">
        <h2 id="outcome-title">Outcome</h2>
        <span>{@state.now_ms} ms</span>
      </div>
      <div id="rehearsal-outcome" role="status" aria-atomic="true" tabindex="-1">
        <p><strong>{outcome(List.last(@state.trace).outcome)}</strong></p>
        <p :if={@state.hold_until > @state.now_ms}>
          Manual hold for {@state.hold_until - @state.now_ms} more ms.
        </p>
        <p :if={@pending}>
          {instruction(@pending, @session.fields)} Time remaining {@pending.deadline_ms - @state.now_ms} ms.
        </p>
        <p :if={@session.full}>Trace full. Reset to continue.</p>
      </div>
      <div
        :if={match?(%{stage: :review}, @pending) and not @session.full}
        class="wl-rehearsal-actions"
        role="group"
        aria-label="Simulate a decision"
      >
        <.control
          :for={
            {choice, name} <- [
              {"accept", "Accept"},
              {"lose", "Lose reply"},
              {"refuse", "Refuse"},
              {"cancel", "Cancel"}
            ]
          }
          choice={choice}
          name={name}
          revision={@revision}
        />
      </div>
      <p class="wl-muted" id="clock-title">Advance simulated time</p>
      <div class="wl-rehearsal-actions" role="group" aria-labelledby="clock-title">
        <.control
          :for={{ms, label} <- [{1, "1 ms"}, {5000, "5 s"}, {10000, "10 s"}, {16000, "16 s"}]}
          choice={"advance-#{ms}"}
          name={label}
          disabled={@session.full}
          revision={@revision}
        />
      </div>
    </section>
    """
  end

  attr(:session, :map, required: true)
  attr(:revision, :string, required: true)

  @doc "Show shared source lifetimes, disconnection and replacement."
  @spec sources(map()) :: Phoenix.LiveView.Rendered.t()
  def sources(assigns) do
    ~H"""
    <details class="wl-card">
      <summary>Sources ({map_size(@session.snapshot.sources)})</summary>
      <section
        :for={{id, source} <- Enum.sort(@session.snapshot.sources)}
        class="wl-rehearsal-row"
        aria-label={id}
      >
        <p>{id} · generation {source.generation} · {if source.online, do: "online", else: "offline"}</p>
        <div class="wl-rehearsal-actions">
          <.control
            :for={{option, label} <- [{"disconnect", "Disconnect"}, {"replace", "Replace"}]}
            choice={"#{option}-#{id}"}
            name={"#{label} #{id}"}
            disabled={!Map.has_key?(@session.choices, "#{option}-#{id}")}
            revision={@revision}
          />
        </div>
      </section>
    </details>
    """
  end

  attr(:session, :map, required: true)

  @doc "Read the trace from the latest step back to the baseline."
  @spec history(map()) :: Phoenix.LiveView.Rendered.t()
  def history(assigns) do
    ~H"""
    <section class="wl-card" aria-labelledby="trace-title">
      <div class="wl-card-heading">
        <h2 id="trace-title">Trace</h2>
        <span>{length(@session.events)} / 128</span>
      </div>
      <ol reversed id="rehearsal-trace">
        <li
          :for={{entry, event} <- Enum.reverse(Enum.zip(@session.snapshot.trace, @session.events))}
          id={"step-#{entry.step}"}
        >
          <span class="wl-muted">{entry.at_ms} ms · {label(event)}</span>
          <div>{outcome(entry.outcome)}</div>
        </li>
      </ol>
    </section>
    """
  end

  attr(:name, :string, required: true)
  attr(:choice, :string, required: true)
  attr(:revision, :string, required: true)
  attr(:pressed, :string, default: nil)
  attr(:disabled, :boolean, default: false)

  defp control(assigns) do
    ~H"""
    <button
      type="button"
      class={["wl-button", @pressed == "true" && "wl-button-primary"]}
      id={"rehearse-#{@choice}"}
      phx-click="choose"
      phx-value-revision={@revision}
      phx-value-choice={@choice}
      aria-pressed={@pressed}
      disabled={@disabled}
    >
      {@name}
    </button>
    """
  end

  defp value(_, nil), do: "No reading"
  defp value(_, %{value: true}), do: "Yes"
  defp value(_, %{value: false}), do: "No"
  defp value(%{channel: %{domain: {_, _, _, unit}}}, reading), do: "#{reading.value} #{unit}"

  defp age(snapshot, field) do
    case snapshot.readings[field.id] do
      nil ->
        if snapshot.sources[field.channel.source].online, do: "waiting", else: "offline"

      reading ->
        resets = if reading.resets > 0, do: " · resets #{reading.resets}", else: ""

        "#{if reading.fresh, do: "fresh", else: "stale"} · #{snapshot.now_ms - reading.observed_ms} ms old#{resets}"
    end
  end

  defp instruction(pending, fields) do
    feedback = Enum.find(fields, &(&1.id == pending.feedback))
    name = String.downcase(feedback.name)

    if pending.stage == :review,
      do: "Set the #{name} to #{pending.desired}%?",
      else: "Advance time, then report the #{name} independently."
  end

  defp label({:sample, id, _, _, _, value}), do: "#{id} #{value}"
  defp label({:advance, ms}), do: "+#{ms} ms"
  defp label({:approve, n, _}), do: "Approve step #{n}"
  defp label({:cancel, n}), do: "Cancel step #{n}"
  defp label({action, id}), do: "#{action} #{id}"

  defp outcome(:accepted), do: "Reply accepted. Awaiting feedback."
  defp outcome(:unknown), do: "Reply lost. No retry."
  defp outcome(:review), do: "Ready for review"
  defp outcome(:observed), do: "Sample recorded"
  defp outcome(:baseline), do: "Baseline recorded"
  defp outcome(:advanced), do: "Clock advanced"
  defp outcome(:manual), do: "Manual control used"
  defp outcome(:held), do: "Manual hold active"
  defp outcome(:missing), do: "A source or fresh reading is missing"
  defp outcome(:blocked), do: "The condition was not met"
  defp outcome(:busy), do: "Still waiting for feedback"
  defp outcome(:already_set), do: "Already at the requested value"
  defp outcome(:matched), do: "Feedback matches the request"
  defp outcome(:mismatched), do: "Feedback differs from the request"
  defp outcome(:ignored), do: "No credit for this reading"
  defp outcome(:unconfirmed), do: "Attempt ended without confirmation"
  defp outcome(:invalidated), do: "Inputs changed. Review closed."
  defp outcome(:expired), do: "Review expired"
  defp outcome(other), do: String.capitalize(Atom.to_string(other))
end
