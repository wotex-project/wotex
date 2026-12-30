defmodule Wotex.Directory.Timestamps do
  @moduledoc false

  alias Wotex.Directory.Error

  @doc "Checks a complete DateTime from a registration or clock before comparison."
  @spec valid?(term()) :: boolean()
  def valid?(%DateTime{
        calendar: calendar,
        year: year,
        month: month,
        day: day,
        hour: hour,
        minute: minute,
        second: second,
        microsecond: {fraction, precision},
        utc_offset: utc_offset,
        std_offset: std_offset,
        time_zone: zone,
        zone_abbr: abbr
      })
      when is_integer(year) and is_integer(month) and is_integer(day) and
             is_integer(utc_offset) and is_integer(std_offset) and is_binary(zone) and
             is_binary(abbr) and is_atom(calendar) do
    date?(calendar, year, month, day) and
      time?(hour, minute, second, fraction, precision)
  end

  def valid?(_), do: false

  defp time?(hour, minute, second, fraction, precision)
       when is_integer(hour) and is_integer(minute) and is_integer(second) and
              fraction in 0..999_999 and precision in 0..6 do
    Calendar.ISO.valid_time?(hour, minute, second, {fraction, precision})
  end

  defp time?(_, _, _, _, _), do: false

  defp date?(Calendar.ISO, year, month, day), do: Calendar.ISO.valid_date?(year, month, day)

  defp date?(calendar, year, month, day) do
    function_exported?(calendar, :valid_date?, 3) and
      function_exported?(calendar, :naive_datetime_to_iso_days, 7) and
      calendar.valid_date?(year, month, day) == true
  end

  @doc "Refuses a retrieval or modification time earlier than the stored modification."
  @spec check_order(DateTime.t(), DateTime.t(), atom()) :: :ok | {:error, Error.t()}
  def check_order(modified, now, operation) do
    if DateTime.compare(now, modified) == :lt do
      {:error, Error.new(:clock_regression, :clock, operation)}
    else
      :ok
    end
  end
end
