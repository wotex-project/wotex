defmodule WotexLabWorkbench.ChartScaleTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Phoenix.LiveViewTest

  alias WotexLabWorkbench.Chart
  alias WotexLabWorkbenchWeb.Components.Chart, as: Component

  @sizes [[], [width: 360, height: 210]]
  @limit 9_007_199_254_740_992

  test "a floating-point endpoint and an adjacent integer stay on opposite edges" do
    for {low, high} <- [
          {@limit * 1.0, @limit + 1},
          {-@limit - 1, -@limit * 1.0},
          {trunc(1.0e100) - 1, 1.0e100}
        ],
        size <- @sizes,
        mark <- ~w(line point area) do
      chart = chart(mark, [{low, high}, {high, low}])
      %{series: [series], plot: plot} = geometry = Chart.geometry(chart, size)
      [first, last] = series.points

      assert first.x == plot.x
      assert last.x == plot.x + plot.width

      if mark != "area" do
        assert first.y == plot.y
        assert last.y == plot.y + plot.height
      end

      assert_axes(geometry)
      assert render(chart, size) =~ "Data table alternative"
    end
  end

  test "timestamp deltas are taken before rounding, including intermediate points" do
    epoch = 1_785_000_000_000_000_000

    for size <- @sizes, sign <- [-1, 1] do
      points = Enum.map([0.0, 60, 120, 256.0, 300], &{sign * (epoch + &1), &1})
      %{series: [series], plot: plot} = chart("line", points) |> Chart.geometry(size)

      for {{_, delta}, point} <- Enum.zip(points, series.points) do
        step = if sign == 1, do: delta, else: 300 - delta
        assert_in_delta point.x, plot.x + plot.width * step / 300, 1.0e-9
        assert_in_delta point.y, plot.y + plot.height * (1 - delta / 300), 1.0e-9
      end
    end
  end

  test "underflow and adjacent integers cannot duplicate or move ticks outside the plot" do
    for {low, high} <- [
          {0.0, 5.0e-324},
          {-5.0e-324, 0.0},
          {@limit, @limit + 1},
          {-@limit - 1, -@limit},
          {-1.0e80, 1.0},
          {1.0e-9, 2.0e-9}
        ],
        size <- @sizes do
      chart = chart("point", [{low, high}, {high, low}])
      geometry = Chart.geometry(chart, size)
      assert_axes(geometry)

      for ticks <- [geometry.x_ticks, geometry.y_ticks] do
        assert hd(ticks).value == low
        assert List.last(ticks).value == high
      end

      assert_labels(chart, size, geometry)
    end
  end

  test "small nonzero endpoints stay distinct from zero in both axis labels and the table" do
    for size <- @sizes do
      chart = chart("area", [{0.0, 0}, {5.0e-324, 5.0e-324}])
      html = render(chart, size)
      assert html =~ "<polygon"

      document = LazyHTML.from_fragment(html)
      assert LazyHTML.text(LazyHTML.query(document, "tbody")) =~ "5.0e-324"
      assert LazyHTML.text(LazyHTML.query(document, "svg")) =~ "5.0e-324"
    end
  end

  test "long labels retain exact axis values when the preview table is truncated" do
    epoch = 1_785_000_000_000_000_000
    later = epoch + 60
    points = [{epoch * 1.0, nil} | List.duplicate({epoch, 0}, 99)] ++ [{later, 1}]
    chart = chart("line", points)

    for size <- @sizes do
      document = LazyHTML.from_fragment(render(chart, size))
      refute LazyHTML.text(LazyHTML.query(document, "tbody")) =~ Integer.to_string(later)

      key = LazyHTML.query(document, "dl[aria-label='Axis values']")
      labels = Enum.map(LazyHTML.query(key, "dt"), &LazyHTML.text/1)
      values = Enum.map(LazyHTML.query(key, "dd"), &LazyHTML.text/1)
      assert values == [Integer.to_string(epoch), Integer.to_string(later)]

      ticks = LazyHTML.text(LazyHTML.query(document, ".wl-chart-axis text"))
      assert Enum.all?(labels, &String.contains?(ticks, &1))
    end
  end

  test "empty, missing, constant and negative area series keep an ordered domain" do
    for points <- [[], [{0, nil}], [{@limit, @limit}], [{1, -1.0e100}, {2, -1.0e100}]],
        size <- @sizes,
        mark <- ~w(line point area) do
      chart = chart(mark, points)
      geometry = Chart.geometry(chart, size)
      assert_axes(geometry)

      if mark == "area" do
        assert hd(geometry.y_ticks).value <= 0
        assert List.last(geometry.y_ticks).value >= 0
      end
    end
  end

  test "rounding a tiny tick interval cannot crowd labels against one end" do
    chart = chart("line", [{5.0e-324, 1}, {5.0e-323, 2}])

    for size <- @sizes do
      %{x_ticks: ticks, plot: plot} = Chart.geometry(chart, size)
      step = plot.width / (length(ticks) - 1)

      for [a, b] <- Enum.chunk_every(ticks, 2, 1, :discard) do
        assert_in_delta b.px - a.px, step, 0.5
      end
    end
  end

  test "the displayed shapes agree with full geometry across gaps at both sizes" do
    for {mark, shapes} <- [
          {"line", [:points, :segments, :bridges]},
          {"area", [:areas]},
          {"point", [:points]}
        ],
        size <- @sizes do
      chart = chart(mark, [{0, nil}, {1, -3}, {2, nil}, {3, nil}, {4, 2}, {5, 1}, {6, nil}])
      %{series: [all]} = full = Chart.geometry(chart, size)
      %{series: [shown]} = display = Chart.for_display(chart, size)

      assert Map.delete(full, :series) == Map.delete(display, :series)
      assert shown.name == all.name
      assert shown.gaps == 4

      for key <- [:points, :segments, :areas, :bridges] do
        assert all[key] != []
        assert shown[key] == if(key in shapes, do: all[key], else: [])
      end
    end
  end

  test "one table budget spans all series and the plot keeps every point" do
    series =
      for i <- 1..8 do
        %{name: "Reading #{i}", points: Enum.map(1..2_000, &{&1, i})}
      end

    assert {:ok, chart} = Chart.new(mark: "point", series: series)
    html = render(chart, [])
    assert html =~ "100 of 16000 points"
    assert length(Regex.scan(~r/<circle /, html)) == 16_000
    assert length(Regex.scan(~r/<tr>/, html)) == 101

    short = Enum.map(series, fn row -> %{row | points: Enum.take(row.points, 30)} end)
    assert {:ok, chart} = Chart.new(mark: "line", series: short)
    body = LazyHTML.from_fragment(render(chart, []))
    assert Enum.count(LazyHTML.query(body, "tbody tr")) == 100
    assert LazyHTML.text(LazyHTML.query(body, "tbody tr:last-child td:first-child")) == "Reading 4"
  end

  defp chart(mark, points) do
    {:ok, chart} = Chart.new(mark: mark, series: [%{name: "data", points: points}])
    chart
  end

  defp render(chart, size) do
    render_component(&Component.chart/1, id: "reading", chart: chart, compact: size != [])
  end

  defp assert_axes(%{x_ticks: xs, y_ticks: ys, plot: plot}) do
    for {ticks, origin, extent} <- [
          {xs, plot.x, plot.width},
          {ys, plot.y + plot.height, -plot.height}
        ] do
      assert length(ticks) >= 2
      assert hd(ticks).px == origin
      assert List.last(ticks).px == origin + extent

      for [a, b] <- Enum.chunk_every(ticks, 2, 1, :discard) do
        assert a.value < b.value
        assert (b.px - a.px) * extent > 0
      end
    end
  end

  defp assert_labels(chart, size, geometry) do
    labels =
      chart
      |> render(size)
      |> LazyHTML.from_fragment()
      |> LazyHTML.query(".wl-chart-axis text")
      |> Enum.map(&String.trim(LazyHTML.text(&1)))

    {xs, ys} = Enum.split(labels, length(geometry.x_ticks))
    assert length(ys) == length(geometry.y_ticks)

    for axis <- [xs, ys] do
      assert Enum.uniq(axis) == axis
      refute "" in axis
    end
  end
end
