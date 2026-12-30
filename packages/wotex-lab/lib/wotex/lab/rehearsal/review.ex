defmodule Wotex.Lab.Rehearsal.Review do
  @moduledoc false

  @doc "Expires a ticket or invalidates it when a required observation goes stale."
  @spec tick(map()) :: {map(), atom()}
  def tick(%{pending: nil} = state), do: {state, :advanced}

  def tick(%{now_ms: now, pending: pending} = state) do
    cond do
      now >= pending.deadline_ms ->
        retire(state, :expired)

      pending.stage == :review and not Enum.all?(state.basis, &fresh?(state, &1)) ->
        retire(state, :invalidated)

      true ->
        {state, :advanced}
    end
  end

  @doc "Retires only decisions that depend on the affected source."
  @spec source_changed(map(), String.t(), atom()) :: {map(), atom()}
  def source_changed(%{pending: nil} = state, _, status), do: {state, status}

  def source_changed(state, source, status) do
    if Enum.any?(state.dependencies, &(state.channels[&1].source == source)),
      do: retire(state, :invalidated),
      else: {state, status}
  end

  @doc "Consumes a current review once, leaving uncertain attempts open for feedback."
  @spec resolve(map(), pos_integer(), atom()) :: {map(), atom()}
  def resolve(%{pending: %{ticket: ticket, stage: :review}} = state, ticket, result)
      when result in [:cancelled, :refused] do
    retire(state, result)
  end

  def resolve(%{pending: %{ticket: ticket, stage: :review}} = state, ticket, result) do
    pending = %{state.pending | stage: result, at_ms: state.now_ms, deadline_ms: deadline(state)}
    {%{state | pending: pending}, result}
  end

  def resolve(state, _, _), do: {state, :ignored}

  @doc "Applies one ordered sample to the current decision and manual hold."
  @spec sample(map(), String.t(), map() | nil, pos_integer()) :: {map(), atom()}
  def sample(state, id, previous, index) do
    %{rule: rule, pending: pending} = state
    reading = state.readings[id]
    fresh = fresh?(state, id)

    cond do
      fresh and intervention?(rule, id, reading.value) ->
        retire(%{state | hold_until: state.now_ms + rule.hold_ms}, :manual)

      match?(%{stage: :review}, pending) and id in state.basis ->
        retire(state, :invalidated)

      match?(%{feedback: ^id, stage: stage} when stage in [:accepted, :unknown], pending) ->
        report(state, reading)

      not fresh ->
        {state, :stale}

      match?(%{trigger: ^id}, rule) ->
        trigger(state, previous, reading, index)

      true ->
        {state, :observed}
    end
  end

  defp intervention?(%{manual: id}, id, true), do: true
  defp intervention?(_, _, _), do: false

  @doc "Checks the age of an existing observation against its own channel limit."
  @spec fresh?(map(), String.t()) :: boolean()
  def fresh?(state, id) do
    case state.readings[id] do
      nil -> false
      reading -> current?(state, id, reading)
    end
  end

  defp current?(state, id, reading) do
    state.now_ms - reading.observed_ms <= state.channels[id].max_age_ms
  end

  defp report(%{pending: pending} = state, reading) do
    if reading.observed_ms > pending.at_ms and fresh?(state, pending.feedback) do
      outcome = if reading.value === pending.desired, do: :matched, else: :mismatched
      {%{state | pending: nil}, outcome}
    else
      {state, :ignored}
    end
  end

  defp trigger(state, previous, reading, index) do
    cond do
      is_nil(previous) or not current?(state, state.rule.trigger, previous) ->
        {state, :baseline}

      previous.sequence + 1 != reading.sequence ->
        {state, :gap}

      previous.value or not reading.value ->
        {state, :observed}

      true ->
        review(state, index)
    end
  end

  defp review(%{rule: rule} = state, index) do
    cond do
      state.pending -> {state, :busy}
      state.now_ms < state.hold_until -> {state, :held}
      not available?(state) -> {state, :missing}
      not Enum.all?(rule.guards, &passes?(state.readings, &1)) -> {state, :blocked}
      state.readings[rule.feedback].value === rule.desired -> {state, :already_set}
      true -> propose(state, index)
    end
  end

  defp available?(state) do
    manual = state.rule.manual

    (is_nil(manual) or state.sources[state.channels[manual].source].online) and
      Enum.all?(state.basis, &fresh?(state, &1))
  end

  defp passes?(readings, {id, :lt, limit}), do: readings[id].value < limit
  defp passes?(readings, {id, :gt, limit}), do: readings[id].value > limit
  defp passes?(readings, {id, :eq, limit}), do: readings[id].value === limit

  defp propose(state, index) do
    pending = %{
      ticket: index,
      action: state.rule.action,
      desired: state.rule.desired,
      feedback: state.rule.feedback,
      stage: :review,
      at_ms: state.now_ms,
      deadline_ms: deadline(state)
    }

    {%{state | pending: pending}, :review}
  end

  defp deadline(state), do: state.now_ms + state.rule.timeout_ms

  defp retire(%{pending: %{stage: stage}} = state, _) when stage != :review,
    do: {%{state | pending: nil}, :unconfirmed}

  defp retire(state, reason), do: {%{state | pending: nil}, reason}
end
