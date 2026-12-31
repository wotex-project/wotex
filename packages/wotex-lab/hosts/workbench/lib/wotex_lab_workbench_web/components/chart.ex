defmodule WotexLabWorkbenchWeb.Components.Chart do
  @moduledoc """
  Shows a chart as SVG, with a text and a table.

  `WotexLabWorkbench.Chart` calculates the positions. A missing value interrupts the line. The table
  has at most 100 points and says if there are more; the chart always has all of them. Each chart needs
  its own DOM ID.
  """

  use Phoenix.Component

  alias WotexLabWorkbench.{Chart, Preview}

  attr :id, :string, required: true
  attr :chart, :any, required: true
  attr :permalink, :string, default: nil
  attr :compact, :boolean, default: false

  @doc "Renders admitted chart geometry and the same points as an accessible table."
  @spec chart(map()) :: Phoenix.LiveView.Rendered.t()
  def chart(%{chart: %Chart{} = chart} = assigns) do
    box = if assigns.compact, do: [width: 360, height: 210], else: []
    geometry = Chart.for_display(chart, box)
    {xs, x_key} = labels(geometry.x_ticks, "X", 8)
    {ys, y_key} = labels(geometry.y_ticks, "Y", 7)
    assigns = assign(assigns, geometry: geometry, xs: xs, ys: ys, axis_key: x_key ++ y_key)

    ~H"""
    <figure id={@id} class={["wl-chart", @compact && "wl-chart-compact"]}>
      <figcaption id={"#{@id}-caption"}>{@chart.title}</figcaption>
      <a
        :if={@permalink}
        class="wl-chart-link"
        href={@permalink}
        aria-label="Exact chart link"
        title="Exact chart link"
      >
        <img
          :if={@compact}
          class="wl-menu-icon"
          src="/icons/arrow-up-right.svg"
          width="14"
          height="14"
          alt=""
        />
        <span class={@compact && "wl-sr-only"}>Exact chart link</span>
      </a>
      <p id={"#{@id}-description"} class={@compact && "wl-sr-only"}>
        {@chart.mark} chart. Horizontal axis: {@chart.x.title}; vertical axis: {@chart.y.title}.
        Missing values are gaps. The table below previews at most 100 points.
      </p>
      <svg
        class="wl-chart-svg"
        viewBox={"0 0 #{@geometry.width} #{@geometry.height}"}
        role="img"
        aria-labelledby={"#{@id}-caption"}
        aria-describedby={"#{@id}-description"}
      >
        <title>{@chart.title}</title>
        <desc>{@chart.x.title} against {@chart.y.title}; missing values break the series.</desc>
        <.axes geometry={@geometry} xs={@xs} ys={@ys} chart={@chart} />
        <.marks series={@geometry.series} mark={@chart.mark} />
      </svg>
      <dl :if={@axis_key != []} class="wl-facts" aria-label="Axis values">
        <div :for={{label, value} <- @axis_key}>
          <dt>{label}</dt>
          <dd>{value}</dd>
        </div>
      </dl>
      <.legend series={@geometry.series} compact={@compact} />
      <.table chart={@chart} compact={@compact} />
    </figure>
    """
  end

  attr :geometry, :map, required: true
  attr :chart, :any, required: true
  attr :xs, :list, required: true
  attr :ys, :list, required: true

  defp axes(assigns) do
    ~H"""
    <rect
      class="wl-chart-plot"
      x={@geometry.plot.x}
      y={@geometry.plot.y}
      width={@geometry.plot.width}
      height={@geometry.plot.height}
    />
    <g :for={{px, label} <- @xs} class="wl-chart-axis">
      <line
        x1={px}
        x2={px}
        y1={@geometry.plot.y}
        y2={@geometry.plot.y + @geometry.plot.height}
      />
      <text
        x={px}
        y={@geometry.height - 28}
        text-anchor={if align_end?(@geometry.plot, px, label), do: "end", else: "middle"}
        dx={align_end?(@geometry.plot, px, label) && "1em"}
      >
        {label}
      </text>
    </g>
    <g :for={{px, label} <- @ys} class="wl-chart-axis">
      <line
        x1={@geometry.plot.x}
        x2={@geometry.plot.x + @geometry.plot.width}
        y1={px}
        y2={px}
      />
      <text x={@geometry.plot.x - 8} y={px} text-anchor="end" dominant-baseline="middle">
        {label}
      </text>
    </g>
    <text
      class="wl-chart-axis-title"
      x={@geometry.width / 2}
      y={@geometry.height - 6}
      text-anchor="middle"
    >
      {@chart.x.title}
    </text>
    <text
      class="wl-chart-axis-title"
      transform={"translate(14 #{@geometry.height / 2}) rotate(-90)"}
      text-anchor="middle"
    >
      {@chart.y.title}
    </text>
    """
  end

  attr :series, :list, required: true
  attr :mark, :string, required: true

  defp marks(assigns) do
    ~H"""
    <g
      :for={{series, index} <- Enum.with_index(@series)}
      class={"wl-chart-series wl-series-#{rem(index, 8)}"}
    >
      <%= case @mark do %>
        <% "line" -> %>
          <polyline :for={points <- series.segments} points={points} />
          <polyline :for={points <- series.bridges} points={points} class="wl-chart-gap" />
          <circle :for={point <- series.points} cx={point.x} cy={point.y} r="2" />
        <% "point" -> %>
          <circle :for={point <- series.points} cx={point.x} cy={point.y} r="3" />
        <% "area" -> %>
          <polygon :for={points <- series.areas} points={points} />
      <% end %>
    </g>
    """
  end

  attr :series, :list, required: true
  attr :compact, :boolean, required: true

  defp legend(assigns) do
    ~H"""
    <details class="wl-chart-series-details" open={!@compact}>
      <summary :if={@compact}>Series ({length(@series)})</summary>
      <ul class="wl-chart-legend" aria-label="Series legend">
        <li :for={{series, index} <- Enum.with_index(@series)} class={"wl-series-#{index}"}>
          <span aria-hidden="true" class="wl-chart-swatch" />{series.name}: {series.gaps} missing
        </li>
      </ul>
    </details>
    """
  end

  attr :chart, :any, required: true
  attr :compact, :boolean, required: true

  defp table(%{chart: chart} = assigns) do
    {rows, _} =
      Enum.flat_map_reduce(chart.series, 100, fn
        _, 0 ->
          {:halt, 0}

        series, left ->
          rows = for {x, y} <- Enum.take(series.points, left), do: {series.name, x, y}
          {rows, left - length(rows)}
      end)

    assigns =
      assign(assigns, rows: rows, total: Enum.sum(Enum.map(chart.series, &length(&1.points))))

    ~H"""
    <details class="wl-chart-table">
      <summary aria-label={"Data table alternative (#{length(@rows)} of #{@total} points)"}>
        {if @compact,
          do: "Data · #{length(@rows)} / #{@total} points",
          else: "Data table alternative (#{length(@rows)} of #{@total} points)"}
      </summary>
      <p :if={@total > length(@rows)}>Preview truncated; the chart retains the admitted points.</p>
      <div class="wl-table-wrap">
        <table>
          <caption>{@chart.title} data</caption>
          <thead>
            <tr>
              <th scope="col">Series</th><th scope="col">{@chart.x.title}</th><th scope="col">
                {@chart.y.title}
              </th>
            </tr>
          </thead>
          <tbody>
            <tr :for={{name, x, y} <- @rows}>
              <td>{name}</td><td>{x}</td><td>
                {if is_nil(y), do: "missing", else: y}
              </td>
            </tr>
          </tbody>
        </table>
      </div>
    </details>
    """
  end

  defp align_end?(plot, px, label), do: px == plot.x + plot.width and byte_size(label) > 5

  defp labels(ticks, prefix, limit) do
    rounded = for tick <- ticks, do: {tick.px, rounded(tick.value)}

    if distinct?(rounded) and Enum.all?(rounded, fn {_, label} -> byte_size(label) <= limit end),
      do: {rounded, []},
      else: exact_labels(ticks, prefix, limit)
  end

  defp distinct?([{_, label}, {_, label} | _]), do: false
  defp distinct?([_ | rest]), do: distinct?(rest)
  defp distinct?([]), do: true

  defp rounded(value) when value != 0 and abs(value) < 0.0005, do: precise(value)
  defp rounded(value), do: Preview.format(value)

  # A long number would be clipped by the SVG. Give it a short key
  # and keep the full value in the wrapping list below the plot.
  defp exact_labels(ticks, prefix, limit) do
    {items, key} =
      ticks
      |> Enum.with_index(1)
      |> Enum.map_reduce([], fn {tick, i}, key ->
        label = precise(tick.value)

        if byte_size(label) > limit do
          id = prefix <> Integer.to_string(i)
          {{tick.px, id}, [{id, label} | key]}
        else
          {{tick.px, label}, key}
        end
      end)

    {items, Enum.reverse(key)}
  end

  defp precise(value) when trunc(value) == value, do: Integer.to_string(trunc(value))
  defp precise(value), do: Float.to_string(value)
end
