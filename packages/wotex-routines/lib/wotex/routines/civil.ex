defmodule Wotex.Routines.Civil do
  @moduledoc """
  Calculates when a routine is due, from local dates and times such as "every day at 7:00".

  Create a `Wotex.Routines.CivilRequest` and pass it to `page/3`. The result has every due
  time between the dates that you asked for, at most 732. It says nothing about later dates,
  so ask again for those. Use `event/6` to turn one of them into an event for
  `Wotex.Routines.Kernel.advance/7`.

  The calculation needs the optional ExBooking package. For a fixed time or interval, use
  `Wotex.Routines.Temporal`; for recurring calendar rules, use `Wotex.Routines.Calendar`.

  | Error | Cause |
  | --- | --- |
  | `:civil_unavailable` | ExBooking is missing or too old |
  | `:civil_work_bound` | More than 732 candidates; ask for fewer days |
  | `:civil_refused` | ExBooking did not accept the request |
  | `:producer_contract_error` | ExBooking or your time zone database failed |
  | `:missing_utc_basis` | `time@2` without a known UTC time |

  You get all results or an error, never a part of them.

  ## When the clock changes

  A local time can be missing or happen twice. The request says what to do then. A time
  that happens twice is named `"first_fold"` or `"second_fold"`; rare further ones are
  `["fold", 3]` and up. These names do not change if other results are filtered out.

  Times are never moved or rounded. A time with a fraction of a millisecond is an error.
  Offsets can have up to 93,599 seconds for each part, and a total of -89,999 to 93,599.

  ## The same time is recognised again

  Every due time has an identity. It depends on the schedule, the local time and the time
  zone database, not on the dates that you asked for. Two requests that overlap therefore
  give the same identity, and you can save it to prevent a second run. For a database with
  its own data, the identity has a SHA-256 digest of that data.

  `to_map/2` and `event/6` calculate the page again and compare, so a changed page is
  refused. With `time@2`, only a new UTC clock makes a page out of date.
  """

  alias Wotex.Routines.{
    CivilPage,
    CivilRequest,
    ClockBasis,
    DueOccurrence,
    Error,
    Event,
    Limits,
    OccurrenceProvider,
    Profile,
    Time,
    Validation
  }

  @doc """
  Returns the complete finite civil result or a payload-free refusal.

  At most 732 original points are accepted, with strict UTC order and the
  caller's complete output Limits. No partial page or continuation is returned.
  The selected producer may refuse unavailable; no alternate calculation runs.
  """
  @spec page(term(), term(), Limits.t()) :: {:ok, CivilPage.t()} | {:error, Error.t()}
  def page(request, time, limits) do
    with {:ok, limits} <- Limits.new(limits),
         {:ok, time} <- Time.to_map(time, limits),
         :ok <- ClockBasis.require_utc(time),
         {:ok, request} <- CivilRequest.current(request, limits),
         {:ok, database_basis} <- database_basis(request.database, limits),
         {:ok, raw} <- enumerate(request),
         {:ok, occurrences} <- project(raw, request, time, database_basis, limits),
         :ok <- Validation.bounded(%{"occurrences" => occurrences}, limits) do
      {:ok, %CivilPage{request: request, time: time, occurrences: occurrences}}
    end
  end

  @doc "Regenerates a native page before returning the closed occurrences-only JSON projection."
  @spec to_map(term(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(page, limits) do
    with {:ok, page} <- current(page, limits), do: {:ok, wire(page)}
  end

  @doc """
  Binds an exact regenerated member to a matching compiled due trigger.

  The current Time must retain the page's clock generation. A changed query
  can calculate the same original again, but a forged page, stale projection or
  different compiled schedule cannot create a checked Event.
  """
  @spec event(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, Event.t()} | {:error, Error.t()}
  def event(page, occurrence, program, time, profile, limits) do
    with {:ok, page} <- current(page, limits),
         do: DueOccurrence.event(page, occurrence, program, time, profile, limits)
  end

  defp current(%CivilPage{request: request, time: time, occurrences: _} = value, limits)
       when map_size(value) == 4 do
    with {:ok, limits} <- Limits.new(limits),
         :ok <- Validation.bounded(wire(value), limits),
         {:ok, rebuilt} <- page(request, time, limits) do
      if rebuilt === value, do: {:ok, rebuilt}, else: Error.refusal(:stale_civil_page)
    end
  end

  defp current(_, _), do: Error.refusal(:invalid_civil_page)
  defp wire(value), do: %{"occurrences" => value.occurrences}

  defp database_basis(database, limits) when is_atom(database),
    do: Validation.hash(Atom.to_string(database), limits)

  defp database_basis(%{module: module, context: context}, limits) do
    Validation.hash(
      %{
        "kind" => "ExBooking.TimeZoneProvider",
        "module" => Atom.to_string(module),
        "context_digest" => "sha256:" <> Base.encode16(:crypto.hash(:sha256, context), case: :lower)
      },
      limits
    )
  end

  defp enumerate(request) do
    {:ok, time} = Elixir.Time.from_iso8601(request.schedule["time"])
    {:ok, date} = Date.from_iso8601(request.query["first_date"])
    {:ok, from, _} = DateTime.from_iso8601(request.query["from"])
    {:ok, until, _} = DateTime.from_iso8601(request.query["until"])

    opts = [
      days: request.query["days"],
      weekdays: request.schedule["weekdays"],
      from: from,
      until: until,
      time_zone: request.schedule["time_zone"],
      time_zone_database: request.database,
      gap_policy: gap_policy(request.schedule["gap_policy"]),
      fold_policy: fold_policy(request.schedule["fold_policy"])
    ]

    arguments = [time, date, opts]

    case apply(ExBooking, :civil_occurrences, arguments) do
      {:ok, values} -> {:ok, values}
      {:error, {:limit, :civil_occurrences, :work}} -> Error.refusal(:civil_work_bound)
      {:error, _} -> Error.refusal(:civil_refused)
      _ -> Error.refusal(:producer_contract_error)
    end
  rescue
    error in UndefinedFunctionError ->
      if error.module == ExBooking and error.function == :civil_occurrences and error.arity == 3,
        do: Error.refusal(:civil_unavailable),
        else: Error.refusal(:producer_contract_error)

    _ ->
      Error.refusal(:producer_contract_error)
  catch
    _, _ -> Error.refusal(:producer_contract_error)
  end

  defp gap_policy("skip"), do: :skip
  defp gap_policy("reject"), do: :reject
  defp fold_policy("first"), do: :first
  defp fold_policy("second"), do: :second
  defp fold_policy("both"), do: :both
  defp fold_policy("reject"), do: :reject

  defp project(raw, request, time, database_basis, limits) do
    with :ok <- OccurrenceProvider.list_bound(raw, 732) do
      Enum.reduce_while(raw, {:ok, []}, fn value, {:ok, points} ->
        case occurrence(value, request, time, database_basis, limits) do
          {:ok, point} -> {:cont, {:ok, [point | points]}}
          error -> {:halt, error}
        end
      end)
      |> ordered()
    end
  end

  defp occurrence(%{__struct__: ExBooking.CivilOccurrence} = raw, request, time, basis, limits)
       when map_size(raw) == 4 do
    with :ok <- coordinates(raw, request) do
      extra = %{"resolution" => resolution_wire(raw.resolution), "database_basis" => basis}
      DueOccurrence.project(raw, extra, request.schedule, time, limits)
    end
  rescue
    _ -> Error.refusal(:producer_contract_error)
  end

  defp occurrence(_, _, _, _, _), do: Error.refusal(:producer_contract_error)

  defp coordinates(raw, request) do
    if OccurrenceProvider.coordinates?(raw.nominal, raw.starts_at) do
      selected_coordinate(raw, request)
    else
      Error.refusal(:producer_contract_error)
    end
  end

  defp selected_coordinate(raw, request) do
    {:ok, first} = Date.from_iso8601(request.query["first_date"])
    date = NaiveDateTime.to_date(raw.nominal)
    {:ok, from, _} = DateTime.from_iso8601(request.query["from"])
    {:ok, until, _} = DateTime.from_iso8601(request.query["until"])

    cond do
      rem(elem(raw.starts_at.microsecond, 0), 1000) != 0 ->
        Error.refusal(:unsupported_temporal_precision)

      raw.nominal.microsecond != {0, 0} or raw.starts_at.microsecond != {0, 0} ->
        Error.refusal(:producer_contract_error)

      Date.diff(date, first) not in 0..(request.query["days"] - 1) or
        Date.day_of_week(date) not in request.schedule["weekdays"] or
        Elixir.Time.to_iso8601(NaiveDateTime.to_time(raw.nominal)) != request.schedule["time"] or
        DateTime.compare(raw.starts_at, from) == :lt or
        DateTime.compare(raw.starts_at, until) != :lt or
          not selected_resolution?(raw.resolution, request.schedule["fold_policy"]) ->
        Error.refusal(:producer_contract_error)

      true ->
        :ok
    end
  end

  defp selected_resolution?(:unique, _), do: true
  defp selected_resolution?(:first_fold, policy), do: policy in ["first", "both"]
  defp selected_resolution?(:second_fold, policy), do: policy in ["second", "both"]
  defp selected_resolution?({:fold, index}, "both") when index in 3..732, do: true
  defp selected_resolution?(_, _), do: false

  defp resolution_wire({:fold, index}), do: ["fold", index]
  defp resolution_wire(value), do: Atom.to_string(value)

  defp ordered({:ok, points}) do
    points = Enum.reverse(points)

    increasing? =
      points
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.all?(fn [a, b] -> a["due_ms"] < b["due_ms"] end)

    if increasing? and fold_positions?(points, %{}),
      do: {:ok, points},
      else: Error.refusal(:producer_contract_error)
  end

  defp ordered(error), do: error

  defp fold_positions?([], _), do: true

  defp fold_positions?([point | rest], seen) do
    nominal = point["nominal"]
    position = fold_position(point["resolution"])
    previous = Map.get(seen, nominal)

    (is_nil(previous) or
       (is_integer(previous) and is_integer(position) and previous < position)) and
      fold_positions?(rest, Map.put(seen, nominal, position))
  end

  defp fold_position("unique"), do: :unique
  defp fold_position("first_fold"), do: 1
  defp fold_position("second_fold"), do: 2
  defp fold_position(["fold", index]), do: index
end
