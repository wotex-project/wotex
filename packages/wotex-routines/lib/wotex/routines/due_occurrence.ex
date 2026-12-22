defmodule Wotex.Routines.DueOccurrence do
  @moduledoc false

  # Shared by the calendar and civil adapters: turns one producer occurrence into
  # a due-event descriptor, and later turns that descriptor into a checked Event.

  alias Wotex.Routines.{
    ClockBasis,
    Compiler,
    Error,
    Event,
    Limits,
    Profile,
    Time,
    Validation
  }

  @doc false
  @spec project(map(), map(), map(), map(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def project(raw, extra, schedule, time, limits) do
    due = DateTime.to_unix(raw.starts_at, :millisecond)

    coordinate =
      Map.merge(extra, %{
        "due_ms" => due,
        "nominal" => NaiveDateTime.to_iso8601(raw.nominal),
        "starts_at" => DateTime.to_iso8601(raw.starts_at),
        "schedule_digest" => schedule["definition_digest"],
        "time_zone_basis" => schedule["time_zone_basis"],
        "producer_basis" => schedule["producer_basis"]
      })

    with :ok <- Validation.integer(due, limits, "/due_ms"),
         :ok <- Validation.integer(due + schedule["late_window_ms"], limits, "/window"),
         {:ok, original} <- Validation.hash(coordinate, limits) do
      descriptor = %{
        "kind" => "due",
        "original" => original,
        "schedule_id" => schedule["schedule_id"],
        "schedule_basis" => schedule["definition_digest"],
        "due_ms" => due,
        "late_window_ms" => schedule["late_window_ms"],
        "clock_generation" => ClockBasis.utc_generation(time),
        "time_zone_basis" => schedule["time_zone_basis"]
      }

      {:ok, Map.merge(coordinate, %{"original" => original, "event" => descriptor})}
    end
  end

  @doc false
  @spec event(map(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, Event.t()} | {:error, Error.t()}
  def event(page, occurrence, program, time, profile, limits) do
    with {:ok, occurrence, _} <- Validation.admit(occurrence, limits, nil),
         {:ok, program} <- Compiler.to_map(program, profile, limits),
         {:ok, time} <- Time.to_map(time, limits),
         true <-
           occurrence in page.occurrences and
             ClockBasis.utc_projection(time) == ClockBasis.utc_projection(page.time),
         :ok <- matches(program["ir"]["trigger"], page.request.schedule) do
      Event.new(Map.put(occurrence["event"], "program_digest", program["ir_digest"]), limits)
    else
      false -> Error.refusal(:stale_temporal_projection)
      error -> error
    end
  end

  defp matches(trigger, schedule) do
    if trigger["kind"] == "due" and trigger["schedule_id"] == schedule["schedule_id"] and
         trigger["schedule_basis"] == schedule["definition_digest"],
       do: :ok,
       else: Error.refusal(:schedule_program_mismatch)
  end
end
