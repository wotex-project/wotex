defmodule Wotex.BACnet.RuntimeHandle do
  @moduledoc """
  Refers to an observed Property.

  `Wotex.Runtime` keeps it and uses it to stop observing. It works only for the process that it was made for. For
  `Wotex.BACnet.subscribe/2` there is `Wotex.BACnet.Subscription`.
  """

  @derive {Inspect, only: []}
  @enforce_keys [:pid, :generation]
  defstruct [:pid, :generation]
  @type t :: %__MODULE__{pid: pid(), generation: reference()}

  @doc false
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{pid: pid, generation: generation}),
    do: is_pid(pid) and is_reference(generation)

  def valid?(_), do: false
end
