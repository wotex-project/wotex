defmodule Wotex.UDP.Error do
  @moduledoc """
  An error from the UDP package.

  `kind` says what went wrong and `operation` in which call. `reason` can have the error of the operating
  system. An error has no addresses or packet contents, so you can log it.

  `Wotex.UDP` explains the errors that you can expect in normal use. Some others:

  | Kind | Meaning |
  | --- | --- |
  | `:permission` | The system does not allow it |
  | `:membership_mismatch` | A packet arrived for a group that you did not join. It was dropped |
  | `:datagram_too_large` | The packet is over the limit |
  | `:socket` | Another error of the system; see `reason` |
  """

  defexception [:kind, :operation, :reason]

  @type kind ::
          :invalid_endpoint
          | :invalid_config
          | :invalid_deadline
          | :invalid_batch_size
          | :datagram_too_large
          | :invalid_datagram
          | :invalid_handle
          | :broadcast_disabled
          | :multicast_disabled
          | :membership_mismatch
          | :unsupported_feature
          | :overload
          | :address_family
          | :timeout
          | :permission
          | :closed
          | :owner_lost
          | :stale_handle
          | :socket

  @type t :: %__MODULE__{kind: kind(), operation: atom(), reason: atom() | nil}

  @impl Exception
  def message(%__MODULE__{kind: kind, operation: operation}) do
    "UDP #{operation} failed: #{kind}"
  end

  @doc "Classifies a socket result without retaining payloads or raw arguments."
  @spec from_socket(atom(), term()) :: t()
  def from_socket(operation, reason) do
    kind =
      case reason do
        :timeout -> :timeout
        :eacces -> :permission
        :eperm -> :permission
        :enoprotoopt -> :unsupported_feature
        :eopnotsupp -> :unsupported_feature
        :enotsup -> :unsupported_feature
        {:invalid, {:socket_option, {_, _}}} -> :unsupported_feature
        :enobufs -> :overload
        :emsgsize -> :datagram_too_large
        :closed -> :closed
        _ -> :socket
      end

    %__MODULE__{kind: kind, operation: operation, reason: safe_reason(reason)}
  end

  defp safe_reason(reason) when is_atom(reason), do: reason
  defp safe_reason(_), do: nil
end
