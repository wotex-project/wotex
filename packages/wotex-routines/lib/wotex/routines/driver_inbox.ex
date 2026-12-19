defmodule Wotex.Routines.DriverInbox do
  @moduledoc false

  alias Wotex.Routines.{DriverHandle, DriverHost, Error}

  @key {__MODULE__, :handle}
  @attempts 128
  @type table :: :ets.tid()
  @type cause :: DriverHost.cause()

  # An accepted cause and its capacity reservation are the same ETS write.
  # The only public data in this owner-local table are the gate, busy bit,
  # up to 64 closed causes and a one-shot wake alias. No host context enters it.
  @doc false
  @spec new(pos_integer()) :: {DriverHandle.t(), reference()}
  def new(capacity) do
    table = :ets.new(__MODULE__, [:public, :set])
    wake = :erlang.alias([:reply])
    true = :ets.insert(table, {:inbox, :open, false, :queue.new(), wake})
    handle = %DriverHandle{pid: self(), token: make_ref(), counter: table, capacity: capacity}
    Process.put(@key, handle)
    {handle, wake}
  end

  @doc false
  @spec lookup(term()) :: {:ok, DriverHandle.t()} | {:error, Error.t()}
  def lookup(pid) when is_pid(pid) and node(pid) == node() do
    case :erlang.process_info(pid, {:dictionary, @key}) do
      {{:dictionary, @key},
       %DriverHandle{pid: ^pid, counter: table, token: token, capacity: capacity} = handle}
      when map_size(handle) == 5 and is_reference(token) and capacity in 1..64 ->
        if :ets.info(table, :owner) == pid,
          do: {:ok, handle},
          else: Error.refusal(:invalid_driver_handle)

      :undefined ->
        Error.refusal(:retired_driver)

      _ ->
        Error.refusal(:invalid_driver_handle)
    end
  rescue
    ArgumentError -> Error.refusal(:invalid_driver_handle)
  end

  def lookup(_), do: Error.refusal(:invalid_driver_handle)

  @doc false
  @spec validate(term()) :: :ok | {:error, Error.t()}
  def validate(%DriverHandle{pid: pid} = handle) do
    case lookup(pid) do
      {:ok, ^handle} -> :ok
      {:ok, _} -> Error.refusal(:invalid_driver_handle)
      error -> error
    end
  end

  def validate(_), do: Error.refusal(:invalid_driver_handle)

  @doc false
  @spec publish(DriverHandle.t(), cause()) :: {:ok, reference()} | {:error, Error.t()}
  def publish(handle, cause), do: publish(handle, cause, @attempts)

  defp publish(_, _, 0), do: Error.refusal(:wakeup_saturated)

  defp publish(handle, cause, attempts) do
    case read(handle.counter) do
      {:inbox, :open, busy, pending, wake} = row ->
        cond do
          :queue.len(pending) + cost(busy) >= handle.capacity ->
            Error.refusal(:wakeup_saturated)

          replace(handle.counter, row, {:inbox, :open, busy, :queue.in(cause, pending), wake}) ->
            {:ok, wake}

          true ->
            publish(handle, cause, attempts - 1)
        end

      _ ->
        Error.refusal(:retired_driver)
    end
  rescue
    # The driver may exit between validating its identity and publication.
    ArgumentError -> Error.refusal(:retired_driver)
  end

  defp cost(true), do: 1
  defp cost(false), do: 0

  # Closing is independent of producer progress. A concurrent replacement of
  # an older row can no longer match, including completion after a timeout.
  @doc false
  @spec close(table()) :: {:ok, reference()} | {:error, Error.t()}
  def close(table) do
    true = :ets.update_element(table, :inbox, [{2, :closed}, {4, :queue.new()}])
    {:ok, :ets.lookup_element(table, :inbox, 5)}
  rescue
    ArgumentError -> Error.refusal(:retired_driver)
  end

  @doc false
  @spec rearm(table()) :: reference()
  def rearm(table) do
    wake = :erlang.alias([:reply])
    true = :ets.update_element(table, :inbox, {5, wake})
    wake
  end

  @doc false
  @spec status(table()) :: %{active: boolean(), pending: non_neg_integer(), closed: boolean()}
  def status(table) do
    {:inbox, mode, busy, pending, _} = read(table)
    %{active: busy, pending: :queue.len(pending), closed: mode != :open}
  end

  # Only the owner claims or completes work. Concurrent writes can only add
  # one of the remaining slots or close the gate, so owner retries are finite.
  @doc false
  @spec claim(table(), boolean()) :: :idle | :closed | {:start, cause()}
  def claim(table, poll?) do
    case read(table) do
      {:inbox, :closed, _, _, _} ->
        :closed

      {:inbox, :open, false, pending, _} = row ->
        case :queue.out(pending) do
          {{:value, cause}, rest} -> start(table, row, cause, rest, poll?)
          {:empty, queue} when poll? -> start(table, row, :poll, queue, true)
          {:empty, _} -> :idle
        end

      _ ->
        :idle
    end
  end

  defp start(table, row, cause, rest, poll?) do
    if replace(table, row, {:inbox, :open, true, rest, elem(row, 4)}),
      do: {:start, cause},
      else: claim(table, poll?)
  end

  @doc false
  @spec finish(table(), :completed | :failed | :timed_out) :: non_neg_integer()
  def finish(table, outcome) do
    {:inbox, mode, true, pending, wake} = row = read(table)
    keep = if outcome == :completed, do: pending, else: :queue.new()
    busy = outcome == :timed_out
    next = {:inbox, gate(mode, busy), busy, keep, wake}

    if replace(table, row, next),
      do: :queue.len(pending) - :queue.len(keep),
      else: finish(table, outcome)
  end

  defp gate(:closed, _), do: :closed
  defp gate(_, true), do: :timed_out
  defp gate(_, false), do: :open

  defp read(table), do: hd(:ets.lookup(table, :inbox))

  defp replace(table, before, after_row),
    do: :ets.select_replace(table, [{before, [], [{:const, after_row}]}]) == 1
end
