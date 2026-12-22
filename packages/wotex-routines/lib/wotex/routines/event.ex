defmodule Wotex.Routines.Event do
  @moduledoc """
  Tells the kernel what happened.

  Every event has a `"kind"`, the `"original"` (your ID for the run) and the
  `"program_digest"`. Some kinds have more members:

  | Kind | Meaning | More members |
  | --- | --- | --- |
  | `"manual"` | Someone started the routine | None |
  | `"fact"` | A new report arrived | `"binding"`, `"fact_id"` |
  | `"due"` | A date and time was reached | From `Wotex.Routines.Temporal`, `Wotex.Routines.Calendar` or `Wotex.Routines.Civil` |
  | `"elapsed_due"` | A countdown ended | From `Wotex.Routines.Temporal` |
  | `"resume"` | Look at the run again with current facts | None |
  | `"cancel"` | Stop the run | None |
  | `"admission"` | An Action was permitted or refused | `"path"`, `"ref"`, `"outcome"`: `"held"` or `"refused"` |
  | `"handoff"` | An Action was sent | `"path"`, `"ref"` |
  | `"result"` | An answer about an Action | `"path"`, `"ref"`, `"stage"`, `"outcome"`, `"report_contract"` |
  | `"satisfied"` | A fact already shows the wanted value | `"path"`, `"ref"`, `"fact_id"`, `"report_contract"` |

  `"path"` is the step, from the proposal. `"ref"` is your own reference for the receipt.

  A result is `"accepted"`, `"failed"` or `"unknown"`. `"report_contract"` names the installed
  contract if the result is a report from the device. For an answer from a queue or
  protocol it must be `nil`.

  Use `"satisfied"` only for a Property write that waits for a matching report and that you
  have not sent. It records that nothing had to be done.

  `new/2` checks the form. Whether the event fits the run is checked by
  `Wotex.Routines.Kernel.advance/7`. Unknown members are an error.
  """

  alias Wotex.Routines.{Error, Limits, Validation}

  @common ~w(kind original program_digest)
  @due ~w(schedule_id schedule_basis due_ms late_window_ms clock_generation time_zone_basis)
  @elapsed ~w(schedule_id schedule_basis due_elapsed_ms late_window_ms epoch clock_generation time_basis)
  @stages ~w(local_queue protocol_response correlated_report reported_match)
  @enforce_keys [:data]
  defstruct [:data]
  @type t :: %__MODULE__{data: map()}

  @doc "Validates a closed event against its original/program and kind-specific shape."
  @spec new(term(), Limits.t()) :: {:ok, t()} | {:error, Error.t()}
  def new(input, limits) do
    with {:ok, data, limits} <- Validation.admit(input, limits, __MODULE__),
         :ok <- Validation.fields(data, @common, fields(data), "/event"),
         :ok <- Validation.text(data["original"], "/event/original"),
         :ok <- Validation.digest(data["program_digest"], "/event/program_digest"),
         :ok <- event(data, limits) do
      {:ok, %__MODULE__{data: data}}
    end
  end

  @doc "Revalidates an event before projecting complete data."
  @spec to_map(term(), Limits.t()) :: {:ok, map()} | {:error, Error.t()}
  def to_map(event, limits) do
    with {:ok, event} <- new(event, limits), do: {:ok, event.data}
  end

  defp fields(%{"kind" => kind}) when kind in ~w(manual cancel resume), do: []
  defp fields(%{"kind" => "due"}), do: @due
  defp fields(%{"kind" => "elapsed_due"}), do: @elapsed
  defp fields(%{"kind" => "fact"}), do: ~w(binding fact_id)
  defp fields(%{"kind" => "admission"}), do: ~w(path ref outcome)
  defp fields(%{"kind" => "handoff"}), do: ~w(path ref)
  defp fields(%{"kind" => "result"}), do: ~w(path ref stage outcome report_contract)
  defp fields(%{"kind" => "satisfied"}), do: ~w(path ref fact_id report_contract)
  defp fields(_), do: []

  defp event(%{"kind" => kind} = data, _) when kind in ~w(manual cancel resume),
    do: Validation.fields(data, @common)

  defp event(%{"kind" => "due"} = data, limits) do
    with :ok <- Validation.fields(data, @common ++ @due),
         :ok <- Validation.text(data["schedule_id"], "/event/schedule_id"),
         :ok <- Validation.digest(data["schedule_basis"], "/event/schedule_basis"),
         :ok <- Validation.integer(data["due_ms"], limits, "/event/due_ms"),
         :ok <- Validation.integer(data["late_window_ms"], limits, "/event/late_window_ms", 1),
         :ok <- Validation.text(data["clock_generation"], "/event/clock_generation"),
         :ok <- Validation.integer(data["due_ms"] + data["late_window_ms"], limits, "/event/window") do
      Validation.digest(data["time_zone_basis"], "/event/time_zone_basis")
    end
  end

  defp event(%{"kind" => "elapsed_due"} = data, limits) do
    with :ok <- Validation.fields(data, @common ++ @elapsed),
         :ok <- Validation.text(data["schedule_id"], "/event/schedule_id"),
         :ok <- Validation.digest(data["schedule_basis"], "/event/schedule_basis"),
         :ok <- Validation.integer(data["due_elapsed_ms"], limits, "/event/due_elapsed_ms", 0),
         :ok <- Validation.integer(data["late_window_ms"], limits, "/event/late_window_ms", 1),
         :ok <-
           Validation.integer(
             data["due_elapsed_ms"] + data["late_window_ms"],
             limits,
             "/event/window"
           ),
         :ok <- Validation.text(data["epoch"], "/event/epoch"),
         :ok <- Validation.text(data["clock_generation"], "/event/clock_generation") do
      Validation.digest(data["time_basis"], "/event/time_basis")
    end
  end

  defp event(%{"kind" => "fact"} = data, _) do
    with :ok <- Validation.fields(data, @common ++ ~w(binding fact_id)),
         :ok <- Validation.text(data["binding"], "/event/binding") do
      Validation.text(data["fact_id"], "/event/fact_id")
    end
  end

  defp event(%{"kind" => "admission"} = data, limits) do
    with :ok <- Validation.fields(data, @common ++ ~w(path ref outcome)),
         :ok <- receipt(data, limits) do
      Validation.choice(data["outcome"], ~w(held refused), "/event/outcome")
    end
  end

  defp event(%{"kind" => "handoff"} = data, limits) do
    with :ok <- Validation.fields(data, @common ++ ~w(path ref)), do: receipt(data, limits)
  end

  defp event(%{"kind" => "result"} = data, limits) do
    with :ok <- Validation.fields(data, @common ++ ~w(path ref stage outcome report_contract)),
         :ok <- receipt(data, limits),
         :ok <- Validation.choice(data["stage"], @stages, "/event/stage"),
         :ok <- Validation.choice(data["outcome"], ~w(accepted failed unknown), "/event/outcome") do
      report_contract(data)
    end
  end

  defp event(%{"kind" => "satisfied"} = data, limits) do
    with :ok <- Validation.fields(data, @common ++ ~w(path ref fact_id report_contract)),
         :ok <- receipt(data, limits),
         :ok <- Validation.text(data["fact_id"], "/event/fact_id") do
      installed_report_contract(data["report_contract"])
    end
  end

  defp event(_, _), do: Error.refusal(:unsupported_event, "/event/kind")

  defp receipt(data, limits) do
    with :ok <- Validation.text(data["ref"], "/event/ref"),
         true <- is_list(data["path"]) and length(data["path"]) <= 32 do
      Validation.each(data["path"], &Validation.integer(&1, limits, "/event/path", 0))
    else
      false -> Error.refusal(:invalid_path, "/event/path")
      error -> error
    end
  end

  defp report_contract(%{"stage" => stage, "report_contract" => nil})
       when stage in ~w(local_queue protocol_response), do: :ok

  defp report_contract(%{"stage" => stage, "report_contract" => ref})
       when stage in ~w(correlated_report reported_match), do: installed_report_contract(ref)

  defp report_contract(_), do: Error.refusal(:invalid_report_contract, "/event/report_contract")

  defp installed_report_contract(ref) do
    with :ok <- Validation.fields(ref, ~w(id version semantic_digest)),
         :ok <- Validation.text(ref["id"], "/event/report_contract"),
         :ok <- Validation.text(ref["version"], "/event/report_contract") do
      Validation.digest(ref["semantic_digest"], "/event/report_contract")
    end
  end
end
