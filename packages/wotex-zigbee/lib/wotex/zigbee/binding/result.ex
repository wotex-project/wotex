defmodule Wotex.Zigbee.Binding.Result do
  @moduledoc """
  Shows whether a device accepted a binding.

  | `outcome` | Meaning |
  | --- | --- |
  | `:peer_reported_success` | The device says that it did it |
  | `:peer_reported_failure` | The device refused |
  | `:unconfirmed` | The coordinator refused, or no answer came in time; see `issue` |

  The answer of a device contains only its address and a status. It does not repeat the
  endpoint, cluster or target. Those fields in `request` are what you asked, not what the
  device confirmed.

  Because answers look alike, a device can get only one bind and one unbind from the same
  coordinator process, also for another cluster. The next one is refused with
  `:correlation_exhausted`. Start the coordinator process again to send more.

  If the device answered but the coordinator refused the command, the result is
  `:unconfirmed`.

  The answer does not say whether it was secured. A binding also does not prove that reports
  will arrive.
  """

  alias Wotex.Zigbee.{Binding, Error, Event, Reply}

  @enforce_keys [:request, :owner_epoch, :outcome, :admission, :response, :issue]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          request: Binding.t(),
          owner_epoch: reference(),
          outcome: :peer_reported_success | :peer_reported_failure | :unconfirmed,
          admission: Reply.t() | nil,
          response: Event.t() | nil,
          issue: Error.kind() | :ncp_rejected | nil
        }
end
