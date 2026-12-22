defmodule Wotex.Routines.Kernel do
  @moduledoc """
  Moves a routine one step forward and says which Actions it proposes.

  Call `advance/7` for every event: a report, a due time, or an answer about an Action
  that was proposed before. It checks every input, does the work and returns a result. It
  does not send anything, read a clock or save anything.

  ## What you pass in

  `prior` is the state from the last call, as a map with exactly these members:

  | Member | Value |
  | --- | --- |
  | `"original"` | The run that this event belongs to, or `nil` for a new run |
  | `"busy"` | Another run of this routine that is not finished, or `nil` |
  | `"edge"` | The `"edge"` from the last result, or `nil` the first time |

  The kernel cannot know whether an event is new. If you pass `nil` for a run that already
  exists, the same Action can be proposed twice. Look it up in your storage first.

  ## What you get back

  | Member | Value |
  | --- | --- |
  | `"proposals"` | Actions that can be done now, in order |
  | `"run"` | The run, or `nil` if nothing started |
  | `"edge"` | What to remember about the trigger |
  | `"outcome"` | `"no-edge"`, `"skipped-busy"`, or the status of the run |
  | `"basis"` | The inputs that led to this result |

  Save the complete result *before* you act on a proposal, also when there is no run. A
  proposal appears only once. A step that was proposed before stays in the run and is not
  proposed again. Calculating a result again is not a reason to do an Action again.

  ## Events for a run that exists

  - `"admission"`, `"handoff"` and `"result"` record how far an Action is. An answer from a
    device does not finish a step that waits for a matching report.
  - `"satisfied"` finishes a Property write because a current fact already shows the wanted
    value. The fact must pass the normal checks of source, age, unit and value. The Action
    is then recorded as `"matched"`, not as sent.
  - `"resume"` calculates the run again with the current facts and time. It creates no run
    and does not count as a report.

  The same event twice gives the same receipt. If the run has ended, it is returned
  unchanged.

  | Error | Cause |
  | --- | --- |
  | `:missing_original` | The event belongs to a run that is not in `"original"` |
  | `:conflicting_receipt` | A different event for a step that already has this receipt |
  | `:out_of_order_receipt` | The step has ended or was already handed over |
  | `:clock_format_mismatch` | The run started with another version of `Wotex.Routines.Time` |

  ## Time

  A run keeps the time format that it started with. With `time@2`, waits and deadlines use
  the elapsed clock, so a correction of the calendar clock does not change them. Only a run
  with a time window in UTC is affected: it expires with the reason `"clock_changed"` or
  `"window_closed"`.

  When a run expires or is cancelled, steps that were not sent yet are stopped. Actions
  that were sent are not undone.
  """

  alias Wotex.Routines.{
    ClockBasis,
    Compiler,
    Edge,
    Error,
    Event,
    Execution,
    ExecutionPrior,
    ExecutionTree,
    Limits,
    ObservationView,
    Profile,
    Receipt,
    Run,
    Satisfaction,
    Snapshot,
    Time,
    Validation
  }

  @terminal ~w(partial completed refused failed unknown cancelled expired)
  @due ~w(schedule_id schedule_basis due_ms late_window_ms clock_generation time_zone_basis)
  @elapsed ~w(schedule_id schedule_basis due_elapsed_ms late_window_ms epoch clock_generation time_basis)

  @doc "Checks complete inputs and advances one original without performing or authorizing any effect."
  @spec advance(term(), term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def advance(program, event, snapshot, time, prior, profile, limits) do
    with {:ok, profile} <- Profile.new(profile),
         {:ok, limits} <- Limits.new(limits),
         {:ok, program} <- Compiler.to_map(program, profile, limits),
         {:ok, event} <- Event.to_map(event, limits),
         {:ok, snapshot} <- Snapshot.for_program(snapshot, program, profile, limits),
         {:ok, time} <- Time.to_map(time, limits),
         {:ok, prior} <- ExecutionPrior.for_program(prior, program, limits),
         :ok <- correspondence(program, event, snapshot, prior, time),
         {:ok, edge} <- edge(program, event, snapshot, time, prior, limits),
         {:ok, run, proposals, outcome} <-
           transition(program, event, snapshot, time, prior, edge, profile, limits) do
      result = %{
        "run" => run,
        "proposals" => proposals,
        "outcome" => outcome,
        "edge" => edge["edge"],
        "basis" => %{
          "program_digest" => program["ir_digest"],
          "source_digest" => program["source_digest"],
          "compiler_basis" => program["context"]["compiler_basis"],
          "event" => event,
          "prior" => prior,
          "snapshot" => snapshot,
          "time" => time
        }
      }

      with :ok <- checked_run(run, program, limits),
           :ok <- Validation.bounded(result, limits) do
        {:ok, result}
      end
    end
  end

  defp checked_run(nil, _, _), do: :ok

  defp checked_run(run, program, limits) do
    case Run.for_program(run, program, limits) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  defp edge(program, %{"kind" => "fact"} = event, snapshot, time, prior, limits),
    do: Edge.advance_checked(program, event, snapshot, time, prior["edge"], limits)

  defp edge(_, _, _, _, prior, _), do: {:ok, %{"edge" => prior["edge"], "eligible" => true}}

  defp correspondence(program, event, snapshot, prior, time) do
    with :ok <- correspondence(program, event, snapshot, prior) do
      matching_time(prior["original"], time)
    end
  end

  defp matching_time(nil, _), do: :ok

  defp matching_time(run, time) do
    if Map.get(run, "time_format", "wotex.routines.time@1") == ClockBasis.format(time),
      do: :ok,
      else: Error.refusal(:clock_format_mismatch)
  end

  defp correspondence(program, event, snapshot, prior) do
    cond do
      program["ir_digest"] != event["program_digest"] ->
        Error.refusal(:foreign_event)

      event["kind"] in ~w(resume satisfied) and prior["original"] == nil ->
        Error.refusal(:missing_original)

      program["ir_digest"] not in snapshot["active_programs"] and prior["original"] == nil ->
        Error.refusal(:inactive_program)

      prior["original"] != nil and prior["original"]["original"] != event["original"] ->
        Error.refusal(:foreign_original)

      prior["original"] == nil and prior["busy"] != nil and
          prior["busy"]["original"] == event["original"] ->
        Error.refusal(:missing_original)

      true ->
        :ok
    end
  end

  defp transition(program, event, snapshot, time, prior, edge, profile, limits) do
    cond do
      prior["original"] != nil ->
        continue(prior["original"], program, event, snapshot, time, profile, limits)

      event["kind"] in ~w(admission handoff result cancel resume satisfied) ->
        Error.refusal(:missing_original)

      not edge["eligible"] ->
        {:ok, nil, [], "no-edge"}

      busy?(prior["busy"], event) ->
        {:ok, nil, [], "skipped-busy"}

      true ->
        begin(program, event, snapshot, time, profile, limits)
    end
  end

  defp busy?(nil, _), do: false

  defp busy?(busy, event),
    do: busy["status"] not in @terminal and busy["original"] != event["original"]

  defp begin(program, event, snapshot, time, profile, limits) do
    format =
      if ClockBasis.format(time) == "wotex.routines.time@2",
        do: "wotex.routines.run@2",
        else: "wotex.routines.run@1"

    with :ok <- trigger(program["ir"]["trigger"], event),
         :ok <-
           Validation.integer(time["elapsed_ms"] + program["ir"]["run_ms"], limits, "/deadline_ms"),
         {:ok, steps} <- ExecutionTree.records(program, event["original"], limits, format) do
      run = %{
        "format" => format,
        "original" => event["original"],
        "program_digest" => program["ir_digest"],
        "source_digest" => program["source_digest"],
        "compiler_basis" => program["context"]["compiler_basis"],
        "epoch" => time["epoch"],
        "clock_generation" => time["clock_generation"],
        "start_ms" => time["elapsed_ms"],
        "last_ms" => time["elapsed_ms"],
        "deadline_ms" => time["elapsed_ms"] + program["ir"]["run_ms"],
        "status" => "running",
        "steps" => steps,
        "spent" => [],
        "window" => window(event),
        "reason" => nil
      }

      continue(ClockBasis.bind_format(run, time), program, event, snapshot, time, profile, limits)
    end
  end

  defp trigger(%{"kind" => "manual"}, %{"kind" => "manual"}), do: :ok

  defp trigger(%{"kind" => "edge", "binding" => binding}, %{"kind" => "fact", "binding" => binding}),
       do: :ok

  defp trigger(%{"kind" => "due", "schedule_id" => id, "schedule_basis" => basis}, %{
         "kind" => "due",
         "schedule_id" => id,
         "schedule_basis" => basis
       }),
       do: :ok

  defp trigger(%{"kind" => "countdown", "schedule_id" => id, "schedule_basis" => basis}, %{
         "kind" => "elapsed_due",
         "schedule_id" => id,
         "schedule_basis" => basis
       }),
       do: :ok

  defp trigger(_, _), do: Error.refusal(:trigger_mismatch)

  defp continue(%{"status" => status} = run, _, %{"kind" => "resume"}, _, _, _, _)
       when status in @terminal,
       do: {:ok, run, [], status}

  defp continue(run, program, %{"kind" => "satisfied"} = event, snapshot, time, profile, limits) do
    with {:ok, freshness} <- Satisfaction.classify(run, event, limits) do
      cond do
        freshness == :duplicate and run["status"] in @terminal ->
          {:ok, run, [], run["status"]}

        freshness == :duplicate ->
          continue_live(run, program, event, snapshot, time, profile, limits)

        run["status"] in @terminal ->
          Error.refusal(:out_of_order_receipt)

        program["ir_digest"] not in snapshot["active_programs"] or
            continuation_expiry(run, time) != nil ->
          continue_live(run, program, event, snapshot, time, profile, limits)

        true ->
          values = ObservationView.values(program, snapshot, time, limits)

          with {:ok, run} <-
                 Satisfaction.apply(run, event, program, snapshot, values, profile, limits) do
            continue_live(run, program, event, snapshot, time, profile, limits)
          end
      end
    end
  end

  defp continue(run, program, event, snapshot, time, profile, limits) do
    continue_live(run, program, event, snapshot, time, profile, limits)
  end

  defp continue_live(run, program, event, snapshot, time, profile, limits) do
    reason = continuation_expiry(run, time)

    with :ok <- repeat_trigger(run, program, event),
         {:ok, run} <- Receipt.apply(run, event, program, limits) do
      run = %{run | "last_ms" => max(run["last_ms"], time_coordinate(run, time))}
      values = ObservationView.values(program, snapshot, time, limits)

      cond do
        event["kind"] == "cancel" ->
          run = Execution.halt(run, "cancelled", "cancelled")
          {:ok, run, [], run["status"]}

        program["ir_digest"] not in snapshot["active_programs"] and run["status"] not in @terminal ->
          run = Execution.halt(run, "cancelled", "inactive_program")
          {:ok, run, [], run["status"]}

        reason != nil and run["status"] not in @terminal ->
          run = Execution.halt(run, "expired", reason)
          {:ok, run, [], run["status"]}

        true ->
          with {:ok, run, proposals} <-
                 Execution.advance(run, program, values, time, profile, limits) do
            {:ok, run, proposals, run["status"]}
          end
      end
    end
  end

  defp continuation_expiry(run, time),
    do: expiry(run, time) || if(Execution.expired_step?(run, time), do: "deadline_elapsed")

  defp repeat_trigger(run, program, %{"kind" => kind} = event)
       when kind in ~w(manual due elapsed_due fact) do
    with :ok <- trigger(program["ir"]["trigger"], event) do
      if kind not in ~w(due elapsed_due) or window(event) == run["window"],
        do: :ok,
        else: Error.refusal(:stale_due_window)
    end
  end

  defp repeat_trigger(_, _, _), do: :ok

  defp time_coordinate(run, time),
    do: if(run["epoch"] == time["epoch"], do: time["elapsed_ms"], else: run["last_ms"])

  defp expiry(run, time) do
    cond do
      run["epoch"] != time["epoch"] or run["clock_generation"] != time["clock_generation"] ->
        "clock_changed"

      time["elapsed_ms"] < run["last_ms"] ->
        "clock_regressed"

      time["elapsed_ms"] >= run["deadline_ms"] ->
        "deadline_elapsed"

      true ->
        window_expiry(run["window"], time)
    end
  end

  defp window_expiry(%{"due_ms" => _, "clock_generation" => generation} = window, time) do
    if ClockBasis.format(time) == "wotex.routines.time@2" and
         ClockBasis.utc_generation(time) != nil and generation != ClockBasis.utc_generation(time),
       do: "clock_changed",
       else: closed_window(window, time)
  end

  defp window_expiry(window, time), do: closed_window(window, time)

  defp closed_window(window, time),
    do: if(window_open?(window, time), do: nil, else: "window_closed")

  defp window_open?(nil, _), do: true

  defp window_open?(%{"due_elapsed_ms" => due} = window, time) do
    window["epoch"] == time["epoch"] and window["clock_generation"] == time["clock_generation"] and
      time["elapsed_ms"] >= due and time["elapsed_ms"] < due + window["late_window_ms"]
  end

  defp window_open?(window, time) do
    low = time["utc_low_ms"]
    high = time["utc_high_ms"]

    is_integer(low) and is_integer(high) and
      window["clock_generation"] == ClockBasis.utc_generation(time) and
      low >= window["due_ms"] and high < window["due_ms"] + window["late_window_ms"]
  end

  defp window(%{"kind" => "due"} = event), do: Map.take(event, @due)
  defp window(%{"kind" => "elapsed_due"} = event), do: Map.take(event, @elapsed)
  defp window(_), do: nil
end
