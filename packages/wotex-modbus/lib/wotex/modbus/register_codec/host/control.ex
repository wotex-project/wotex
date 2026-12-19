defmodule Wotex.Modbus.RegisterCodec.Host.Control do
  @moduledoc false

  @type operation :: :await_ready | :stop
  @type ticket :: {operation(), {pid(), reference()}, reference()}
  @type refusal ::
          :codec_unavailable | :instance_draining | :invalid_configuration | :overloaded

  # Each operation has one independent slot, including during driver startup.
  # Only the Host replaces a notification alias or consumes a reservation.
  @doc false
  @spec init() :: :ok
  def init do
    table = :ets.new(__MODULE__, [:set, :public])
    reset(table, :await_ready)
    reset(table, :stop)
    Process.put(__MODULE__, {:open, table})
    :ok
  end

  @doc false
  @spec closing() :: :ok
  def closing do
    {:open, table} = Process.get(__MODULE__)
    Process.put(__MODULE__, {:closing, table})
    :ok
  end

  @doc false
  @spec call(term(), operation()) :: {:reply, term()} | {:error, refusal()}
  def call(host, op) do
    case reserve(host, op) do
      {:ok, {^op, {_, tag}, wake}} -> request(host, op, tag, wake)
      {:error, reason} -> {:error, reason}
      _ -> {:error, :codec_unavailable}
    end
  end

  defp request(host, op, tag, wake) do
    monitor = Process.monitor(host)
    notify(op, wake)

    receive do
      {^tag, reply} ->
        Process.demonitor(monitor, [:flush])
        {:reply, reply}

      {:DOWN, ^monitor, :process, ^host, _} ->
        {:error, :codec_unavailable}
    end
  end

  @doc false
  @spec reserve(term(), operation()) :: {:ok, ticket()} | {:error, refusal()}
  def reserve(host, op) when is_pid(host) and node(host) == node() do
    case :erlang.process_info(host, {:dictionary, __MODULE__}) do
      {{:dictionary, __MODULE__}, {:closing, _}} when op == :await_ready ->
        {:error, :instance_draining}

      {{:dictionary, __MODULE__}, {phase, table}}
      when phase in [:open, :closing] and host != self() ->
        claim(table, op)

      _ ->
        {:error, :codec_unavailable}
    end
  rescue
    ArgumentError -> {:error, :codec_unavailable}
  end

  def reserve(_, _), do: {:error, :invalid_configuration}

  defp claim(table, op) do
    from = {self(), make_ref()}
    match = {{op, :free, :"$1"}, [], [{{op, {:const, from}, :"$1"}}]}

    case :ets.select_replace(table, [match]) do
      1 ->
        [ticket] = :ets.lookup(table, op)
        {:ok, ticket}

      0 ->
        check_holder(table, op)
        {:error, :overloaded}
    end
  end

  # If a claimant died between reserve and notify, complete only its
  # notification. The one-shot alias accepts at most one signal, even
  # when many contenders observe the loss before the Host can run.
  defp check_holder(table, op) do
    case :ets.lookup(table, op) do
      [{^op, {holder, _}, wake}] ->
        unless Process.alive?(holder), do: notify(op, wake)

      _ ->
        :ok
    end
  end

  defp notify(op, wake), do: send(wake, {__MODULE__, op, wake})

  @doc false
  @spec take(operation(), reference()) :: {:ok, GenServer.from()} | :stale
  def take(op, wake) do
    {_, table} = Process.get(__MODULE__)

    case :ets.lookup(table, op) do
      [{^op, {_, _} = from, ^wake}] ->
        true = :ets.update_element(table, op, {2, :received})
        {:ok, from}

      _ ->
        :stale
    end
  end

  @doc false
  @spec ready(GenServer.from() | nil) :: :ok
  def ready(nil), do: :ok

  def ready(from) do
    {:open, table} = Process.get(__MODULE__)
    reset(table, :await_ready)
    GenServer.reply(from, :ok)
  end

  defp reset(table, op), do: :ets.insert(table, {op, :free, :erlang.alias([:reply])})
end
