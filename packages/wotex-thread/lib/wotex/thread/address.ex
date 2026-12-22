defmodule Wotex.Thread.Address do
  @moduledoc """
  Checks a request for one value.

  | `type` | Value |
  | --- | --- |
  | `:state` | The role of the node |
  | `:version` | The version of OpenThread |
  | `:network_name` | The name of the network |
  | `:rloc16` | The short address of the node |

  Nothing else is accepted, so you cannot send another command to the daemon by accident.
  """
  alias Wotex.Thread.Error

  @doc "Checks that a request only reads something from the daemon."
  @spec validate_message(term()) :: :ok | {:error, Error.t()}
  def validate_message(%{type: type} = message)
      when map_size(message) == 1 and type in [:state, :version, :network_name, :rloc16],
      do: :ok

  def validate_message(_), do: {:error, Error.new(:unsupported_operation)}
end
