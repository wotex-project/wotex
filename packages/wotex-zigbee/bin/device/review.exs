defmodule Wotex.Zigbee.Check.Device.Review do
  @moduledoc false

  alias Wotex.Zigbee.Check.Device.{Plan, Record}
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @spec read!(map(), Path.t(), map() | nil) :: map()
  def read!(context, directory, expected \\ nil) do
    C.private!(directory)
    cases = context.plan["cases"]
    files = File.ls!(directory)
    true = files -- Enum.map(cases, &filename/1) == []
    rows = Enum.map(cases, &read_record(context, directory, files, &1))
    seen = rows |> Enum.flat_map(& &1.sources) |> Enum.frequencies()
    entries = for row <- rows, row.digest != nil, do: %{"id" => row.id, "sha256" => row.digest}
    index = %{"version" => 1, "plan_sha256" => context.pin, "records" => entries}
    pinned = pins!(expected || index, context)
    outcomes = Enum.map(rows, &classify(&1, seen, pinned))
    valid = not Enum.any?(outcomes, &(&1["status"] == "changed"))
    complete = valid and Enum.all?(outcomes, &resolved?/1)
    true = Enum.sort(files) == Enum.sort(File.ls!(directory))
    %{valid: valid, complete: complete, index: index, outcomes: outcomes}
  end

  @spec report(map()) :: map()
  def report(result) do
    %{
      "scope" => "device_review",
      "physical_acceptance" => "not_assessed",
      "complete" => result.complete,
      "cases" => result.outcomes
    }
  end

  @spec next(map(), map()) :: map()
  def next(context, result) do
    pending = Enum.reject(result.outcomes, &resolved?/1)
    unresolved = Enum.find(pending, &(&1["status"] != "not_run"))
    selected = Enum.find(pending, & &1["selected"])
    instruction(context, unresolved || selected || List.first(pending))
  end

  defp instruction(_, nil), do: %{"step" => "ready_for_review"}

  defp instruction(context, row) do
    template = Enum.find(context.plan["cases"], &(&1["id"] == row["id"]))

    step =
      cond do
        row["status"] != "not_run" -> "review_required"
        row["selected"] -> template["step"]
        true -> "grant_required"
      end

    Map.merge(row, %{"step" => step, "observations" => template["observations"]})
  end

  defp pins!(%{"version" => 1, "records" => records} = index, context) do
    Plan.fields!(index, ~w(version plan_sha256 records))
    true = index["plan_sha256"] == context.pin
    true = is_list(records) and length(records) <= length(context.plan["cases"])

    pins =
      Map.new(records, fn row ->
        Plan.fields!(row, ~w(id sha256))
        true = C.pin?(row["sha256"])
        {row["id"], row["sha256"]}
      end)

    order = for row <- context.plan["cases"], Map.has_key?(pins, row["id"]), do: row["id"]
    ^order = Enum.map(records, & &1["id"])
    pins
  end

  defp read_record(context, directory, files, row) do
    name = filename(row)

    if name in files do
      bytes = C.read!(Path.join(directory, name))
      {status, sources} = Record.assess(context, row, C.decode(bytes))
      observation(row, status, sources, C.digest(bytes))
    else
      observation(row, "not_run", [], nil)
    end
  rescue
    _ -> observation(row, "changed", [], nil)
  end

  defp filename(row), do: row["id"] <> ".json"

  defp observation(row, status, sources, digest) do
    %{id: row["id"], row: row, status: status, sources: sources, digest: digest}
  end

  defp classify(record, seen, pinned) do
    repeated = Enum.any?(record.sources, &(seen[&1] != 1))
    changed = repeated or record.digest != pinned[record.id]

    record.row
    |> Map.take(~w(id requirement selected))
    |> Map.put("status", if(changed, do: "changed", else: record.status))
  end

  defp resolved?(%{"status" => "recorded"}), do: true

  defp resolved?(%{"status" => "not_run", "selected" => false, "requirement" => "conditional"}),
    do: true

  defp resolved?(_), do: false
end
