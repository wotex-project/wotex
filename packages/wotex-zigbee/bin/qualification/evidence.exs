defmodule Wotex.Zigbee.Check.Qualification.Evidence do
  @moduledoc false

  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @checks %{"negotiate" => 2, "interview" => 2, "reset" => 1, "loss" => 6, "offline" => 13}
  @sequence ~w(outside outside unrelated reports reports repeated reports reports)
  @selected ~w(outside outside unrelated unrelated unrelated reports reports repeated reports reports)

  @spec record(map(), pos_integer(), integer(), map(), String.t()) :: map()
  def record(context, ordinal, elapsed, observation, cleanup) do
    id = Enum.fetch!(context.plan["cases"], ordinal - 1)
    expected = if id == "loss", do: "rejected", else: "accepted"
    {actual, counters} = outcome(context, id, observation, expected)

    %{
      "version" => 1,
      "plan_sha256" => context.pin,
      "installation_sha256" => context.plan["inventory"]["installation_sha256"],
      "id" => id,
      "ordinal" => ordinal,
      "elapsed_ms" => elapsed,
      "expected" => expected,
      "observed" => actual,
      "cleanup" => cleanup,
      "observation_sha256" => C.digest(C.encode(observation)),
      "counters" => counters
    }
  end

  defp outcome(_, _, %{"failed" => true} = failure, _) when map_size(failure) == 1,
    do: {"failed", %{"checks" => 0}}

  defp outcome(_, id, %{"checks" => checks} = observation, expected)
       when map_size(observation) == 1 do
    ^checks = Map.fetch!(@checks, id)
    {expected, observation}
  end

  defp outcome(context, id, %{"events" => events, "counters" => counters} = observation, _)
       when id in ["mains", "sleepy"] do
    inventory = context.plan["inventory"]
    sample = Enum.find(inventory["samples"], &(&1["role"] == id))
    version = inventory["version"]
    extra = Map.drop(observation, ["events", "counters"])
    ^extra = bindings(context, id, sample, version)
    ^counters = recount(sample, events, counters["cohort_sha256"], version)
    {if(counters["within_limits"], do: "accepted", else: "failed"), counters}
  end

  defp bindings(_, _, _, 1), do: %{}

  defp bindings(context, id, sample, 2) do
    %{
      "input_sha256" => C.digest(C.worker_input(context, id)),
      "selector_sha256" => C.selector_digest(sample)
    }
  end

  @spec recount(map(), list(), String.t()) :: map()
  @spec recount(map(), list(), String.t(), 1 | 2) :: map()
  def recount(sample, events, cohort, version \\ 1) do
    true = C.pin?(cohort)
    duration = sample["duration_ms"]
    sequence = Map.fetch!(%{1 => @sequence, 2 => @selected}, version)

    ^sequence =
      Enum.map(events, fn [kind, offset] ->
        true = offset in -60_000..duration and kind == "outside" == offset <= 0
        kind
      end)

    offsets = Enum.map(events, &List.last/1)
    ^offsets = Enum.sort(offsets)
    reports = for ["reports", offset] <- events, do: offset
    gap = [0 | reports] ++ [duration]

    longest =
      gap |> Enum.chunk_every(2, 1, :discard) |> Enum.map(fn [a, b] -> b - a end) |> Enum.max()

    counts = Enum.frequencies_by(events, &hd/1)

    Map.merge(counts, %{
      "cohort_sha256" => cohort,
      "role" => sample["role"],
      "events" => length(events),
      "dropped" => 0,
      "rejected" => 0,
      "framing_faults" => 0,
      "longest_gap_ms" => longest,
      "within_limits" =>
        length(reports) >= sample["minimum_reports"] and longest <= sample["max_gap_ms"]
    })
  end

  @spec retain!(map(), map(), map()) :: boolean()
  def retain!(context, record, observation) do
    id = record["id"]
    write!(context.directory, id <> ".observation.json", observation)
    write!(context.directory, id <> ".json", record)
    passed?(record)
  end

  defp write!(directory, file, value) do
    bytes = C.encode(value)
    true = byte_size(bytes) <= 16_384
    C.write!(Path.join(directory, file), bytes)
  end

  @spec finish!(map()) :: :ok
  def finish!(context), do: write!(context.directory, "receipt.json", receipt(context))

  defp receipt(context) do
    records =
      for id <- context.plan["cases"] do
        path = Path.join(context.directory, id <> ".json")
        %{"id" => id, "sha256" => C.digest(C.read!(path, 16_384))}
      end

    %{"version" => 1, "plan_sha256" => context.pin, "records" => records}
  end

  defp complete?(context) do
    receipt(context) == read!(Path.join(context.directory, "receipt.json"))
  rescue
    _ -> false
  end

  @spec verdict(map()) :: {0 | 1, map()}
  def verdict(context) do
    cases = context.plan["cases"]
    files = Enum.flat_map(cases, &[&1 <> ".json", &1 <> ".observation.json"])
    rows = cases |> Enum.with_index(1) |> Enum.map(&review(context, &1))

    exact =
      Enum.sort(["receipt.json" | files]) == Enum.sort(File.ls!(context.directory)) and
        complete?(context)

    complete = exact and Enum.all?(rows, &(&1["status"] == "passed"))

    report = %{
      "scope" => "software only",
      "complete" => complete,
      "cases" => rows,
      "physical_cases" => C.physical(),
      "plan_sha256" => context.pin
    }

    {if(complete, do: 0, else: 1), report}
  end

  defp review(context, {id, ordinal}) do
    path = Path.join(context.directory, id <> ".json")
    observation = Path.join(context.directory, id <> ".observation.json")

    if File.lstat(path) == {:error, :enoent} and File.lstat(observation) == {:error, :enoent} do
      %{"id" => id, "status" => "not_run"}
    else
      saved = read!(path)
      data = read!(observation)
      ^saved = record(context, ordinal, saved["elapsed_ms"], data, "released")
      true = passed?(saved)
      %{"id" => id, "status" => "passed", "counters" => saved["counters"]}
    end
  rescue
    _ -> %{"id" => id, "status" => "failed"}
  end

  defp read!(path) do
    bytes = C.read!(path, 16_384)
    data = C.decode(bytes)
    ^bytes = C.encode(data)
    data
  end

  defp passed?(r) do
    r["elapsed_ms"] in 0..60_000 and r["cleanup"] == "released" and r["observed"] == r["expected"]
  end
end
