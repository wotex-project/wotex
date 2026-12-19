defmodule Wotex.Streams.Authority do
  @moduledoc false

  alias Wotex.Streams.{Schema, Worker}

  @doc false
  @spec check(map(), String.t(), integer(), integer() | nil, non_neg_integer()) ::
          {:ok, map()} | {:error, map()}
  def check(state, op, deadline, requested, lease_ms) do
    o = state.options

    with {:ok, now} <- clock(state, state.time, deadline),
         :ok <- unexpired(state, requested, now),
         {:ok, expiry} <- guard(state, op, deadline),
         {:ok, current} <- clock(state, now, deadline),
         :ok <- unexpired(state, requested, current),
         true <- expiry > current and expiry >= current + lease_ms * 1000 do
      lease = if lease_ms == 0, do: state.lease, else: current + lease_ms * 1000

      ends =
        Enum.min([expiry, lease, requested, current + o.limits["guard_ttl_ms"] * 1000] -- [nil])

      sampled = Worker.now()
      duration = min(deadline - sampled, ends - current)

      if duration > 0 do
        {:ok,
         %{
           state
           | time: current,
             lease: lease,
             due: current + duration,
             cutoff: sampled + duration
         }}
      else
        Schema.error("deadline")
      end
    else
      false -> Schema.error("unauthorized")
      error -> error
    end
  end

  @doc false
  @spec close_clock(map(), integer(), integer()) :: {:ok, map()} | {:error, map()}
  def close_clock(state, deadline, requested) do
    with {:ok, time} <- clock(state, state.time, deadline),
         true <- time < requested do
      {:ok,
       %{state | time: time, due: requested, cutoff: min(deadline, Worker.now() + requested - time)}}
    else
      false -> Schema.error("deadline")
      error -> error
    end
  end

  defp clock(%{options: o, monitors: monitors}, previous, deadline) do
    case Worker.run(deadline, monitors, o.clock) do
      {:done, {epoch, time}}
      when epoch == o.clock_epoch and is_integer(time) and
             time in -9_223_372_036_854_775_808..9_223_372_036_854_775_807 and
             (is_nil(previous) or time >= previous) ->
        {:ok, time}

      :lost ->
        Schema.error("source_lost")

      _ ->
        Schema.error("clock_lost")
    end
  end

  defp unexpired(state, requested, now) do
    cond do
      is_integer(state.lease) and state.lease <= now -> Schema.error("unauthorized")
      is_integer(requested) and requested <= now -> Schema.error("deadline")
      true -> :ok
    end
  end

  defp guard(%{options: o, monitors: monitors}, op, deadline) do
    case Worker.run(deadline, monitors, fn -> o.guard.(op) end) do
      {:done, {:ok, basis, until}}
      when basis == o.basis and is_integer(until) and until <= 9_223_372_036_854_775_807 ->
        {:ok, until}

      :lost ->
        Schema.error("source_lost")

      _ ->
        Schema.error("unauthorized")
    end
  end
end
