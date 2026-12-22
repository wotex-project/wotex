defmodule Wotex.Thread.Session do
  @moduledoc """
  An open connection to a Thread node.

  You get it from `Wotex.Thread.connect/1` and give it to the other functions. `timeout` is the time for each
  request. Close it with `Wotex.Thread.disconnect/1`, or use `Wotex.Thread.with_connection/2`.

  Inspecting it does not show the handle of the client.
  """

  @derive {Inspect, only: [:client, :timeout]}
  @enforce_keys [:client, :handle, :timeout]
  defstruct [:client, :handle, :timeout]

  @type t :: %__MODULE__{client: module(), handle: term(), timeout: pos_integer()}

  @doc "Validates the exact Session shape without consulting or starting its client."
  @spec validate(term()) :: :ok | {:error, Wotex.Thread.Error.t()}
  def validate(%__MODULE__{client: client, timeout: timeout} = session)
      when map_size(session) == 4 and is_atom(client) and client not in [nil, true, false] and
             is_integer(timeout) and timeout in 1..60_000,
      do: :ok

  def validate(_), do: {:error, Wotex.Thread.Error.new(:invalid_session)}
end
