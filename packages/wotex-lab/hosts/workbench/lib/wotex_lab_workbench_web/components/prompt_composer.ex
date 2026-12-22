defmodule WotexLabWorkbenchWeb.Components.PromptComposer do
  @moduledoc """
  The field for a question to the AI model.

  It sends `ask` or `cancel_investigation`. The LiveView checks the question again. The field is off
  unless the caller turns it on, and then shows the reason.

  With `disclosure`, it says before the question whether data leaves this computer, where it goes and
  what is sent.
  """

  use Phoenix.Component

  attr :value, :string, default: ""
  attr :disabled, :boolean, default: true
  attr :running, :boolean, default: false
  attr :reason, :string, default: "No investigation provider is configured."
  attr :disclosure, :map, default: nil
  attr :title, :string, default: "Ask about this run"
  attr :change_event, :string, default: nil
  attr :allow_draft, :boolean, default: false
  attr :compact, :boolean, default: false

  @doc "Renders the optional ask form and states why it is unavailable."
  @spec prompt_composer(map()) :: Phoenix.LiveView.Rendered.t()
  def prompt_composer(assigns) do
    ~H"""
    <section class={["wl-panel", @compact && "wl-prompt-compact"]} aria-labelledby="ask-title">
      <header class="wl-panel-header">
        <h2 id="ask-title">{@title}</h2>
      </header>
      <form id="investigation" phx-submit="ask" phx-change={@change_event} class="wl-stack">
        <label for="investigation-prompt">Question</label>
        <textarea
          id="investigation-prompt"
          name="prompt"
          maxlength="512"
          rows="3"
          disabled={@running or (@disabled and not @allow_draft)}
        >{@value}</textarea>
        <p class="wl-help">{@reason}</p>
        <details
          :if={@disclosure && @disclosure.available}
          id="investigation-disclosure"
          class="wl-stack"
          open={!@compact}
        >
          <summary>
            <strong>{if @disclosure.leaves_host,
              do: "Data leaves this host",
              else: "Data stays on this host"}</strong>
          </summary>
          <p>Destination: {Enum.join(@disclosure.destinations, "; ")}.</p>
          <p>Each request can include:</p>
          <ul>
            <li :for={item <- @disclosure.sent}>{item}</li>
          </ul>
          <p class="wl-help">{@disclosure.withheld}</p>
        </details>
        <div class="wl-actions">
          <button class="wl-button wl-button-secondary" type="submit" disabled={@disabled}>Ask</button>
          <button
            :if={@running}
            class="wl-button wl-button-secondary"
            type="button"
            phx-click="cancel_investigation"
          >
            Cancel investigation
          </button>
        </div>
      </form>
    </section>
    """
  end

  @doc "Explains why a question about a run can or cannot be asked now."
  @spec reason(map(), boolean()) :: String.t()
  def reason(%{state: :running}, _),
    do: "Read-only investigation running; leaving this view cancels its owner-bound worker."

  def reason(%{state: :idle}, true),
    do: "Trusted-local only; one bounded read-only investigation, with no Action capability."

  def reason(%{state: :idle}, false),
    do: "Run an experiment before asking about its evidence."

  def reason(%{state: :busy}, _),
    do: "Another trusted-local investigation is running; this host does not queue prompts."

  def reason(_, _),
    do: "No investigation provider is configured."
end
