defmodule Wotex.UDP.GroupRate do
  @moduledoc false

  alias Wotex.UDP.{Config, Error}

  @type t :: :ets.tid() | nil
  @window_us 1_000_000

  @doc "Keeps a single private window for all group destinations of the socket."
  @spec new(:socket.socket(), Config.t()) :: {:ok, t()} | {:error, :enobufs}
  def new(_, %Config{multicast: false, broadcast: false}), do: {:ok, nil}

  def new(handle, config) do
    table = :ets.new(__MODULE__, [:private, :set])
    limits = {config.max_group_sends_per_second, config.max_group_bytes_per_second}
    :ets.insert(table, {handle, limits, 0, 0, :queue.new()})
    {:ok, table}
  rescue
    SystemLimitError -> {:error, :enobufs}
  end

  @doc "Drops the private window when the owner explicitly closes the socket."
  @spec close(t()) :: :ok | {:error, :closed | :eperm}
  def close(nil), do: :ok

  def close(table) do
    with :ok <- owned(table) do
      :ets.delete(table)
      :ok
    end
  end

  @doc "Accounts for a validated attempt before dispatch. Only the socket owner can charge."
  @spec charge(t(), :socket.socket(), non_neg_integer(), integer()) ::
          :ok | {:error, Error.t()}
  def charge(nil, _, _, _), do: denied(:eperm)

  def charge(table, handle, size, now) do
    with :ok <- owned(table),
         [{^handle, limits, calls, bytes, queue}] <- :ets.lookup(table, handle) do
      {calls, bytes, queue} = expire(queue, now - @window_us, calls, bytes)
      {max_calls, max_bytes} = limits

      if calls < max_calls and bytes + size <= max_bytes do
        updated = :queue.in({now, size}, queue)
        :ets.insert(table, {handle, limits, calls + 1, bytes + size, updated})
        :ok
      else
        {:error, %Error{kind: :overload, operation: :send, reason: nil}}
      end
    else
      [] -> denied(:eperm)
      {:error, reason} -> denied(reason)
    end
  end

  # At most 256 timestamp and size pairs. Entries at the left endpoint
  # expire together, including multiple empty sends in the same clock tick.
  defp expire(queue, cutoff, calls, bytes) do
    case :queue.out(queue) do
      {{:value, {sent, size}}, rest} when sent <= cutoff ->
        expire(rest, cutoff, calls - 1, bytes - size)

      _ ->
        {calls, bytes, queue}
    end
  end

  defp owned(table) do
    case :ets.info(table, :owner) do
      owner when owner == self() -> :ok
      :undefined -> {:error, :closed}
      _ -> {:error, :eperm}
    end
  end

  defp denied(reason), do: {:error, Error.from_socket(:send, reason)}
end
