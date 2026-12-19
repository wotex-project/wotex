defmodule Wotex.BLE.NativeOwnership do
  @moduledoc false

  alias Wotex.BLE.Error

  @doc """
  Returns the remaining startup budget in milliseconds while both local
  participants are alive. A successful receipt can precede a queued process
  exit or timer message, so each step checks the original deadline again.
  """
  @spec remaining(pid(), GenServer.from(), integer(), atom() | nil) ::
          {:ok, pos_integer()} | {:error, Error.t()}
  def remaining(owner, {starter, _}, deadline, field \\ nil) do
    remaining = deadline - System.monotonic_time(:millisecond)

    cond do
      remaining <= 0 -> {:error, Error.new(:timeout, field)}
      not (local_alive?(owner) and local_alive?(starter)) -> {:error, Error.new(:disconnected)}
      true -> {:ok, remaining}
    end
  end

  @doc "Checks session and in-flight call ownership independently of monitor delivery."
  @spec retained?(pid(), nil | %{required(:from) => GenServer.from()}) :: boolean()
  def retained?(owner, nil), do: local_alive?(owner)
  def retained?(owner, %{from: {caller, _}}), do: local_alive?(owner) and local_alive?(caller)

  @doc "Checks whether the given local process still exists without contacting other nodes."
  @spec local_alive?(pid()) :: boolean()
  def local_alive?(pid), do: is_pid(pid) and node(pid) == node() and Process.alive?(pid)
end
