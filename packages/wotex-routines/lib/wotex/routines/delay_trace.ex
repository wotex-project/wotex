defmodule Wotex.Routines.DelayTrace do
  @moduledoc """
  Checks an example of a delay from an analysis against the real kernel.

  It answers whether an Action after a delay can really come too early or too late. Supply a
  `delay-prefix@1` model, the request that you gave to `Wotex.Routines.Analysis.run/5`, the
  trace and one event, snapshot and time for each step.

  A `wotex.routines.delay.trace@1` has the `binding` of the request, one `property`, the
  `witness_digest` and the `edges`. An edge has `from`, `event` and `to`. A state is a list:
  phase, milliseconds since the start and number of proposals.

  All steps have the same run and snapshot. The `Wotex.Routines.Witness` starts without runs
  or trigger, permits one run and has exactly as many steps as you supply. Its digest includes
  every time. If the clock was replaced or went back, the last time can differ from the one
  in the stopped run.

  A match returns the complete replay. It is about this path only and does not prove that the
  clock was right.
  """

  alias Wotex.Routines.{DelayModel, Error, Limits, Profile, TraceReplay}

  @initial ["fresh", 0, 0]

  @doc "Checks every elapsed sample and concrete transition of one bounded delay trace."
  @spec replay(term(), term(), term(), term(), Profile.t(), Limits.t()) ::
          {:ok, map()} | {:error, Error.t()}
  def replay(model, request, trace, frames, profile, limits) do
    with {:ok, input} <-
           TraceReplay.prepare(:delay, model, request, trace, frames, profile, limits),
         {:ok, states} <- walk(input),
         {:ok, replay} <- TraceReplay.run(input, states),
         :ok <- compare(input, replay["transitions"]) do
      {:ok, replay}
    end
  end

  defp walk(input) do
    ir = input.program["ir"]
    [delay, _] = ir["steps"]["steps"]
    relation = DelayModel.relation(delay["duration_ms"], ir["run_ms"])
    env = input.env

    TraceReplay.walk(input, @initial, env.time, :delay_trace_mismatch, fn edge, frame, prior ->
      if MapSet.member?(relation, {edge["event"], edge["from"], edge["to"]}) and
           frame["snapshot"] === env.snapshot and
           frame["event"]["kind"] === event_kind(edge["event"]) and
           sample?(edge, frame["time"], prior, env.time),
         do: {:ok, frame["time"]},
         else: false
    end)
  end

  defp event_kind(label) when label in ~w(manual cancel), do: label
  defp event_kind(_), do: "resume"

  defp sample?(%{"event" => label}, time, prior, _) when label in ~w(manual cancel resume),
    do: time === prior

  defp sample?(%{"event" => "back"}, time, prior, _),
    do: time === %{prior | "elapsed_ms" => prior["elapsed_ms"] - 1}

  defp sample?(%{"event" => label}, time, prior, _) when label in ~w(epoch generation) do
    key = if label == "epoch", do: "epoch", else: "clock_generation"

    is_map(time) and is_binary(time[key]) and time[key] != prior[key] and
      time === Map.put(prior, key, time[key])
  end

  defp sample?(%{"to" => [_, offset, _]}, time, _, origin),
    do: time === %{origin | "elapsed_ms" => origin["elapsed_ms"] + offset}

  defp compare(input, transitions) do
    ir = input.program["ir"]
    [_, effect] = ir["steps"]["steps"]
    start = input.env.time["elapsed_ms"]

    expected = %{
      input: effect["input"],
      origin: input.env.original,
      start: start,
      deadline: start + ir["run_ms"]
    }

    result =
      Enum.reduce_while(Enum.zip(input.edges, transitions), nil, fn {edge, tx}, first ->
        case transition(tx, edge, expected, first) do
          {:ok, next} -> {:cont, next}
          error -> {:halt, error}
        end
      end)

    case result do
      {:error, _} = error -> error
      _ -> :ok
    end
  end

  defp transition(%{"run" => %{"steps" => [_, delay, effect]} = run} = tx, edge, expected, first) do
    [_, _, previous] = edge["from"]
    [phase, offset, count] = edge["to"]
    proposed = count > previous
    at = if proposed, do: expected.start + offset, else: first
    inputs = Enum.map(tx["proposals"], &{&1["path"], &1["input"]})
    wanted = if proposed, do: [{[1], expected.input}], else: []

    if inputs === wanted and run["last_ms"] === expected.start + offset and
         phase(run, delay, effect) === phase and custody?(run, effect, expected, at),
       do: {:ok, at},
       else: Error.refusal(:delay_trace_mismatch)
  end

  defp transition(_, _, _, _), do: Error.refusal(:delay_trace_mismatch)

  defp custody?(run, effect, expected, at) do
    run["original"] === expected.origin and run["start_ms"] === expected.start and
      run["deadline_ms"] === expected.deadline and run["spent"] == [] and
      effect["started_ms"] === at and effect["deadline_ms"] === if(at, do: expected.deadline) and
      Enum.all?(effect["receipts"], fn {_, receipt} -> is_nil(receipt) end)
  end

  defp phase(%{"status" => "running", "reason" => nil}, delay, effect) do
    case {delay["status"], effect["status"]} do
      {"waiting", "unsent"} -> "waiting"
      {"completed", "proposed"} -> "proposed"
      _ -> nil
    end
  end

  defp phase(%{"status" => "cancelled", "reason" => "cancelled"}, _, _), do: "cancelled"
  defp phase(%{"status" => "expired", "reason" => "deadline_elapsed"}, _, _), do: "expired"
  defp phase(%{"status" => "expired", "reason" => "clock_regressed"}, _, _), do: "regressed"
  defp phase(%{"status" => "expired", "reason" => "clock_changed"}, _, _), do: "changed"
  defp phase(_, _, _), do: nil
end
