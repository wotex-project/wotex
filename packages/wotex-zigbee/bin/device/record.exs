defmodule Wotex.Zigbee.Check.Device.Record do
  @moduledoc false

  alias Wotex.Zigbee.Check.Device.{Plan, Samples}
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @fields ~w(version scope id plan_sha256 run_sha256 cohort_sha256 grant_sha256 source_sha256
             outcome observations witness samples)
  @witness ~w(id run_sha256 source_sha256 before_ms stimulus_ms recovered_ms)
  @outcomes ~w(completed failed interrupted)

  @spec assess(map(), map(), map()) :: {binary(), [binary()]}
  def assess(context, row, data) do
    Plan.fields!(data, @fields)
    true = row["selected"] and data["version"] == 1 and data["scope"] == "device_observation"
    true = C.pin?(data["source_sha256"]) and data["outcome"] in @outcomes
    id = row["id"]
    inv = context.inventory
    true = data["plan_sha256"] == context.pin and data["id"] == id
    true = data["run_sha256"] == inv["run_sha256"]
    true = data["grant_sha256"] == inv["grants"][id]
    true = data["cohort_sha256"] == C.digest(C.encode(inv["cohort"]))

    sample = Samples.assess!(context, id, data["samples"])
    {witness, pins} = witness!(row["step"], data["witness"], data)
    seen = observed!(data["observations"], row["observations"])
    status = status(data["outcome"], [sample, witness, seen])
    {status, [data["source_sha256"] | pins]}
  rescue
    _ -> {"changed", []}
  end

  defp observed!(observations, required) do
    true = Enum.all?(Map.keys(observations), &(&1 in required))
    values = Map.values(observations)
    true = Enum.all?(values, &(&1 in ~w(observed failed missing)))

    cond do
      "failed" in values -> :failed
      "missing" in values or map_size(observations) != length(required) -> :incomplete
      true -> :recorded
    end
  end

  defp witness!("witness_required", nil, _), do: {:incomplete, []}

  defp witness!("witness_required", witness, data) do
    Plan.fields!(witness, @witness)
    true = witness["id"] == data["id"] and witness["run_sha256"] == data["run_sha256"]
    true = C.pin?(witness["source_sha256"])
    times = Enum.map(~w(before_ms stimulus_ms recovered_ms), &Map.fetch!(witness, &1))
    true = Enum.all?(times, &(&1 in 0..86_400_000))
    [first, stimulus, last] = times
    true = first < stimulus and stimulus < last
    {:recorded, [witness["source_sha256"]]}
  end

  defp witness!(step, nil, _) when step != "witness_required", do: {:recorded, []}

  defp status(outcome, results) do
    cond do
      outcome == "failed" or :failed in results -> "failed"
      outcome == "interrupted" -> "interrupted"
      :incomplete in results -> "incomplete"
      true -> "recorded"
    end
  end
end
