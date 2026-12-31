defmodule WotexLabWorkbench.Chart do
  @moduledoc """
  Describes a chart and calculates its SVG.

  A chart can have lines, areas or points. `new/1` checks everything first and returns an error if it
  is wrong. A missing value leaves a gap. An area starts at zero.
  """

  alias Wotex.Lab.Error
  alias WotexLabWorkbench.Chart.{Admission, Scale}

  @type series :: %{name: String.t(), points: [{number(), number() | nil}]}
  @type t :: %__MODULE__{
          title: String.t(),
          mark: String.t(),
          x: %{field: String.t(), title: String.t()},
          y: %{field: String.t(), title: String.t()},
          series: [series()]
        }
  @enforce_keys [:title, :mark, :x, :y, :series]
  defstruct @enforce_keys

  @doc "Series and point ceilings."
  @spec limits() :: %{series: pos_integer(), points: pos_integer()}
  def limits, do: %{series: 8, points: 2_000}

  @doc "Builds an admitted chart from title, mark, x/y axes and named point series."
  @spec new(term()) :: {:ok, t()} | {:error, Error.t()}
  def new(opts) do
    with {:ok, fields} <- Admission.build(opts), do: {:ok, struct!(__MODULE__, fields)}
  end

  @doc "Projects series, gaps, axes and a zero area baseline into an SVG box."
  @spec geometry(t(), keyword()) :: map()
  def geometry(%__MODULE__{} = chart, opts \\ []) do
    layout(chart, opts, :all)
  end

  @doc "Computes the same axes and series with just the shapes used by the selected mark."
  @spec for_display(t(), keyword()) :: map()
  def for_display(%__MODULE__{} = chart, opts) do
    layout(chart, opts, chart.mark)
  end

  defp layout(chart, opts, mark) do
    width = Keyword.get(opts, :width, 640)
    height = Keyword.get(opts, :height, 280)
    pad = %{left: 64, right: 16, top: 16, bottom: 48}
    {x_bounds, y_bounds} = bounds(chart)
    inner_w = width - pad.left - pad.right
    inner_h = height - pad.top - pad.bottom
    {sx, x_ticks} = Scale.new(x_bounds, pad.left, inner_w, 5)
    {sy, y_ticks} = Scale.new(y_bounds, pad.top + inner_h, -inner_h, 4)

    baseline = if mark in [:all, "area"], do: coordinate(sy.(0))

    %{
      width: width,
      height: height,
      plot: %{x: pad.left, y: pad.top, width: inner_w, height: inner_h},
      x_ticks: x_ticks,
      y_ticks: y_ticks,
      series: Enum.map(chart.series, &project(&1, sx, sy, baseline, mark))
    }
  end

  defp bounds(chart) do
    baseline = if chart.mark == "area", do: {0, 0}

    Enum.reduce(chart.series, {nil, baseline}, fn series, bounds ->
      Enum.reduce(series.points, bounds, fn {x, y}, {xs, ys} ->
        {extend(xs, x), extend(ys, y)}
      end)
    end)
  end

  defp extend(bounds, nil), do: bounds
  defp extend(nil, n), do: {n, n}
  defp extend({low, high}, n) when n < low, do: {n, high}
  defp extend({low, high}, n) when n > high, do: {low, n}
  defp extend(bounds, _), do: bounds

  defp project(series, sx, sy, baseline, mark) do
    {points, gaps} = dots(series.points, sx, sy, mark)
    paths = if mark == "point", do: [], else: paths(series.points, sx, sy, baseline)

    %{
      name: series.name,
      segments: if(mark == "area", do: [], else: Enum.map(paths, & &1.line)),
      bridges: if(mark == "area", do: [], else: bridges(paths)),
      areas: if(baseline, do: Enum.map(paths, & &1.area), else: []),
      points: points,
      gaps: gaps
    }
  end

  defp dots(points, _, _, "area"), do: {[], Enum.count(points, &is_nil(elem(&1, 1)))}

  defp dots(points, sx, sy, _) do
    dots = for {x, y} <- points, is_number(y), do: %{x: sx.(x), y: sy.(y)}
    {dots, length(points) - length(dots)}
  end

  defp paths(points, sx, sy, baseline) do
    points
    |> Enum.chunk_by(&is_nil(elem(&1, 1)))
    |> Enum.flat_map(fn
      [{_, nil} | _] -> []
      run -> [path(run, sx, sy, baseline)]
    end)
  end

  defp path(run, sx, sy, baseline) do
    points = Enum.map(run, fn {x, y} -> coordinate(sx.(x)) <> "," <> coordinate(sy.(y)) end)
    line = Enum.join(points, " ")

    area =
      if baseline do
        left = coordinate(sx.(elem(hd(run), 0)))
        right = coordinate(sx.(elem(List.last(run), 0)))
        left <> "," <> baseline <> " " <> line <> " " <> right <> "," <> baseline
      end

    %{line: line, first: hd(points), last: List.last(points), area: area}
  end

  defp bridges([left, right | rest]) do
    [left.last <> " " <> right.first | bridges([right | rest])]
  end

  defp bridges(_), do: []

  defp coordinate(value), do: Float.to_string(Float.round(value, 1))
end
