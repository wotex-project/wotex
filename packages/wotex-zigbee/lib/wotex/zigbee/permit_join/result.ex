defmodule Wotex.Zigbee.PermitJoin.Result do
  @moduledoc """
  The answer of the coordinator when you open or close the network for new devices.

  | Status | Meaning |
  | --- | --- |
  | `:ncp_admitted` | The coordinator accepted it |
  | `:ncp_rejected` | It refused |
  | `:unconfirmed` | Not known; the reason is included |

  Accepted does not mean that a device has joined. New devices are in the events of the coordinator. Those do not say which
  request they belong to. Also check whether events were dropped.
  """

  alias Wotex.Zigbee.{Error, PermitJoin, Reply}
  alias Wotex.Zigbee.Network.Snapshot

  @enforce_keys [:request, :owner_epoch, :network, :admission, :outcome, :issue]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          request: PermitJoin.t(),
          owner_epoch: reference(),
          network: Snapshot.t(),
          admission: Reply.t() | nil,
          outcome: :ncp_admitted | :ncp_rejected | :unconfirmed,
          issue: Error.kind() | nil
        }
end
