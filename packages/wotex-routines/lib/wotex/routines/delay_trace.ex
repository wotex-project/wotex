defmodule Wotex.Routines.DelayTrace do
  @moduledoc """
  Replays a labelled delay path against the current program and concrete clocks.

  Supply a regenerated `delay-prefix@1` model, the full request used by
  `Wotex.Routines.Analysis.run/5`, a trace and one event/snapshot/time frame
  per edge. A `wotex.routines.delay.trace@1` contains the exact request
  `binding`, one declared `property`, a `witness_digest` and ordered `edges`.
  Each edge names `from`, `event` and `to`. A state lists its phase, elapsed
  offset from the request and cumulative proposal count in that order.

  All frames use the same snapshot and original. Start the Witness with no
  runs, null edge, one permitted original and exactly as many steps as frames.
  Bind its complete canonical digest, including all supplied clock samples.
  The last sample after a clock change or regression can differ from the
  coordinate retained by the stopped Run.

  A match returns the complete `Wotex.Routines.Witness` replay. This pure
  check invokes no backend. It cannot authenticate a clock, authorize a
  proposal, establish a physical effect or prove anything about other paths.
  """

  alias Wotex.Routines.{DelayModel, Error, Limits, Profile, TraceReplay, Validation}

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
    state = %{last: @initial, time: input.env.time, states: MapSet.new([@initial])}
    pairs = Enum.zip(input.edges, input.frames)

    result =
      Enum.reduce_while(pairs, state, fn {edge, frame}, acc ->
        case step(edge, frame, acc, input.env, relation) do
          {:ok, next} -> {:cont, next}
          error -> {:halt, error}
        end
      end)

    case result do
      %{states: visited} -> {:ok, visited}
      error -> error
    end
  end

  defp step(edge, frame, acc, env, relation) do
    with :ok <- Validation.fields(edge, ~w(from event to), [], "/edges"),
         :ok <- Validation.fields(frame, ~w(event snapshot time), [], "/frames"),
         true <- edge["from"] === acc.last,
         true <- MapSet.member?(relation, {edge["event"], acc.last, edge["to"]}),
         true <- frame["snapshot"] === env.snapshot,
         %{"original" => original, "kind" => kind} <- frame["event"],
         true <- original === env.original and kind === event_kind(edge["event"]),
         true <- sample?(edge, frame["time"], acc.time, env.time) do
      {:ok, %{last: edge["to"], time: frame["time"], states: MapSet.put(acc.states, edge["to"])}}
    else
      {:error, _} = error -> error
      _ -> Error.refusal(:delay_trace_mismatch)
    end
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
