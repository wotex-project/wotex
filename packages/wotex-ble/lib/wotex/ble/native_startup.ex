defmodule Wotex.BLE.NativeStartup do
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
      not local_alive?(owner) -> {:error, Error.new(:disconnected)}
      not local_alive?(starter) -> {:error, Error.new(:disconnected)}
      true -> {:ok, remaining}
    end
  end

  defp local_alive?(pid), do: node(pid) == node() and Process.alive?(pid)
end
