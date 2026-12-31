defmodule Wotex.Nx.Window do
  @moduledoc """
  Chooses which observation to use for each time step.

  You give the start, the step, the number of rows, how to choose, and optionally how old a value
  may be. No clock is read, so you can repeat a calculation with old data.

  At the same time in one series, the lowest observation ID wins. If the time and ID both
  match, the first report in the input wins. Use distinct IDs to make order irrelevant.

  The observations are sorted once and each row uses a binary search. The time needed is
  `O(n log n + rows * features * log n)`.
  """

  alias Wotex.Nx.{Error, Observation, Options, Row, Schema}

  @new_options [:start, :step, :count, :strategy, :max_age]
  @resample_options [:max_observations, :max_work]

  @typedoc "A series of times and the rule to choose an observation for each."
  @opaque t :: %__MODULE__{
            start: integer(),
            step: pos_integer(),
            count: pos_integer(),
            strategy: :exact | :latest | :nearest,
            max_age: non_neg_integer() | nil
          }

  @enforce_keys [:start, :step, :count, :strategy, :max_age]
  defstruct @enforce_keys

  @doc """
  Builds a bounded temporal window without reading a clock.

  `:start`, `:step`, and `:count` are required integers. `:strategy` is
  `:latest`, `:nearest`, or `:exact`; `:max_age` is a non-negative coordinate
  distance or `nil`.
  """
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(opts) when is_list(opts) do
    with :ok <- Options.validate(opts, @new_options, :invalid_window_options, :construction) do
      build(opts)
    end
  end

  def new(_),
    do:
      {:error,
       Error.new(:invalid_window_options, :construction, "window options must be a keyword list")}

  defp build(opts) do
    start = Keyword.get(opts, :start)
    step = Keyword.get(opts, :step)
    count = Keyword.get(opts, :count)
    strategy = Keyword.get(opts, :strategy, :latest)
    max_age = Keyword.get(opts, :max_age)

    with :ok <- validate_start(start),
         :ok <- validate_step(step),
         :ok <- validate_count(count),
         :ok <- validate_strategy(strategy),
         :ok <- validate_max_age(max_age) do
      {:ok,
       %__MODULE__{
         start: start,
         step: step,
         count: count,
         strategy: strategy,
         max_age: max_age
       }}
    end
  end

  defp validate_start(start) when is_integer(start), do: :ok

  defp validate_start(_) do
    {:error, Error.new(:invalid_window_start, :construction, "window start must be an integer")}
  end

  defp validate_step(step) when is_integer(step) and step > 0, do: :ok

  defp validate_step(_) do
    {:error, Error.new(:invalid_window_step, :construction, "window step must be positive")}
  end

  defp validate_count(count) when is_integer(count) and count > 0, do: :ok

  defp validate_count(_) do
    {:error, Error.new(:invalid_window_count, :construction, "window count must be positive")}
  end

  defp validate_strategy(strategy) when strategy in [:exact, :latest, :nearest], do: :ok

  defp validate_strategy(_) do
    {:error, Error.new(:invalid_window_strategy, :construction, "window strategy is unsupported")}
  end

  defp validate_max_age(nil), do: :ok
  defp validate_max_age(max_age) when is_integer(max_age) and max_age >= 0, do: :ok

  defp validate_max_age(_) do
    {:error, Error.new(:invalid_max_age, :construction, "max_age must be non-negative or nil")}
  end

  @doc """
  Selects observations into schema-ordered rows using stable tie-breaking.

  Optional `:max_observations` and `:max_work` bounds are validated before
  indexing. The window count must also fit the schema's row limit. Missing
  selections remain `nil` for the encoder's explicit missing-value policy.

  The selection-work admission score is `n + count * features * L(n)` where
  `L(n)` is 1 for zero/singleton input and `ceil(log2(n))` otherwise. It is a
  deterministic admission score, not a count of sorting/search comparisons,
  backend allocations or CPU reductions; sorting still costs `O(n log n)`.
  """
  @spec resample([Observation.t()], Schema.t(), t(), keyword()) ::
          {:ok, [Row.t()]} | {:error, Error.t()}
  def resample(observations, schema, window, opts \\ [])

  def resample(observations, %Schema{} = schema, %__MODULE__{} = window, opts)
      when is_list(observations) and is_list(opts) do
    with :ok <- Options.validate(opts, @resample_options, :invalid_window_input, :window),
         true <- Schema.valid?(schema),
         true <- valid?(window),
         true <- not List.improper?(observations),
         max_observations = Keyword.get(opts, :max_observations, 10_000),
         max_work = Keyword.get(opts, :max_work, 5_000_000),
         feature_count = length(schema.features),
         observation_count = length(observations),
         work = observation_count + window.count * feature_count * log2_ceil(observation_count),
         :ok <- validate_limits(max_observations, max_work),
         :ok <- validate_observation_count(observation_count, max_observations),
         :ok <- validate_row_count(window, schema),
         :ok <- validate_work(work, max_work),
         :ok <- validate_observations(observations) do
      observations
      |> index()
      |> build_rows(schema.features, window)
    else
      false -> {:error, Error.new(:invalid_window_input, :window, "window input is invalid")}
      {:error, %Error{} = error} -> {:error, error}
    end
  end

  def resample(_, _, _, _),
    do: {:error, Error.new(:invalid_window_input, :window, "window input is invalid")}

  @doc false
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = window) when map_size(window) == length(@enforce_keys) + 1 do
    options = Map.to_list(Map.from_struct(window))
    new(options) == {:ok, window}
  end

  def valid?(_), do: false

  defp validate_limits(max_observations, max_work)
       when is_integer(max_observations) and max_observations > 0 and is_integer(max_work) and
              max_work > 0,
       do: :ok

  defp validate_limits(_, _) do
    {:error, Error.new(:invalid_window_limit, :limit, "window limits must be positive")}
  end

  defp validate_observation_count(count, maximum) when count <= maximum, do: :ok

  defp validate_observation_count(count, max_observations) do
    {:error,
     Error.new(:observation_limit_exceeded, :limit, "observation limit exceeded", %{
       count: count,
       max_observations: max_observations
     })}
  end

  defp validate_row_count(window, schema) when window.count <= schema.max_rows, do: :ok

  defp validate_row_count(window, schema) do
    {:error,
     Error.new(:row_limit_exceeded, :limit, "window exceeds schema max_rows", %{
       count: window.count,
       max_rows: schema.max_rows
     })}
  end

  defp validate_work(work, max_work) when work <= max_work, do: :ok

  defp validate_work(work, max_work) do
    {:error,
     Error.new(:window_work_limit_exceeded, :limit, "window selection work limit exceeded", %{
       work: work,
       max_work: max_work
     })}
  end

  defp validate_observations(observations) do
    if Enum.all?(observations, &Observation.valid?/1) do
      :ok
    else
      {:error,
       Error.new(:invalid_observations, :window, "window input must contain Observation values")}
    end
  end

  defp log2_ceil(count) when count <= 1, do: 1
  defp log2_ceil(count), do: trunc(Float.ceil(:math.log2(count)))

  defp index(observations) do
    observations
    |> Enum.group_by(&series_key/1)
    |> Map.new(fn {key, values} -> {key, timeline(values)} end)
  end

  defp series_key(item), do: {item.thing_id, item.affordance_type, item.affordance_name}

  # All strategies break timestamp ties the same way. Keep the lowest
  # identifier once, preserving input order when both fields agree.
  defp timeline(values) do
    values
    |> Enum.sort(&before?/2)
    |> Enum.dedup_by(& &1.observed_at)
    |> List.to_tuple()
  end

  defp before?(%{observed_at: time, id: left}, %{observed_at: time, id: right}), do: left <= right
  defp before?(left, right), do: left.observed_at < right.observed_at

  defp build_rows(index, features, window) do
    series =
      Enum.map(features, fn feature ->
        {feature.name, Map.get(index, series_key(feature), {})}
      end)

    rows =
      for offset <- 0..(window.count - 1) do
        timestamp = window.start + offset * window.step

        observations =
          Map.new(series, fn {name, candidates} ->
            {name, select(candidates, timestamp, window.strategy, window.max_age)}
          end)

        {:ok, row} = Row.new(timestamp, observations)
        row
      end

    {:ok, rows}
  end

  defp select({}, _, _, _), do: nil

  defp select(sorted, timestamp, strategy, max_age) do
    size = tuple_size(sorted)
    at = lower_bound(sorted, timestamp, 0, size)
    left = if at > 0, do: elem(sorted, at - 1)
    right = if at < size, do: elem(sorted, at)

    choose(strategy, timestamp, left, right)
    |> enforce_age(timestamp, max_age)
  end

  defp choose(_, time, _, %{observed_at: time} = exact), do: exact
  defp choose(:exact, _, _, _), do: nil
  defp choose(:latest, _, left, _), do: left
  defp choose(:nearest, _, nil, right), do: right
  defp choose(:nearest, _, left, nil), do: left

  defp choose(:nearest, time, left, right) do
    if time - left.observed_at <= right.observed_at - time, do: left, else: right
  end

  # First index with observed_at >= timestamp, or the end of the series.
  defp lower_bound(_, _, low, high) when low >= high, do: low

  defp lower_bound(sorted, timestamp, low, high) do
    middle = div(low + high, 2)

    if elem(sorted, middle).observed_at < timestamp,
      do: lower_bound(sorted, timestamp, middle + 1, high),
      else: lower_bound(sorted, timestamp, low, middle)
  end

  defp enforce_age(nil, _, _), do: nil
  defp enforce_age(observation, _, nil), do: observation

  defp enforce_age(observation, timestamp, max_age) do
    if abs(timestamp - observation.observed_at) <= max_age, do: observation, else: nil
  end
end
