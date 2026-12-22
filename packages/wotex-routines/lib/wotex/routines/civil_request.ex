defmodule Wotex.Routines.CivilRequest do
  @moduledoc """
  Asks for the due times of a local-time schedule, such as "every weekday at 7:00".

  Create one with `new/4` and pass it to `Wotex.Routines.Civil.page/3`. The query has four
  members, and none has a default:

  | Member | Value |
  | --- | --- |
  | `"first_date"` | The first local date, as `YYYY-MM-DD` |
  | `"days"` | How many days, from 1 to 366 |
  | `"from"` | The start in UTC, included |
  | `"until"` | The end in UTC, not included |

  A due time must be on one of those dates *and* between the two times. `"from"` and
  `"until"` need an offset and may have at most microseconds. Years are 0000 to 9999.

  The time zone database is a `Calendar.TimeZoneDatabase` module or a fixed
  `ExBooking.TimeZoneProvider` value of at most 1 MiB. It is never taken from the
  application configuration. A fixed value is safer: a module can give other answers after
  an update.

  Creating a request calculates nothing. `current/2` checks an existing request again.
  """

  alias Wotex.Routines.{Error, Limits, OccurrenceProvider, Schedule, Validation}

  @enforce_keys [:schedule, :query, :database]
  defstruct [:schedule, :query, :database]

  @type t :: %__MODULE__{schedule: map(), query: map(), database: module() | map()}

  @doc """
  Checks the complete civil schedule, finite query and selected database.

  Query keys are `first_date` (ISO date), `days` (1–366), `from` and `until`
  (offset-bearing ISO timestamps). The complete local span and normalized UTC
  endpoints stay in years 0000–9999. Unknown fields, reversed horizons and
  invalid native providers refuse. Provider contexts also obey `limits.max_bytes`.
  """
  @spec new(term(), term(), term(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def new(schedule, query, database, limits) do
    with {:ok, limits} <- Limits.new(limits),
         {:ok, schedule} <- Schedule.to_map(schedule, limits),
         true <- schedule["kind"] == "civil",
         {:ok, query} <- query(query, limits),
         true <- OccurrenceProvider.database?(database, limits) do
      {:ok, %__MODULE__{schedule: schedule, query: query, database: database}}
    else
      false -> Error.refusal(:invalid_civil_request)
      error -> error
    end
  end

  @doc "Reconstructs all retained arguments and rejects extra or missing native fields."
  @spec current(term(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def current(%__MODULE__{schedule: schedule, query: query, database: database} = request, limits)
      when map_size(request) == 4,
      do: new(schedule, query, database, limits)

  def current(_, _), do: Error.refusal(:invalid_civil_request)

  defp query(input, limits) do
    with {:ok, data, limits} <- Validation.admit(input, limits, nil),
         :ok <- Validation.fields(data, ~w(first_date days from until)),
         {:ok, date} <- date(data["first_date"]),
         :ok <- Validation.integer(data["days"], limits, "/days", 1),
         true <- data["days"] <= 366 and Date.diff(~D[9999-12-31], date) >= data["days"] - 1,
         {:ok, from} <- Validation.instant(data["from"], "/from"),
         {:ok, until} <- Validation.instant(data["until"], "/until"),
         true <- DateTime.compare(from, until) == :lt do
      {:ok, %{data | "from" => DateTime.to_iso8601(from), "until" => DateTime.to_iso8601(until)}}
    else
      false -> Error.refusal(:invalid_civil_query)
      {:error, %Error{code: :invalid_timestamp}} -> Error.refusal(:invalid_civil_query)
      error -> error
    end
  end

  defp date(value) when is_binary(value) and byte_size(value) == 10 do
    case Date.from_iso8601(value) do
      {:ok, %{year: year} = date} when year in 0..9999 -> {:ok, date}
      _ -> Error.refusal(:invalid_civil_query)
    end
  end

  defp date(_), do: Error.refusal(:invalid_civil_query)
end
