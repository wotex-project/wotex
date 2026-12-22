defmodule Wotex.Thread.Subscription do
  @moduledoc """
  Refers to a subscription to the state of a node.

  You get it from `Wotex.Thread.subscribe/2`. Messages have its `reference`:

  | Message | Meaning |
  | --- | --- |
  | `{:wotex_thread, reference, {:ok, %Wotex.Thread.State{}, %{changed_flags: flags}}}` | The new state |
  | `{:wotex_thread, reference, {:error, %Wotex.Thread.Error{}}}` | The subscription has ended |

  Stop it with `Wotex.Thread.unsubscribe/2`.
  """

  @derive {Inspect, only: [:generation]}
  @enforce_keys [:pid, :reference, :generation]
  defstruct @enforce_keys

  @typedoc "A subscription to the state. It works only with the connection that made it."
  @type t :: %__MODULE__{pid: pid(), reference: reference(), generation: pos_integer()}

  @doc "Validates the exact field types of a handle without contacting its owner."
  @spec validate(term()) :: :ok | {:error, Wotex.Thread.Error.t()}
  def validate(%__MODULE__{pid: pid, reference: reference, generation: generation} = handle)
      when map_size(handle) == 4 and is_pid(pid) and node(pid) == node() and
             is_reference(reference) and is_integer(generation) and
             generation in 1..0xFFFFFFFFFFFFFFFE,
      do: :ok

  def validate(_), do: {:error, Wotex.Thread.Error.new(:invalid_subscription)}
end
