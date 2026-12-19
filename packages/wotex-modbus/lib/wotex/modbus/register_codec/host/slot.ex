defmodule Wotex.Modbus.RegisterCodec.Host.Slot do
  @moduledoc false

  @type ticket :: {:decode, pid(), reference(), integer()}
  @type refusal ::
          :codec_unavailable
          | :instance_draining
          | :instance_not_ready
          | :invalid_configuration
          | :overloaded

  # Keep a pid as the public executor configuration. Publish only bounded
  # admission metadata. The host owns the unnamed table until it exits.
  @doc false
  @spec init() :: :ok
  def init do
    Process.put(__MODULE__, :opening)
    :ok
  end

  @doc false
  @spec ready() :: :ok
  def ready do
    table = :ets.new(__MODULE__, [:public, :set])
    reset(table)
    Process.put(__MODULE__, {:ready, table})
    :ok
  end

  @doc false
  @spec close() :: :ok
  def close do
    case Process.put(__MODULE__, :closing) do
      {:ready, table} ->
        unalias_slot(table)
        :ets.delete(table)

      _ ->
        :ok
    end

    :ok
  end

  @doc false
  @spec reserve(term()) :: {:ok, ticket()} | {:error, refusal()}
  def reserve(pid) when is_pid(pid) and node(pid) == node() do
    ticket = {:decode, self(), make_ref(), System.monotonic_time(:microsecond)}

    case :erlang.process_info(pid, {:dictionary, __MODULE__}) do
      {{:dictionary, __MODULE__}, {:ready, table}} ->
        claim(table, ticket)

      {{:dictionary, __MODULE__}, :closing} ->
        {:error, :instance_draining}

      {{:dictionary, __MODULE__}, :opening} ->
        {:error, :instance_not_ready}

      _ ->
        {:error, :codec_unavailable}
    end
  rescue
    ArgumentError -> {:error, :codec_unavailable}
  end

  def reserve(_), do: {:error, :invalid_configuration}

  @doc false
  @spec current?(term()) :: boolean()
  def current?(ticket) do
    case Process.get(__MODULE__) do
      {:ready, table} -> match?([{:decode, ^ticket, _}], :ets.lookup(table, :decode))
      _ -> false
    end
  end

  @doc false
  @spec release() :: :ok
  def release do
    {:ready, table} = Process.get(__MODULE__)
    unalias_slot(table)
    reset(table)
  end

  defp reset(table) do
    :ets.insert(table, {:decode, :free, :erlang.alias([:reply])})
    :ok
  end

  defp unalias_slot(table) do
    [{:decode, _, wake}] = :ets.lookup(table, :decode)
    :erlang.unalias(wake)
  end

  defp claim(table, ticket) do
    # Keep the wake alias attached to this reservation across the atomic claim.
    match = {{:decode, :free, :"$1"}, [], [{{:decode, {:const, ticket}, :"$1"}}]}

    case :ets.select_replace(table, [match]) do
      1 ->
        {:ok, ticket}

      0 ->
        check_holder(table)
        {:error, :overloaded}
    end
  end

  # Before delivery there may be no caller monitor. Only the first wake
  # reaches the host, even if every contender dies immediately after sending.
  # A release invalidates the alias before publishing the next free slot.
  defp check_holder(table) do
    case :ets.lookup(table, :decode) do
      [{:decode, {:decode, holder, _, _} = ticket, wake}] ->
        unless Process.alive?(holder), do: send(wake, {__MODULE__, ticket})

      _ ->
        :ok
    end
  end
end
