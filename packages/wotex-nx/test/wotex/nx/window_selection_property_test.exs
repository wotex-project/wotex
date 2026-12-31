defmodule Wotex.Nx.WindowSelectionPropertyTest do
  @moduledoc false

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Wotex.Nx.{Error, TestFactory, Window}

  test "selection-work admission uses the documented score including empty and singleton inputs" do
    all_observations =
      for n <- 1..9, do: TestFactory.observation(id: "observation-#{n}", observed_at: n)

    features = [
      TestFactory.feature(),
      TestFactory.feature(name: "humidity", affordance_name: "humidity")
    ]

    for {n, log_factor} <- [{0, 1}, {1, 1}, {2, 1}, {3, 2}, {4, 2}, {5, 3}, {7, 3}, {8, 3}, {9, 4}],
        count <- [2, 3],
        feature_count <- [1, 2],
        strategy <- [:exact, :latest, :nearest] do
      observations = Enum.take(all_observations, n)
      schema = TestFactory.schema(Enum.take(features, feature_count))
      {:ok, window} = Window.new(start: 0, step: 2, count: count, strategy: strategy)
      work = n + count * feature_count * log_factor

      assert {:ok, rows} = Window.resample(observations, schema, window, max_work: work)
      assert length(rows) == count
      assert {:ok, ^rows} = Window.resample(Enum.reverse(observations), schema, window)

      assert {:error, %Error{code: :window_work_limit_exceeded, details: details}} =
               Window.resample(observations, schema, window, max_work: work - 1)

      assert details == %{work: work, max_work: work - 1}
    end
  end

  property "latest and exact selection agree with a sorted reference for every row" do
    check all(
            times <- list_of(integer(-20..20), max_length: 60),
            age <- member_of([nil, 0, 5, 40])
          ) do
      observations =
        times
        |> Enum.with_index()
        |> Enum.map(fn {time, id} ->
          TestFactory.observation(id: "observation-#{id}", observed_at: time)
        end)

      schema = TestFactory.schema()

      for strategy <- [:latest, :exact] do
        {:ok, window} = Window.new(start: -25, step: 5, count: 11, strategy: strategy, max_age: age)
        assert {:ok, rows} = Window.resample(observations, schema, window)
        assert {:ok, ^rows} = Window.resample(Enum.reverse(observations), schema, window)

        Enum.each(rows, fn row ->
          selected =
            observations
            |> Enum.filter(fn observation ->
              if strategy == :exact,
                do: observation.observed_at == row.timestamp,
                else: observation.observed_at <= row.timestamp
            end)
            |> Enum.sort_by(&{-&1.observed_at, &1.id})
            |> List.first()

          expected =
            if selected && (is_nil(age) || abs(row.timestamp - selected.observed_at) <= age),
              do: selected

          assert row.observations["temperature"] == expected
        end)
      end
    end
  end

  property "nearest selection agrees with an exhaustive reference for every row" do
    check all(
            times <- list_of(integer(-20..20), max_length: 60),
            age <- member_of([nil, 0, 3, 40])
          ) do
      observations =
        times
        |> Enum.with_index()
        |> Enum.map(fn {time, id} ->
          TestFactory.observation(id: "observation-#{id}", observed_at: time)
        end)

      schema = TestFactory.schema()

      {:ok, window} =
        Window.new(start: -25, step: 5, count: 11, strategy: :nearest, max_age: age)

      assert {:ok, rows} = Window.resample(observations, schema, window)
      assert {:ok, ^rows} = Window.resample(Enum.reverse(observations), schema, window)

      Enum.each(rows, fn row ->
        selected =
          observations
          |> Enum.sort_by(&{abs(&1.observed_at - row.timestamp), &1.observed_at, &1.id})
          |> List.first()

        expected =
          if selected && (is_nil(age) || abs(row.timestamp - selected.observed_at) <= age),
            do: selected,
            else: nil

        assert row.observations["temperature"] == expected
      end)
    end
  end

  test "timestamp and id ties survive every input permutation" do
    observations = [
      TestFactory.observation(id: "z", observed_at: 99),
      TestFactory.observation(id: "a", observed_at: 99),
      TestFactory.observation(id: "later", observed_at: 101)
    ]

    schema = TestFactory.schema()

    for permutation <- permutations(observations),
        {strategy, expected_id} <- [exact: nil, latest: "a", nearest: "a"] do
      {:ok, window} = Window.new(start: 100, step: 1, count: 1, strategy: strategy)
      assert {:ok, [row]} = Window.resample(permutation, schema, window)
      selected = row.observations["temperature"]
      assert if(expected_id, do: selected.id, else: selected) == expected_id
    end
  end

  test "a repeated time and ID select the first full observation and charge all inputs" do
    first = TestFactory.observation(id: "a", observed_at: -1, metadata: %{"n" => 1})
    second = %{first | value: 18.0, quality: :uncertain, metadata: %{"n" => 2}}
    larger = %{first | id: "z"}
    later = %{first | id: "0", observed_at: 1}
    other = %{first | id: "0", thing_id: "urn:example:thing:2"}
    schema = TestFactory.schema()

    # Five observations, two rows and one feature give 5 + 2 * 1 * 3.
    for strategy <- [:exact, :latest, :nearest],
        {winner, duplicate} <- [{first, second}, {second, first}] do
      reports = [other, larger, winner, later, duplicate]
      {:ok, window} = Window.new(start: -1, step: 1, count: 2, strategy: strategy, max_age: 1)

      assert {:ok, [exact, between]} = Window.resample(reports, schema, window, max_work: 11)
      assert exact.observations == %{"temperature" => winner}
      expected = if strategy == :exact, do: nil, else: winner
      assert between.observations == %{"temperature" => expected}

      assert {:error, %Error{code: :window_work_limit_exceeded, details: %{work: 11}}} =
               Window.resample(reports, schema, window, max_work: 10)
    end
  end

  test "features can share a series without merging another Thing, Event or Property" do
    other_id = "urn:example:thing:2"

    schema =
      TestFactory.schema([
        TestFactory.feature(),
        TestFactory.feature(name: "second"),
        TestFactory.feature(name: "event", affordance_type: :event),
        TestFactory.feature(name: "other", thing_id: other_id),
        TestFactory.feature(name: "absent", affordance_name: "empty")
      ])

    reading = TestFactory.observation(observed_at: -5)
    event = %{reading | affordance_type: :event, value: 20.0}
    other = %{reading | thing_id: other_id, value: 19.0}
    reports = [event, other, reading]

    for strategy <- [:exact, :latest, :nearest] do
      {:ok, window} = Window.new(start: -5, step: 1, count: 3, strategy: strategy, max_age: 1)
      assert {:ok, [exact, next, expired]} = Window.resample(reports, schema, window)

      assert {:ok, [^exact, ^next, ^expired]} =
               Window.resample(Enum.reverse(reports), schema, window)

      assert exact.observations == %{
               "temperature" => reading,
               "second" => reading,
               "event" => event,
               "other" => other,
               "absent" => nil
             }

      missing = Map.new(exact.observations, fn {name, _} -> {name, nil} end)
      assert next.observations == if(strategy == :exact, do: missing, else: exact.observations)
      assert expired.observations == missing
    end
  end

  defp permutations([]), do: [[]]

  defp permutations(values) do
    for value <- values,
        rest <- permutations(List.delete(values, value)),
        do: [value | rest]
  end
end
