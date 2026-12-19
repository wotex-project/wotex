defmodule Wotex.Routines.OccurrenceProvider do
  @moduledoc false

  alias Wotex.Routines.{Error, Limits}

  @naive_keys Enum.sort(Map.keys(struct(NaiveDateTime)))
  @utc_keys Enum.sort(Map.keys(struct(DateTime)))

  @doc false
  @spec database?(term(), Limits.t()) :: boolean()
  def database?(database, _) when is_atom(database),
    do:
      Code.ensure_loaded?(database) and
        function_exported?(database, :time_zone_periods_from_wall_datetime, 2) and
        function_exported?(database, :time_zone_period_from_utc_iso_days, 2)

  def database?(
        %{__struct__: ExBooking.TimeZoneProvider, module: module, context: context} = provider,
        limits
      )
      when is_atom(module) and is_binary(context) do
    arguments = [provider]

    byte_size(context) <= min(1_048_576, limits.data["max_bytes"]) and
      apply(ExBooking.TimeZoneProvider, :valid?, arguments) === true
  rescue
    _ -> false
  catch
    _, _ -> false
  end

  def database?(_, _), do: false

  @doc false
  @spec list_bound(term(), non_neg_integer()) :: :ok | {:error, Error.t()}
  def list_bound([], _), do: :ok
  def list_bound([_ | tail], remaining) when remaining > 0, do: list_bound(tail, remaining - 1)
  def list_bound(_, _), do: Error.refusal(:producer_contract_error)

  @doc false
  @spec coordinates?(term(), term()) :: boolean()
  def coordinates?(nominal, utc) do
    native?(nominal, NaiveDateTime, @naive_keys) and
      native?(utc, DateTime, @utc_keys) and utc.time_zone == "Etc/UTC" and
      utc.utc_offset === 0 and utc.std_offset === 0 and text?(utc.zone_abbr)
  end

  defp native?(value, module, keys) do
    is_struct(value, module) and map_size(value) == length(keys) and
      Enum.sort(Map.keys(value)) == keys and value.calendar == Calendar.ISO and
      value.year in 0..9999 and exact_fraction?(value.microsecond) and
      match?({:ok, _}, Date.new(value.year, value.month, value.day)) and
      match?({:ok, _}, Elixir.Time.new(value.hour, value.minute, value.second, value.microsecond))
  end

  # Time.new/4 accepts significant digits that ISO formatting would discard.
  defp exact_fraction?({micros, precision})
       when micros in 0..999_999 and precision in 0..6,
       do: rem(micros, Integer.pow(10, 6 - precision)) == 0

  defp exact_fraction?(_), do: false

  defp text?(value), do: is_binary(value) and byte_size(value) <= 256 and String.valid?(value)
end
