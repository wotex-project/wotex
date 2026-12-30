defmodule Wotex.Zigbee.Check.Device.Samples do
  @moduledoc false

  alias Wotex.Zigbee.Check.Device.Plan
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @categories ~w(reports unrelated repeated outside rejected)
  @counts @categories ++ ~w(events dropped framing_faults)
  @fields @counts ++ ~w(role cohort_sha256 plan_sha256 longest_gap_ms)

  @spec assess!(map(), binary(), [map()]) :: :recorded | :failed | :incomplete
  def assess!(context, "reporting_soak", samples) when is_list(samples) and length(samples) <= 2 do
    fingerprints = Enum.map(samples, & &1["cohort_sha256"])
    true = fingerprints == Enum.uniq(fingerprints)

    results =
      Enum.zip_with(samples, context.inventory["samples"], fn sample, limits ->
        check!(sample, limits, context.pin)
      end)

    cond do
      false in results -> :failed
      length(results) < 2 -> :incomplete
      true -> :recorded
    end
  end

  def assess!(_, id, []) when id != "reporting_soak", do: :recorded

  defp check!(sample, limits, pin) do
    Plan.fields!(sample, @fields)
    true = sample["role"] == limits["role"] and sample["plan_sha256"] == pin
    true = C.pin?(sample["cohort_sha256"])
    true = Enum.all?(@counts, &(sample[&1] in 0..1_000_000))
    true = Enum.sum_by(@categories, &sample[&1]) == sample["events"]
    count = sample["reports"]
    duration = limits["duration_ms"]

    # N reports divide the closed window into N + 1 gaps.
    lower = div(duration + count, count + 1)
    true = sample["longest_gap_ms"] in lower..duration

    count >= limits["minimum_reports"] and sample["longest_gap_ms"] <= limits["max_gap_ms"] and
      sample["rejected"] == 0 and sample["dropped"] == 0 and sample["framing_faults"] == 0
  end
end
