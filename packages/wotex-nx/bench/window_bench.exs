Code.require_file("support/series.exs", __DIR__)

alias Wotex.Nx.Bench.Series
alias Wotex.Nx.Window

input = fn readings, feature_count, row_count ->
  observations = Series.observations(readings)

  windows =
    Map.new([:exact, :latest, :nearest], fn strategy ->
      {:ok, window} =
        Window.new(
          start: 0,
          step: Series.step(),
          count: row_count,
          strategy: strategy,
          max_age: Series.step()
        )

      {strategy, window}
    end)

  %{
    readings: readings,
    observations: observations,
    schema: Series.schema(feature_count, row_count),
    windows: windows,
    limits: [max_observations: length(observations)]
  }
end

bursts =
  Series.readings(16, 128)
  |> Enum.with_index(fn reading, i ->
    Keyword.put(reading, :observed_at, div(i, 16 * 8) * 8 * Series.step())
  end)

inputs =
  Series.sizes()
  |> Map.new(fn {label, {features, rows}} ->
    {label, input.(Series.readings(features, rows), features, rows)}
  end)
  |> Map.put("16 features x 128 rows, bursts of 8", input.(bursts, 16, 128))

resample = fn input, strategy ->
  {:ok, [_ | _]} =
    Window.resample(input.observations, input.schema, input.windows[strategy], input.limits)
end

Benchee.run(
  %{
    "Observation.new (every reading)" => fn %{readings: readings} ->
      [_ | _] = Series.observations(readings)
    end,
    "resample :exact" => fn input -> resample.(input, :exact) end,
    "resample :latest" => fn input -> resample.(input, :latest) end,
    "resample :nearest" => fn input -> resample.(input, :nearest) end
  },
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/window.md",
     title: "# Observation admission and window resampling",
     description: """
     One Property observation per feature and 1,000 ms step, with a deterministic
     jitter below half a step, for 4, 16 and 64 features over 32, 128 and 512
     steps (128, 2,048 and 32,768 observations). A fourth input groups the
     2,048 readings into eight reports per feature every eight steps.
     `Wotex.Nx.Observation.new/1` admits every reading.
     `Wotex.Nx.Window.resample/4` selects schema-ordered rows using `:exact`,
     `:latest` and `:nearest` with a maximum age of one step and
     `:max_observations` raised to the input size.
     """}
  ]
)
