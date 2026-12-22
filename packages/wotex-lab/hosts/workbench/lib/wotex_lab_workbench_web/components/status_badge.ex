defmodule WotexLabWorkbenchWeb.Components.StatusBadge do
  @moduledoc """
  Shows a status in a colour that fits.

  `kind_for/1` chooses the colour. An unknown status is grey. The text is always visible.
  """

  use Phoenix.Component

  @kinds ~w(neutral info success warning danger)a

  attr :status, :string, required: true, doc: "the visible status text"
  attr :kind, :atom, default: :neutral, values: @kinds

  @doc "Renders the badge."
  @spec status_badge(map()) :: Phoenix.LiveView.Rendered.t()
  def status_badge(assigns) do
    ~H"""
    <span class={["wl-badge", "wl-badge-#{@kind}"]}>{@status}</span>
    """
  end

  @doc "Maps common status words to a badge kind."
  @spec kind_for(term()) :: atom()
  def kind_for(status)
      when status in [:pass, :completed, :dispatched, :granted, :ok, "pass", "completed", "ok"],
      do: :success

  def kind_for(status) when status in [:fail, :failed, :error, :denied, "fail", "failed", "error"],
    do: :danger

  def kind_for(status)
      when status in [
             :awaiting_approval,
             :inconclusive,
             :timeout,
             :stale,
             "awaiting approval",
             "stale"
           ],
      do: :warning

  def kind_for(status) when status in [:running, :loading, "running", "loading"], do: :info
  def kind_for(_), do: :neutral
end
