defmodule Wotex.Zigbee.Error do
  @moduledoc """
  An error from this package.

  Use `kind` to decide what to do and `operation` to see where it happened. An error never
  contains received bytes, keys or texts from a device or the operating system, so you can
  log it.
  """

  defexception [:kind, :operation]

  @type kind ::
          :invalid_config
          | :invalid_frame
          | :invalid_command
          | :invalid_value
          | :unsupported_profile
          | :version_mismatch
          | :firmware_unavailable
          | :firmware_mismatch
          | :overload
          | :timeout
          | :coordinator_lost
          | :stale_handle
          | :serial
          | :status_failure
          | :correlation_exhausted
          | :stale_epoch
          | :stale_observation
          | :unknown_route
          | :route_conflict
          | :route_expired
          | :route_mismatch
          | :network_mismatch
          | :credentials
          | :credential_denied
          | :continuity_unconfirmed
          | :stale_backup
          | :counter_exhausted
          | :isolation_unconfirmed
          | :security_mismatch

  @type t :: %__MODULE__{kind: kind(), operation: atom()}

  @impl Exception
  def message(%__MODULE__{kind: kind, operation: operation}),
    do: "Zigbee #{operation} failed: #{kind}"
end
