defmodule WotexLabWorkbench.Test.CollectorObservations do
  @moduledoc false

  import ExUnit.Assertions

  alias Wotex.Lab.Examples.Thermal
  alias Wotex.Lab.Metrics.Exposition
  alias WotexLabWorkbench.Test.Collector

  @gauge "wotex_lab_nx_batch_rows"
  @counter "wotex_lab_scenario_operations_total"
  @bucket "wotex_lab_nx_duration_seconds_bucket"

  @doc "Checks three successive scrapes against the receiver and returns the fixed time range."
  @spec capture(map(), pos_integer(), String.t()) :: map()
  def capture(receiver, port, url) do
    await(fn -> match?({:ok, %{status: 200}}, Req.get(url <> "/-/ready", retry: false)) end)
    start = now()
    first = workload(port, receiver.credentials.token)
    t1 = scrape(url, now(), "up")
    second = workload(port, receiver.credentials.token)
    t2 = scrape(url, now(), "up")
    t3 = scrape(url, t2, "up")
    assert t1 < t2 and t2 < t3
    stamps = [t1, t2, t3]
    samples = [{first, 1}, {second, 2}, {second, 2}]

    deadline = System.monotonic_time(:millisecond) + 60_000

    series =
      for name <- [@gauge, @counter, @bucket], into: %{} do
        rows = until(fn -> complete_rows(receiver, name, stamps) end, deadline)

        selected =
          for {stamp, {snapshot, runs}} <- Enum.zip(stamps, samples) do
            matching = Enum.filter(rows, &near?(&1.timestamp, stamp))
            assert_rows(name, matching, snapshot, runs)
            hd(matching).timestamp
          end

        {name, selected}
      end

    [times] = Enum.uniq(Map.values(series))
    [_, _, last] = times
    limits = %{from: start - 1_000, to: div(last, 1000) * 1000 + 2000}
    assert limits.to >= last

    assert Enum.all?(Collector.expected()["thermal"], fn id ->
             Enum.any?(second.series, &(&1.name == "wotex_lab_" <> id))
           end)

    Map.merge(limits, %{times: times, captures: stamps, series: second.series})
  end

  @doc "Verifies two denied scrapes and a fresh receiver sample after recovery."
  @spec interrupt(map(), map(), String.t()) :: :ok
  def interrupt(receiver, capture, url) do
    interrupt(receiver, capture, url, fn -> :ok end)
  end

  @doc "Runs a local assertion between two confirmed denials, before restoring collection."
  @spec interrupt(map(), map(), String.t(), (-> :ok)) :: :ok
  def interrupt(receiver, capture, url, while_denied) do
    Collector.rotate(receiver.credentials, false)
    lost = scrape(url, now(), "down")
    assert lost > List.last(capture.times)
    :ok = while_denied.()
    next = scrape(url, max(lost, now()), "down")
    assert next > lost
    Collector.rotate(receiver.credentials, true)
    recovered = scrape(url, next, "up")

    rows =
      await(
        fn ->
          values = receiver.samples.(@gauge)

          if Enum.any?(values, &(near?(&1.timestamp, recovered) and is_number(&1.value))),
            do: values
        end,
        600
      )

    for stamp <- [List.last(capture.times), recovered] do
      assert_rows(@gauge, Enum.filter(rows, &near?(&1.timestamp, stamp)), capture, 2)
    end

    for denied <- [lost, next] do
      refute Enum.any?(rows, &(near?(&1.timestamp, denied) and is_number(&1.value)))
    end

    :ok
  end

  defp complete_rows(receiver, name, stamps) do
    received = receiver.samples.(name)

    if Enum.all?(stamps, fn time ->
         Enum.any?(received, &near?(&1.timestamp, time))
       end),
       do: received
  end

  defp workload(port, token) do
    assert {:ok, _} = Thermal.run()
    # A separate, deterministic observation puts a known increment in the
    # first duration bucket. All thermal dimensions remain independently visible.
    :telemetry.execute(
      [:wotex, :lab, :nx, :encode, :stop],
      %{duration: System.convert_time_unit(200, :microsecond, :native)},
      %{outcome: :ok, profile: :test}
    )

    response =
      Req.get!("http://127.0.0.1:#{port}/metrics",
        auth: {:bearer, token},
        retry: false,
        decode_body: false
      )

    assert response.status == 200
    {:ok, snapshot} = Exposition.parse(response.body)
    snapshot
  end

  defp assert_rows(name, rows, snapshot, runs) do
    expected =
      for series <- snapshot.series,
          series.name == String.replace_suffix(name, "_bucket", ""),
          {labels, number} <- samples(series) do
        {Map.merge(Map.new(labels), %{"job" => "wotex-lab", "instance" => "workbench"}), number}
      end

    actual =
      for row <- rows do
        labels =
          case row.labels do
            %{"le" => "+Inf"} ->
              row.labels

            %{"le" => le} ->
              {n, ""} = Float.parse(le)
              Map.put(row.labels, "le", to_string(n))

            _ ->
              row.labels
          end

        {labels, row.value}
      end

    assert Enum.sort(expected) == Enum.sort(actual)
    assert_fixture(name, actual, runs)
  end

  # A receiver that exactly mirrors an incorrect scrape must still fail.
  defp assert_fixture(@gauge, readings, _) do
    assert [{%{"profile" => "thermal"}, rows}] = readings
    assert rows == 2
  end

  defp assert_fixture(@counter, readings, runs) do
    assert [{%{"operation" => "parse", "profile" => "thermal"}, count}] = readings
    assert count == runs
  end

  defp assert_fixture(@bucket, readings, runs) do
    counts = for {%{"profile" => "test", "le" => "0.001"}, value} <- readings, do: value
    assert counts == [runs]
  end

  defp samples(%{labels: labels, sample: %{value: v}}), do: [{labels, v}]

  defp samples(%{labels: labels, sample: %{buckets: values}}) do
    for {boundary, value} <- values do
      limit = if boundary == :infinity, do: "+Inf", else: to_string(boundary * 1.0)
      {[{"le", limit} | labels], value}
    end
  end

  defp scrape(url, last, health) do
    await(fn ->
      with %{status: 200, body: %{"data" => %{"activeTargets" => [target]}}} <-
             Req.get!(url <> "/api/v1/targets", retry: false, receive_timeout: 2_000),
           %{"health" => ^health, "lastScrape" => stamp} <- target,
           {:ok, dt, _} <- DateTime.from_iso8601(stamp),
           time when time > last <- DateTime.to_unix(dt, :millisecond) do
        time
      else
        _ -> false
      end
    end)
  end

  defp near?(a, b), do: abs(a - b) < 150
  defp now, do: System.system_time(:millisecond)

  @doc "Polls a local condition until it succeeds or its time budget expires."
  @spec await((-> term()), pos_integer()) :: term()
  def await(fun, attempts \\ 200),
    do: until(fun, System.monotonic_time(:millisecond) + attempts * 100)

  defp until(fun, deadline) do
    cond do
      result = fun.() ->
        result

      System.monotonic_time(:millisecond) >= deadline ->
        flunk("local service did not reach expected state")

      true ->
        Process.sleep(100)
        until(fun, deadline)
    end
  end
end
