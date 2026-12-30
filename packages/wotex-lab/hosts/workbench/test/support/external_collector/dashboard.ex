defmodule WotexLabWorkbench.Test.CollectorDashboard do
  @moduledoc false

  import ExUnit.Assertions

  @doc "Reads the three fixed comparison series for the optional dashboard fixture."
  @spec samples(map(), String.t()) :: [map()]
  def samples(cohort, name)
      when name in ~w(wotex_lab_nx_batch_rows wotex_lab_scenario_operations_total wotex_lab_nx_duration_seconds_bucket) do
    response =
      Req.post!(cohort.greptime_url <> "/v1/sql",
        auth: {:basic, "reader:" <> cohort.credentials.reader},
        form: [sql: "SELECT * FROM #{name} LIMIT 1000"],
        retry: false,
        receive_timeout: 2_000
      )

    case response.body do
      %{"output" => [%{"records" => %{"rows" => rows, "schema" => %{"column_schemas" => fields}}}]} ->
        names = Enum.map(fields, & &1["name"])

        for row <- rows do
          record = Map.new(Enum.zip(names, row))

          %{
            timestamp: Map.fetch!(record, "greptime_timestamp"),
            value: Map.fetch!(record, "greptime_value"),
            labels: Map.drop(record, ~w(greptime_timestamp greptime_value))
          }
        end

      _ ->
        []
    end
  end

  @doc "Checks the imported datasource, fields, panel identities and queries."
  @spec matches?(map(), map(), String.t()) :: boolean()
  def matches?(export, stored, uid) do
    source = %{"uid" => uid, "type" => "prometheus"}

    length(export["panels"]) == length(stored["panels"]) and
      Enum.all?(Enum.zip(export["panels"], stored["panels"]), fn {before, panel} ->
        [query] = before["targets"]
        fields = ~w(id title type)

        Map.take(before, fields) == Map.take(panel, fields) and
          before["fieldConfig"]["defaults"]["unit"] == panel["fieldConfig"]["defaults"]["unit"] and
          panel["datasource"] == source and
          same_target?(panel["targets"], Map.put(query, "datasource", source))
      end)
  end

  defp same_target?([target], expected), do: Map.take(target, Map.keys(expected)) == expected
  defp same_target?(_, _), do: false

  @doc "Extracts the last finite value and labels from each successful response series."
  @spec frames(map()) :: [map()]
  def frames(%{"results" => %{"A" => result}}) do
    assert result["status"] == 200 and is_nil(result["error"])

    for frame <- Map.get(result, "frames", []),
        {field, values} <-
          Enum.zip(frame["schema"]["fields"], frame["data"]["values"]) |> Enum.drop(1),
        numbers = Enum.reject(values, &is_nil/1),
        numbers != [] do
      assert Enum.all?(numbers, &is_number/1)
      %{labels: Map.delete(field["labels"] || %{}, "__name__"), value: List.last(numbers)}
    end
  end

  @doc "Compares the observed label sets, readings and displayed precision."
  @spec check(String.t(), [map()], String.t(), map()) :: :ok
  def check(id, frames, text, capture) do
    expected =
      for %{name: name, labels: labels} <- capture.series, name == "wotex_lab_" <> id do
        Map.merge(Map.new(labels), %{"job" => "wotex-lab", "instance" => "workbench"})
      end

    assert Enum.sort(Enum.map(frames, & &1.labels)) == Enum.sort(expected), id

    if frames == [] do
      assert text =~ "unavailable"
    else
      assert text =~ "Last *"
      check_value(id, frames, text, capture)
    end

    :ok
  end

  defp check_value("nx_batch_rows", [%{value: value}], text, _) do
    assert value == 2
    assert text =~ "2 rows"
  end

  defp check_value("scenario_operations_total", [%{value: value}], text, capture) do
    # One increment in three samples. Extrapolate half the mean spacing
    # at the remote edge of the five-minute window and extend to its end.
    [first, _, last] = capture.times
    span = last - first
    expected = (span + span / 4 + capture.to - last) / span / 300
    assert_in_delta value, expected, 0.000001
    [_, displayed] = Regex.run(~r/([\d.]+) count\/second/, text)
    assert_in_delta String.to_float(displayed), expected, 0.0000051
  end

  defp check_value("nx_duration_seconds", frames, text, _) do
    [%{value: value}] = Enum.filter(frames, &(&1.labels["profile"] == "test"))
    assert_in_delta value, 0.95 * 0.001, 0.0000001
    assert text =~ ~r/profile="test"[^\n]*\n950 µs/
    assert text =~ ~s(operation="inference")
    assert text =~ ~s(operation="decode")
  end

  defp check_value(id, _, text, _) do
    metric = Enum.find(WotexLabWorkbench.Observability.Panels.all(), &(&1.id == id))

    case metric.display_unit do
      "ratio" -> assert text =~ ~r/\d%/
      "seconds" -> assert text =~ ~r/\d [µmn]?s/u
      unit -> assert text =~ " " <> unit
    end
  end
end
