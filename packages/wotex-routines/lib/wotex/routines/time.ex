defmodule Wotex.Routines.Time do
  @moduledoc """
  Holds the current time for a calculation.

  Routines never read a clock. You read it and pass it in, so the same input always gives the
  same result.

  | Member | Value |
  | --- | --- |
  | `"format"` | `"wotex.routines.time@2"` |
  | `"epoch"` | An ID that changes when the computer restarts |
  | `"elapsed_ms"` | Milliseconds on the clock that only goes forward |
  | `"clock_generation"` | An ID for that clock |
  | `"utc_low_ms"`, `"utc_high_ms"` | UTC is between these two, or both are `nil` |
  | `"utc_generation"` | An ID for the UTC clock. Change it when the time is corrected. `nil` if UTC is unknown |

  UTC has two values because a clock is never exact. For example, with an error of at most
  50 ms, use the time minus 50 and plus 50.

  ## Which clock is used

  | For | Clock |
  | --- | --- |
  | Waits, delays, deadlines and countdowns | Elapsed |
  | Dates and times of a schedule, and the age of a source in UTC | UTC |

  A correction of UTC does not change a wait. A run that must start within a time window in
  UTC does notice it and expires. The reason is `"clock_changed"` for a new
  `"utc_generation"`, and `"window_closed"` if UTC is unknown or not completely inside the
  window.

  ## The first format

  Without `"format"` and `"utc_generation"`, you get the first version. It has one ID for both
  clocks, so a correction of UTC also stops waits. Use it only for runs that started with it.
  The two cannot be mixed, and a run keeps its format.

  This module cannot see whether the time is right.
  """

  alias Wotex.Routines.{Error, Limits, Validation}

  @fields ~w(epoch elapsed_ms clock_generation utc_low_ms utc_high_ms)
  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}

  @doc "Checks a time. Its earliest and latest UTC time are both given or both absent."
  @spec new(term(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def new(input, limits) do
    with {:ok, data, limits} <- Validation.admit(input, limits, __MODULE__),
         :ok <- fields(data),
         :ok <- Validation.text(data["epoch"], "/epoch"),
         :ok <- Validation.text(data["clock_generation"], "/clock_generation"),
         :ok <- Validation.integer(data["elapsed_ms"], limits, "/elapsed_ms", 0),
         :ok <- utc(data, limits),
         :ok <- utc_generation(data) do
      {:ok, %__MODULE__{data: data}}
    end
  end

  @doc "Revalidates time before projecting the complete coordinate."
  @spec to_map(term(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(time, limits) do
    with {:ok, time} <- new(time, limits), do: {:ok, time.data}
  end

  defp fields(%{"format" => "wotex.routines.time@2"} = data),
    do: Validation.fields(data, @fields ++ ~w(format utc_generation))

  defp fields(data), do: Validation.fields(data, @fields)

  defp utc_generation(%{
         "format" => "wotex.routines.time@2",
         "utc_low_ms" => nil,
         "utc_generation" => nil
       }),
       do: :ok

  defp utc_generation(%{"format" => "wotex.routines.time@2", "utc_low_ms" => nil}),
    do: Error.refusal(:invalid_clock_interval, "/utc_generation")

  defp utc_generation(%{"format" => "wotex.routines.time@2"} = data),
    do: Validation.text(data["utc_generation"], "/utc_generation")

  defp utc_generation(_), do: :ok

  defp utc(%{"utc_low_ms" => nil, "utc_high_ms" => nil}, _), do: :ok

  defp utc(data, limits) do
    with :ok <- Validation.integer(data["utc_low_ms"], limits, "/utc_low_ms"),
         :ok <- Validation.integer(data["utc_high_ms"], limits, "/utc_high_ms") do
      if data["utc_low_ms"] <= data["utc_high_ms"],
        do: :ok,
        else: Error.refusal(:invalid_clock_interval, "/utc_high_ms")
    end
  end
end
