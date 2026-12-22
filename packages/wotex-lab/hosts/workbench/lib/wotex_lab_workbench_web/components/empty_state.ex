defmodule WotexLabWorkbenchWeb.Components.EmptyState do
  @moduledoc """
  Shows that there is nothing yet, or that something failed.

  You can add a button for the next step. An error is announced to screen readers. Pass only text that
  the user may see.
  """

  use Phoenix.Component

  attr(:title, :string, required: true)
  attr(:description, :string, default: nil)
  slot(:action, doc: "one next action")

  @doc "Renders an empty state."
  @spec empty_state(map()) :: Phoenix.LiveView.Rendered.t()
  def empty_state(assigns) do
    ~H"""
    <section class="wl-empty" aria-label={@title}>
      <span class="wl-state-mark" aria-hidden="true">
        <svg viewBox="0 0 48 48" focusable="false">
          <circle cx="24" cy="24" r="15" />
          <path d="M9 24h30M24 9c5 5 7.5 10 7.5 15S29 34 24 39c-5-5-7.5-10-7.5-15S19 14 24 9Z" />
        </svg>
      </span>
      <div class="wl-state-copy">
        <h2>{@title}</h2>
        <p :if={@description}>{@description}</p>
        <div :if={@action != []} class="wl-empty-action">{render_slot(@action)}</div>
      </div>
    </section>
    """
  end

  attr(:title, :string, required: true)
  attr(:code, :string, default: nil)
  attr(:message, :string, default: nil)
  slot(:action)

  @doc "Renders an error state; the code and message are plain text."
  @spec error_state(map()) :: Phoenix.LiveView.Rendered.t()
  def error_state(assigns) do
    ~H"""
    <section class="wl-error-state" role="alert">
      <span class="wl-state-mark wl-state-mark-error" aria-hidden="true">!</span>
      <div class="wl-state-copy">
        <h2>{@title}</h2>
        <p :if={@code}><code>{@code}</code></p>
        <p :if={@message}>{@message}</p>
        <div :if={@action != []} class="wl-empty-action">{render_slot(@action)}</div>
      </div>
    </section>
    """
  end
end
