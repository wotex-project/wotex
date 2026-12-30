defmodule WotexLabWorkbenchWeb.Components.ThingsView do
  @moduledoc """
  Renders the selected Thing with its Properties, readings and errors, or the form for
  adding a Thing Description.
  """

  use WotexLabWorkbenchWeb, :html

  alias Phoenix.LiveView.JS
  alias WotexLabWorkbench.{Canvas, ThingProperties, ThingReadings}

  attr(:things, :list, required: true)
  attr(:room, :any, required: true)
  attr(:readings, :map, required: true)

  attr(:selection, :any, default: nil)
  attr(:registration, :atom, default: nil)
  attr(:menu_open, :boolean, default: false)
  attr(:observations, :map, required: true)
  attr(:errors, :map, required: true)
  attr(:panel, :atom, required: true)
  attr(:search_return, :boolean, default: false)

  @doc "Renders the panel for the current canvas selection."
  @spec things_view(map()) :: Phoenix.LiveView.Rendered.t()
  def things_view(assigns) do
    selected = Enum.find(assigns.things, &(Canvas.id(&1) == assigns.selection))

    assigns =
      assigns
      |> assign(:selected, selected)
      |> assign(:properties, if(selected, do: ThingProperties.rows(selected), else: []))
      |> assign(
        :receipts,
        if(selected, do: property_receipts(selected, assigns.readings), else: [])
      )
      |> assign(
        :failures,
        if(selected, do: property_failures(selected, assigns.errors), else: [])
      )

    ~H"""
    <aside
      :if={@selected || @selection == "import"}
      id={"wl-thing-inspector-#{@selection}"}
      class="wl-thing-inspector"
      aria-label="Thing inspector"
      phx-mounted={JS.focus_first(to: "#wl-thing-inspector-#{@selection}")}
      phx-window-keydown={
        if !@menu_open,
          do:
            JS.push("close_thing")
            |> JS.focus(
              to:
                if(@selection == "import" || @search_return,
                  do: "#wl-board-toggle",
                  else: ".svelte-flow__node[data-id='#{@selection}']"
                )
            )
      }
      phx-key="Escape"
    >
      <header>
        <button
          :if={@search_return}
          type="button"
          class="wl-panel-close"
          phx-click="back_to_board_search"
          aria-label="Back to search"
        ><img class="wl-menu-icon" src="/icons/chevron-left.svg" alt="" width="14" height="14" /></button>
        <h2>
          {cond do
            @selected -> Canvas.title(@selected)
            @selection == "import" -> "Add Thing"
            true -> "Smart room"
          end}
        </h2>
        <button
          type="button"
          class="wl-panel-close"
          phx-click={
            JS.push("close_thing")
            |> JS.focus(
              to:
                if(@selection == "import" || @search_return,
                  do: "#wl-board-toggle",
                  else: ".svelte-flow__node[data-id='#{@selection}']"
                )
            )
          }
          data-canvas-close
          aria-label="Close inspector"
        ><img class="wl-menu-icon" src="/icons/x.svg" alt="" width="14" height="14" /></button>
      </header>
      <%= cond do %>
        <% @selection == "import" -> %>
          <button :if={is_nil(@room)} class="wl-button wl-button-primary" phx-click="start_room">Start room</button>
          <form
            :if={@room}
            id="register-td"
            phx-submit="register_td"
            phx-hook="WotexThingRegistration"
            class="wl-stack"
            phx-mounted={JS.focus(to: "#thing-description")}
          >
            <.field
              id="thing-description"
              name="thing_description"
              label="Thing Description JSON"
              type="textarea"
              maxlength="16384"
              rows="8"
              help="Inert Directory entry"
              error={registration_error(@registration)}
            />
            <button
              class="wl-button wl-button-secondary"
              type="submit"
              phx-disable-with="Registering…"
            >Register TD</button>
            <div role="status" aria-atomic="true">
              <h3 :if={@registration == :registered} id="registration-result" tabindex="-1">
                Registered in this room's Directory. No transport is enabled.
              </h3>
            </div>
          </form>
        <% @selected -> %>
          <p :if={!@selected.consumable} class="wl-muted">Directory entry · not connected</p>
          <section :for={property <- @properties} class="wl-thing-property" aria-label={property.name}>
            <% reading = ThingReadings.get(@readings, @selected.key, property.name) %>
            <% watching = Map.has_key?(@observations, @selected.key <> "/" <> property.name) %>
            <% error = Map.get(@errors, {@selected.key, property.name}) %>
            <% error_id = "wl-property-error-#{@selected.key}-#{property.name}" %>
            <header>
              <h3>{property.name}</h3><span class="wl-muted">{if reading,
                do: ThingReadings.status(reading),
                else: "Not read"}</span>
            </header>
            <div class="wl-inspector-reading">
              <strong>{if reading, do: inspect(reading.value), else: "—"}</strong><span>{property.unit}</span>
            </div>
            <.history :if={@selected.stats[:samples] != nil} stats={@selected.stats} />
            <p :if={reading} class="wl-muted wl-receipt-time">
              <time datetime={reading.read_at} title={reading.read_at}>{ThingReadings.time(reading)}</time>
            </p>
            <div class="wl-actions">
              <form
                :if={property.readable}
                id={"read-#{@selected.key}-#{property.name}"}
                phx-submit="read"
                phx-hook="WotexPropertyRead"
              >
                <input type="hidden" name="thing" value={@selected.key} /><input
                  type="hidden"
                  name="property"
                  value={property.name}
                />
                <button
                  class="wl-button wl-button-secondary"
                  type="submit"
                  phx-disable-with="Reading…"
                  aria-describedby={if error, do: error_id}
                >Read {property.name}</button>
                <.form_notice id={"read-status-#{@selected.key}-#{property.name}"} />
              </form>
              <button
                :if={property.observable}
                class="wl-button wl-button-secondary"
                type="button"
                phx-click={if watching, do: "pause_observation", else: "observe"}
                phx-value-thing={@selected.key}
                phx-value-property={property.name}
                aria-describedby={if error, do: error_id}
              >
                {if watching,
                  do: if(@selected.stats[:samples], do: "Stop", else: "Pause"),
                  else: "Observe"}
              </button>
            </div>
            <%!-- A manual read already has a post-submit status. A second,
            assertive alert can move a screen reader out of the form. --%>
            <p
              :if={error}
              id={error_id}
              class="wl-error wl-help wl-property-error"
              role={if error.operation != "read" or not property.readable, do: "alert"}
            >
              {property_error_text(error)}
            </p>
          </section>
          <details
            id={"wl-thing-#{@selection}-#{@panel}-statistics"}
            class="wl-disclosure"
            open={@panel == :statistics}
            phx-mounted={JS.ignore_attributes("open")}
          >
            <summary>Statistics</summary>
            <dl class="wl-thing-stats">
              <dt>Requests</dt><dd>{@selected.stats.handler_calls}</dd>
              <dt>Rejected</dt><dd>{@selected.stats.rejected}</dd>
              <dt>Observers</dt><dd>{@selected.stats.subscriptions}</dd>
            </dl>
          </details>
          <details
            id={"wl-thing-#{@selection}-#{@panel}-sources"}
            class="wl-disclosure"
            open={@panel == :sources}
            phx-mounted={JS.ignore_attributes("open")}
          >
            <summary>Sources</summary>
            <dl>
              <dt>Thing ID</dt><dd>{@selected.id}</dd><dt>Transport</dt><dd>{@selected.transport}</dd>
            </dl>
            <dl :for={{property, reading} <- @receipts}>
              <dt>{property} receipt</dt><dd>
                <time datetime={reading.read_at}>{reading.read_at}</time>
              </dd>
            </dl>
            <dl :if={@failures != []} class="wl-property-errors">
              <%= for {property, error} <- @failures do %>
                <dt>{property} error</dt><dd><code>{error.code}</code></dd>
              <% end %>
            </dl>
            <pre class="wl-thing-source"><code>{Jason.encode!(@selected.document, pretty: true)}</code></pre>
          </details>
        <% true -> %>
          <p>Observe and propose</p><.link patch="/experiments?experiment=smart_room">Configure experiment</.link>
      <% end %>
    </aside>
    """
  end

  defp history(%{stats: %{samples: []}} = assigns) do
    ~H"""
    <p class="wl-muted">{if @stats.gap, do: "Gap · read again", else: "No samples"}</p>
    """
  end

  defp history(assigns) do
    samples = assigns.stats.samples
    {low, high} = Enum.min_max(Enum.map(samples, & &1.value))

    points =
      samples
      |> Enum.reverse()
      |> Enum.with_index(fn point, i ->
        {point, 4 + 232 * i / max(1, length(samples) - 1),
         44 - (point.value - low) * 40 / max(1, high - low)}
      end)

    assigns = assign(assigns, points: points, latest: hd(samples))

    ~H"""
    <figure class="wl-mixed-history">
      <svg
        viewBox="0 0 240 48"
        role="img"
        aria-label={"#{@latest.property} history, #{length(@points)} readings"}
      >
        <g :for={{sample, x, y} <- @points}>
          <line
            :if={sample.gap_before}
            x1={x}
            x2={x}
            y1="0"
            y2="48"
            stroke="currentColor"
            stroke-dasharray="2 2"
          />
          <circle
            cx={x}
            cy={y}
            r="2"
            fill={if sample.fresh, do: "currentColor", else: "none"}
            stroke="currentColor"
          >
            <title>{sample.sequence} · {sample.value} {sample.unit}</title>
          </circle>
        </g>
      </svg>
      <figcaption class="wl-muted">
        {if @latest.fresh, do: "Fresh", else: "Stale"} · sample {@latest.sequence}
        <span :if={@stats.gap}> · Gap · read again</span>
        <span :if={@stats.retired}> · Meter restarted · start a new room</span>
      </figcaption>
    </figure>
    """
  end

  defp property_receipts(thing, readings) do
    for property <- ThingProperties.rows(thing),
        reading <- [ThingReadings.get(readings, thing.key, property.name)],
        not is_nil(reading),
        do: {property.name, reading}
  end

  defp property_failures(thing, errors) do
    for property <- ThingProperties.rows(thing),
        error <- [Map.get(errors, {thing.key, property.name})],
        not is_nil(error),
        do: {property.name, error}
  end

  @doc "Describes a failed Property operation in a few words."
  @spec property_error_text(map()) :: String.t()
  def property_error_text(%{code: :invalid_property_reading}), do: "Invalid numeric reading"
  def property_error_text(%{operation: "read"}), do: "Read unavailable"
  def property_error_text(%{operation: "observe"}), do: "Observation unavailable"
  def property_error_text(_), do: "Operation unavailable"

  defp registration_error(:td_rejected),
    do: "Thing Description not registered. Check the JSON, required fields and Thing ID."

  defp registration_error(:td_too_large),
    do: "Use at most 16,384 UTF-8 bytes for the Thing Description."

  defp registration_error(_), do: nil
end
