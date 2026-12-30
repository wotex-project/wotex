defmodule Wotex.Lab.Rehearsal do
  @moduledoc """
  Replay a proposed change and check it against an independent reading.

  Give each channel an alias, a source, a value domain and a maximum age in
  milliseconds. Aliases and units are local to the test. Several channels may
  use one source. A source change invalidates all of its readings together.
  The clock starts at zero and moves only on an `:advance` event.

  With `rule: nil` you can monitor any admitted channels without proposing
  changes. For example, a counter that falls from 42 to 1 has one reset:

      iex> counter = %{source: "drive", domain: {:counter, 0, 100, "turn"}, max_age_ms: 20}
      iex> plan = %{channels: %{"turns" => counter}, rule: nil}
      iex> events = [{:sample, "turns", 1, 1, 0, 42}, {:sample, "turns", 1, 2, 0, 1}]
      iex> {:ok, result} = Wotex.Lab.Rehearsal.play(plan, events)
      iex> result.readings["turns"].resets
      1

  A rule watches one fresh false-to-true edge. Every guard must pass and the
  feedback value must differ from the desired value. The first reading of
  a generation only sets a baseline. Each true manual event starts a hold.
  A review uses the trigger's step number as a ticket within this replay.

  A simulated approval records one supplied result. Accepted and unknown
  attempts need a fresh report sampled after the attempt. The trace never
  dispatches an Action, infers a physical effect or retries a command.
  """

  alias Wotex.Lab.Error
  alias Wotex.Lab.Rehearsal.{Plan, Review}

  @max 9_007_199_254_740_991
  @last_time @max - 3_600_000
  @limit 128

  @typedoc "Exact values. The test supplies the unit and inclusive integer bounds."
  @type domain :: :boolean | {:integer | :counter, integer(), integer(), String.t()}

  @typedoc "Independent sample streams, optionally sharing a source generation."
  @type channel :: %{source: String.t(), domain: domain(), max_age_ms: pos_integer()}

  @typedoc "One synthetic edge, its optional inhibit input and its expected feedback."
  @type rule :: %{
          trigger: String.t(),
          manual: String.t() | nil,
          guards: [{String.t(), :eq | :lt | :gt, boolean() | integer()}],
          feedback: String.t(),
          action: String.t(),
          desired: boolean() | integer(),
          hold_ms: non_neg_integer(),
          timeout_ms: pos_integer()
        }

  @typedoc "One to 32 channels and a rule, or `nil` to observe only."
  @type plan :: %{channels: %{required(String.t()) => channel()}, rule: rule() | nil}

  @typedoc """
  A sample carries channel id, generation, sequence, observed time in ms
  and value. Disconnect and replace take the source id. Approval and
  cancellation take a review ticket. Advance takes a positive delta in ms.
  """
  @type event ::
          {:sample, String.t(), pos_integer(), pos_integer(), non_neg_integer(),
           boolean() | integer()}
          | {:disconnect | :replace, String.t()}
          | {:approve, pos_integer(), :accepted | :unknown | :refused}
          | {:cancel, pos_integer()}
          | {:advance, pos_integer()}

  @typedoc "Latest observation and its age classification at the end of the trace."
  @type reading :: %{
          value: boolean() | integer(),
          generation: pos_integer(),
          sequence: pos_integer(),
          observed_ms: non_neg_integer(),
          fresh: boolean(),
          resets: non_neg_integer()
        }

  @typedoc "A review or an attempt waiting for independent feedback."
  @type pending :: %{
          ticket: pos_integer(),
          action: String.t(),
          desired: boolean() | integer(),
          feedback: String.t(),
          stage: :review | :accepted | :unknown,
          at_ms: non_neg_integer(),
          deadline_ms: non_neg_integer()
        }

  @typedoc "A bounded replay result. Each trace entry corresponds to one input event."
  @type snapshot :: %{
          now_ms: non_neg_integer(),
          sources: %{String.t() => %{generation: pos_integer(), online: boolean()}},
          readings: %{String.t() => reading()},
          hold_until: non_neg_integer(),
          pending: pending() | nil,
          trace: [%{step: pos_integer(), at_ms: non_neg_integer(), outcome: atom()}]
        }

  @doc """
  Validates a plan and replays up to 128 events in order.

  A malformed event fails the whole replay with its one-based position.
  Duplicate, old-generation or regressing samples appear as `:ignored` in
  the trace and never refresh a reading. Supply a new generation with
  `{:replace, source}` after a disconnect. Replaying a prefix starts from
  the same empty state every time.
  """
  @spec play(term(), term()) :: {:ok, snapshot()} | {:error, Error.t()}
  def play(plan, events) do
    if Plan.valid?(plan) do
      replay(initial(plan), events, 1)
    else
      error(:invalid_plan, "Invalid rehearsal plan", nil)
    end
  end

  defp initial(%{channels: channels, rule: rule}) do
    sources = Map.new(channels, fn {_, c} -> {c.source, %{generation: 1, online: true}} end)
    basis = basis(rule)
    dependencies = if rule && rule.manual, do: [rule.manual | basis], else: basis

    %{
      channels: channels,
      rule: rule,
      basis: basis,
      dependencies: dependencies,
      sources: sources,
      now_ms: 0,
      hold_until: 0,
      readings: %{},
      pending: nil,
      trace: []
    }
  end

  defp basis(nil), do: []
  defp basis(rule), do: [rule.trigger, rule.feedback | Enum.map(rule.guards, &elem(&1, 0))]

  defp replay(state, [], _) do
    readings =
      Map.new(state.readings, fn {id, reading} ->
        {id, Map.put(reading, :fresh, Review.fresh?(state, id))}
      end)

    result =
      state
      |> Map.drop([:channels, :rule, :basis, :dependencies])
      |> Map.merge(%{readings: readings, trace: Enum.reverse(state.trace)})

    {:ok, result}
  end

  defp replay(_, [_ | _], index) when index > @limit,
    do: error(:event_limit, "Rehearsal exceeds 128 events", index)

  defp replay(state, [event | rest], index) do
    case step(state, event, index) do
      :invalid ->
        invalid(index)

      :overflow ->
        error(:time_overflow, "The rehearsal clock has no space for deadlines", index)

      {next, outcome} ->
        entry = %{step: index, at_ms: next.now_ms, outcome: outcome}
        replay(%{next | trace: [entry | state.trace]}, rest, index + 1)
    end
  end

  defp replay(_, _, index), do: invalid(index)

  defp step(state, {:advance, ms}, _) when ms in 1..@max do
    if ms > @last_time - state.now_ms,
      do: :overflow,
      else: Review.tick(%{state | now_ms: state.now_ms + ms})
  end

  defp step(state, {change, id}, _) when change in [:disconnect, :replace] do
    if is_binary(id) and byte_size(id) in 1..32 and Map.has_key?(state.sources, id),
      do: change_source(state, id, change),
      else: :invalid
  end

  defp step(state, {:approve, ticket, result}, _)
       when ticket in 1..@limit and result in [:accepted, :unknown, :refused],
       do: Review.resolve(state, ticket, result)

  defp step(state, {:cancel, ticket}, _) when ticket in 1..@limit,
    do: Review.resolve(state, ticket, :cancelled)

  defp step(state, {:sample, id, generation, sequence, time, value}, index)
       when generation in 1..@max and sequence in 1..@max and time in 0..@max and
              time <= state.now_ms do
    # Every key was validated with the plan. Bound lookup work before
    # checking membership instead of matching the same name on each sample.
    with true <- is_binary(id) and byte_size(id) in 1..32,
         %{source: source, domain: domain} <- state.channels[id],
         true <- Plan.fits?(domain, value) do
      sample = %{value: value, generation: generation, sequence: sequence, observed_ms: time}
      observe(state, id, state.sources[source], sample, index)
    else
      _ -> :invalid
    end
  end

  defp step(_, _, _), do: :invalid

  defp change_source(state, id, change) do
    source = state.sources[id]

    {next, status} =
      case change do
        :disconnect -> {%{source | online: false}, :disconnected}
        :replace -> {%{generation: source.generation + 1, online: true}, :replaced}
      end

    readings = Map.reject(state.readings, fn {key, _} -> state.channels[key].source == id end)
    updated = %{state | sources: Map.put(state.sources, id, next), readings: readings}
    Review.source_changed(updated, id, status)
  end

  defp observe(state, _, source, sample, _)
       when not source.online or sample.generation != source.generation,
       do: {state, :ignored}

  defp observe(state, id, _, sample, index) do
    previous = state.readings[id]

    if previous &&
         (sample.sequence <= previous.sequence or sample.observed_ms < previous.observed_ms) do
      {state, :ignored}
    else
      count = resets(state.channels[id].domain, previous, sample.value)
      readings = Map.put(state.readings, id, Map.put(sample, :resets, count))
      Review.sample(%{state | readings: readings}, id, previous, index)
    end
  end

  defp resets(_, nil, _), do: 0
  defp resets({:counter, _, _, _}, prior, value) when value < prior.value, do: prior.resets + 1
  defp resets(_, prior, _), do: prior.resets

  defp invalid(index), do: error(:invalid_event, "Invalid rehearsal event", index)

  defp error(code, message, index) do
    path = if index, do: "/events/#{index}"
    {:error, Error.new(code, :rehearsal, message, path: path)}
  end
end
