defmodule Wotex.UDP.Handle do
  @moduledoc """
  Opaque capability for one explicitly started UDP owner epoch.

  Pass this value to `Wotex.UDP` functions without inspecting or persisting
  its fields. A stopped owner cannot be reactivated by OS descriptor reuse.
  """

  @enforce_keys [
    :owner,
    :epoch,
    :admission,
    :max_timeout_ms,
    :max_datagram_bytes,
    :max_pending_calls,
    :max_queued_send_bytes
  ]
  defstruct @enforce_keys

  @opaque t :: %__MODULE__{
            owner: pid(),
            epoch: reference(),
            admission: Wotex.UDP.Admission.t(),
            max_timeout_ms: pos_integer(),
            max_datagram_bytes: 1..65_507,
            max_pending_calls: pos_integer(),
            max_queued_send_bytes: pos_integer()
          }

  @doc """
  Reads the live owner's payload limit without reserving an operation.

  A stopped owner, stale epoch or changed handle returns `:error`. The owner
  still checks the handle and payload independently when accepting a send.
  """
  @spec max_datagram_bytes(term()) :: 1..65_507 | :error
  def max_datagram_bytes(%__MODULE__{owner: owner, max_datagram_bytes: maximum} = handle)
      when is_integer(maximum) and maximum in 1..65_507 do
    case Wotex.UDP.Owner.handle(owner) do
      {:ok, ^handle} -> maximum
      _ -> :error
    end
  end

  def max_datagram_bytes(_), do: :error
end
