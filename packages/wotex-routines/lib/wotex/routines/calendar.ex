defmodule Wotex.Routines.Calendar do
  @moduledoc """
  Calculates when a routine is due from a recurring calendar rule (RRULE).

  Create a `Wotex.Routines.CalendarRequest` and pass it to `page/3`. A page has up to 1,024
  due times; its cursor gives you the next page. Use `event/6` to turn a due time into an
  event for `Wotex.Routines.Kernel.advance/7`.

  This needs the optional ExBooking package. For "every day at 7:00", the simpler
  `Wotex.Routines.Civil` is enough.

  | Error | Cause |
  | --- | --- |
  | `:recurrence_unavailable` | ExBooking is missing or too old |
  | `:recurrence_work_bound` | More than 100,000 steps, or your lower limit |
  | `:recurrence_refused` | ExBooking did not accept the rule |
  | `:producer_contract_error` | ExBooking or your time zone database failed |
  | `:missing_utc_basis` | `time@2` without a known UTC time |

  Every due time keeps its identity and its place in the series, so you can save it to
  prevent a second run. Times are never rounded; a fraction of a millisecond is an error.

  `to_map/2` and `event/6` calculate the page again and compare. If the rule, the time zone
  data or the UTC clock changed, they refuse the old page. With `time@2`, a restart of the
  elapsed clock does not matter.

  The cursor cannot be saved as JSON. To continue after a restart, make a new request.
  """

  alias Wotex.Routines.{
    CalendarCursor,
    CalendarPage,
    CalendarRequest,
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

  @doc "Calls the public original-occurrence facade with explicit finite bounds, database and continuation."
  @spec page(term(), term(), Limits.t()) :: {:ok, CalendarPage.t()} | {:error, Error.t()}
  def page(request, time, limits) do
    with {:ok, limits} <- Limits.new(limits),
         {:ok, time} <- Time.to_map(time, limits),
         :ok <- ClockBasis.require_utc(time),
         {:ok, request} <- CalendarRequest.current(request, limits),
         {:ok, digest} <- basis(request, time, limits),
         {:ok, cursor} <- cursor(request.cursor, digest, time),
         {:ok, start} <- start(request),
         {:ok, from, _} <- DateTime.from_iso8601(request.query["from"]),
         {:ok, until, _} <- DateTime.from_iso8601(request.query["until"]),
         {:ok, raw} <- enumerate(request, start, from, until, cursor),
         {:ok, occurrences} <- project(raw, request, time, limits),
         {:ok, next_cursor} <- next_cursor(raw, digest, time) do
      result = %CalendarPage{
        request: request,
        time: time,
        occurrences: occurrences,
        next_cursor: next_cursor
      }

      with :ok <- Validation.bounded(wire(result), limits), do: {:ok, result}
    end
  end

  @doc "Regenerates complete retained input before projecting occurrences and has_more; opaque cursors have no wire codec."
  @spec to_map(term(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(page, limits) do
    with {:ok, page} <- current(page, limits), do: {:ok, wire(page)}
  end

  @doc "Regenerates the page and matches an exact occurrence, current clock projection and compiled schedule basis."
  @spec event(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, Event.t()} | {:error, Error.t()}
  def event(page, occurrence, program, time, profile, limits) do
    with {:ok, page} <- current(page, limits),
         do: DueOccurrence.event(page, occurrence, program, time, profile, limits)
  end

  defp current(%CalendarPage{request: _, time: _, occurrences: _, next_cursor: _} = page, limits)
       when map_size(page) == 5 do
    with {:ok, limits} <- Limits.new(limits),
         :ok <- Validation.bounded(wire(page), limits),
         {:ok, rebuilt} <- page(page.request, page.time, limits) do
      if rebuilt === page, do: {:ok, rebuilt}, else: Error.refusal(:stale_calendar_page)
    end
  end

  defp current(_, _), do: Error.refusal(:invalid_calendar_page)
  defp wire(page), do: %{"occurrences" => page.occurrences, "has_more" => page.next_cursor != nil}

  defp basis(request, time, limits) do
    Validation.hash(
      ClockBasis.bind_format(
        %{
          "schedule_digest" => request.schedule["definition_digest"],
          "horizon" => Map.take(request.query, ~w(from until)),
          "database" => database_basis(request.database)
        },
        time
      ),
      limits
    )
  end

  defp database_basis(database) when is_atom(database), do: Atom.to_string(database)

  defp database_basis(%{module: module, context: context}) do
    %{
      "provider" => "ExBooking.TimeZoneProvider",
      "module" => Atom.to_string(module),
      "context_digest" => "sha256:" <> Base.encode16(:crypto.hash(:sha256, context), case: :lower)
    }
  end

  defp cursor(nil, _, _), do: {:ok, nil}

  defp cursor(cursor, digest, time) do
    if cursor.basis_digest == digest and cursor.clock_generation == ClockBasis.utc_generation(time),
      do: {:ok, cursor.producer_cursor},
      else: Error.refusal(:stale_calendar_cursor)
  end

  defp start(request) do
    with {:ok, utc, supplied_offset} <- DateTime.from_iso8601(request.schedule["dtstart"]),
         {:ok, local} <- localize(utc, request.schedule["time_zone"], request.database),
         true <- local.utc_offset + local.std_offset === supplied_offset do
      {:ok, local}
    else
      _ -> Error.refusal(:invalid_calendar_start)
    end
  rescue
    _ -> Error.refusal(:invalid_calendar_start)
  catch
    _, _ -> Error.refusal(:invalid_calendar_start)
  end

  defp localize(utc, zone, database) when is_atom(database),
    do: DateTime.shift_zone(utc, zone, database)

  defp localize(utc, zone, provider) do
    arguments = [utc, zone, provider]
    apply(ExBooking.TimeZoneProvider, :shift_zone, arguments)
  end

  defp enumerate(request, start, from, until, cursor) do
    options = [
      from: from,
      until: until,
      limit: request.query["limit"],
      work_limit: request.query["work_limit"],
      cursor: cursor,
      time_zone_database: request.database,
      time_zone_basis: request.schedule["time_zone_basis"]
    ]

    arguments = [request.schedule["rule"], start, options]
    producer_result(apply(ExBooking, :occurrences, arguments))
  rescue
    error in UndefinedFunctionError ->
      if error.module == ExBooking and error.function == :occurrences and error.arity == 3,
        do: Error.refusal(:recurrence_unavailable),
        else: Error.refusal(:producer_contract_error)

    _ ->
      Error.refusal(:producer_contract_error)
  catch
    _, _ -> Error.refusal(:producer_contract_error)
  end

  defp producer_result(
         {:ok, %{__struct__: ExBooking.OccurrencePage, occurrences: _, next_cursor: _} = page}
       )
       when map_size(page) == 3,
       do: {:ok, page}

  defp producer_result({:error, {:limit, :occurrences, :work}}),
    do: Error.refusal(:recurrence_work_bound)

  defp producer_result({:error, {:stale, :occurrences, :cursor_basis}}),
    do: Error.refusal(:stale_calendar_cursor)

  defp producer_result({:error, _}), do: Error.refusal(:recurrence_refused)
  defp producer_result(_), do: Error.refusal(:producer_contract_error)

  defp project(raw, request, time, limits) do
    with :ok <- OccurrenceProvider.list_bound(raw.occurrences, request.query["limit"]) do
      Enum.reduce_while(raw.occurrences, {:ok, []}, fn value, {:ok, values} ->
        case occurrence(value, request.schedule, time, limits) do
          {:ok, value} -> {:cont, {:ok, [value | values]}}
          error -> {:halt, error}
        end
      end)
      |> ordered(request.query)
    end
  end

  defp ordered({:ok, values}, query) do
    values = Enum.reverse(values)
    {:ok, from, _} = DateTime.from_iso8601(query["from"])
    {:ok, until, _} = DateTime.from_iso8601(query["until"])
    bounds = {DateTime.to_unix(from, :microsecond), DateTime.to_unix(until, :microsecond)}
    if ordered?(values, bounds), do: {:ok, values}, else: Error.refusal(:producer_contract_error)
  end

  defp ordered(error, _), do: error

  defp ordered?(values, {from, until}) do
    instants = Enum.map(values, &(&1["due_ms"] * 1000))
    ordinals = Enum.map(values, & &1["ordinal"])

    Enum.all?(instants, &(&1 >= from and &1 < until)) and
      increasing?(instants) and increasing?(ordinals)
  end

  defp increasing?(values) do
    values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.all?(fn [left, right] -> left < right end)
  end

  defp occurrence(%{__struct__: ExBooking.Occurrence} = raw, schedule, time, limits)
       when map_size(raw) == 5 do
    with :ok <- coordinates(raw),
         :ok <- Validation.integer(raw.ordinal, limits, "/ordinal", 1),
         :ok <-
           Validation.choice(raw.resolution, [:unique, :first_fold, :second_fold], "/resolution") do
      extra = %{"ordinal" => raw.ordinal, "resolution" => Atom.to_string(raw.resolution)}
      DueOccurrence.project(raw, extra, schedule, time, limits)
    else
      error -> error
    end
  rescue
    _ -> Error.refusal(:producer_contract_error)
  end

  defp occurrence(_, _, _, _), do: Error.refusal(:producer_contract_error)

  defp coordinates(raw) do
    cond do
      not OccurrenceProvider.coordinates?(raw.nominal, raw.starts_at) ->
        Error.refusal(:producer_contract_error)

      rem(elem(raw.starts_at.microsecond, 0), 1000) != 0 ->
        Error.refusal(:unsupported_temporal_precision)

      elem(raw.starts_at.microsecond, 0) != elem(raw.nominal.microsecond, 0) ->
        Error.refusal(:producer_contract_error)

      true ->
        :ok
    end
  end

  defp next_cursor(%{next_cursor: nil}, _, _), do: {:ok, nil}

  defp next_cursor(%{next_cursor: %{__struct__: ExBooking.OccurrenceCursor} = cursor}, digest, time)
       when map_size(cursor) == 4 do
    {:ok,
     %CalendarCursor{
       basis_digest: digest,
       clock_generation: ClockBasis.utc_generation(time),
       producer_cursor: cursor
     }}
  end

  defp next_cursor(_, _, _), do: Error.refusal(:producer_contract_error)
end
