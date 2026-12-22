defmodule WotexLabWorkbenchWeb.Components.Field do
  @moduledoc """
  A labelled field: text, number, list or text area.

  The label, help and error belong to the field for screen readers too. `required` and `maxlength` only
  help the user; the server must check the value again.
  """

  use Phoenix.Component

  attr :id, :string, required: true

  @doc "Keeps a live region mounted for a form's explicit, completed submissions."
  @spec form_notice(map()) :: Phoenix.LiveView.Rendered.t()
  def form_notice(assigns) do
    ~H"""
    <span id={@id} role="status" aria-atomic="true" class="wl-sr-only" phx-update="ignore"></span>
    """
  end

  attr :id, :string, required: true
  attr :name, :string, required: true
  attr :label, :string, required: true
  attr :type, :string, default: "text", values: ~w(text number select textarea)
  attr :value, :any, default: nil
  attr :options, :list, default: [], doc: "`{label, value}` pairs for a select"
  attr :help, :string, default: nil
  attr :error, :string, default: nil
  attr :rest, :global, include: ~w(min max step rows maxlength disabled required placeholder)

  @doc "Renders a labelled control."
  @spec field(map()) :: Phoenix.LiveView.Rendered.t()
  def field(assigns) do
    describedby =
      [assigns.help && "#{assigns.id}-help", assigns.error && "#{assigns.id}-error"]
      |> Enum.reject(&is_nil/1)
      |> Enum.join(" ")

    assigns = assign(assigns, :describedby, if(describedby != "", do: describedby))

    ~H"""
    <div class={["wl-field", @error && "wl-field-invalid"]}>
      <label for={@id}>{@label}</label>
      <%= case @type do %>
        <% "select" -> %>
          <select
            id={@id}
            name={@name}
            aria-describedby={@describedby}
            aria-invalid={@error && "true"}
            {@rest}
          >
            <option
              :for={{label, value} <- @options}
              value={value}
              selected={to_string(value) == to_string(@value)}
            >
              {label}
            </option>
          </select>
        <% "textarea" -> %>
          <textarea
            id={@id}
            name={@name}
            aria-describedby={@describedby}
            aria-invalid={@error && "true"}
            {@rest}
          >{@value}</textarea>
        <% type -> %>
          <input
            id={@id}
            name={@name}
            type={type}
            value={@value}
            aria-describedby={@describedby}
            aria-invalid={@error && "true"}
            {@rest}
          />
      <% end %>
      <p :if={@help} id={"#{@id}-help"} class="wl-help">{@help}</p>
      <p :if={@error} id={"#{@id}-error"} class="wl-error" role="alert">{@error}</p>
    </div>
    """
  end
end
