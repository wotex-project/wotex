defmodule WotexLabWorkbench.Chart.Scale do
  @moduledoc """
  Projects a chart domain onto a horizontal or vertical SVG axis.

  The origin is the pixel for the lowest value. A negative extent makes
  higher readings appear nearer the top of the plot.
  """

  @type tick :: %{value: number(), px: float()}
  @type bounds :: {number(), number()} | nil
  @type projector :: (number() -> float())

  # Binary64 has no fractional bits left at 2^52. Subtract integral
  # coordinates before converting their distance to floating point.
  @whole 4_503_599_627_370_496

  @doc "Returns a projector and ordered ticks for the admitted bounds, including the edges."
  @spec new(bounds(), number(), number(), pos_integer()) :: {projector(), [tick()]}
  def new(bounds, origin, extent, intervals) do
    {low, high} = domain(bounds)
    start = coordinate(low)
    span = coordinate(high) - start

    project =
      if abs(low) < @whole and abs(high) < @whole do
        fn value -> origin + (value - start) / span * extent end
      else
        fn value -> origin + (coordinate(value) - start) / span * extent end
      end

    ticks = ticks(low, high, span / intervals, intervals, project)
    {project, ticks}
  end

  defp domain(nil), do: {0, 1}

  defp domain({low, high}) when low == high do
    pad = max(abs(low) * 0.05, 1)
    {low - pad, high + pad}
  end

  defp domain(bounds), do: bounds

  defp coordinate(value) when is_float(value) and abs(value) >= @whole, do: trunc(value)
  defp coordinate(value), do: value

  defp ticks(low, high, step, intervals, project) do
    first = tick(edge(low), project)
    last = tick(edge(high), project)

    middle = for index <- 1..(intervals - 1)//1, do: tick(low + index * step, project)
    ticks = [first | middle] ++ [last]

    # Repeated values and rounded steps crowded against one edge cannot
    # describe an evenly divided axis. Keep the two original bounds.
    spacing = (last.px - first.px) / intervals
    if evenly_spaced?(ticks, spacing), do: ticks, else: [first, last]
  end

  # Preserve ordinary decimal tick formatting when conversion is lossless.
  defp edge(value) when value * 1.0 == value, do: value * 1.0
  defp edge(value), do: value

  defp tick(value, project), do: %{value: value, px: project.(value)}

  defp evenly_spaced?([a, b | rest], step)
       when a.value < b.value and a.px != b.px and abs(b.px - a.px - step) <= 0.5,
       do: evenly_spaced?([b | rest], step)

  defp evenly_spaced?([_], _), do: true
  defp evenly_spaced?(_, _), do: false
end
