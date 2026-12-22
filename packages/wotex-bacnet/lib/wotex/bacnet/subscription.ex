defmodule Wotex.BACnet.Subscription do
  @moduledoc """
  Refers to a subscription to a value.

  You get it from `Wotex.BACnet.subscribe/2`. Messages have its `reference`:

  | Message | Meaning |
  | --- | --- |
  | `{:wotex_bacnet, reference, {:ok, value, metadata}}` | A new value |
  | `{:wotex_bacnet, reference, {:error, error}}` | The subscription has ended |

  Stop it with `Wotex.BACnet.unsubscribe/2`, with the same session. `valid?/1` checks only the form, not whether it is
  still active.
  """

  @enforce_keys [:pid, :reference, :generation, :session_generation]
  @derive {Inspect, only: []}
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          pid: pid(),
          reference: reference(),
          generation: reference(),
          session_generation: reference()
        }

  @doc "Checks handle field types without consulting processes or issuing protocol requests."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{
        pid: pid,
        reference: ref,
        generation: generation,
        session_generation: session
      }),
      do: is_pid(pid) and is_reference(ref) and is_reference(generation) and is_reference(session)

  def valid?(_), do: false
end
