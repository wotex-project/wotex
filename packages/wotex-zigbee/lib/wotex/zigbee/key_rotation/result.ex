defmodule Wotex.Zigbee.KeyRotation.Result do
  @moduledoc """
  Shows how far the replacement of the network key got.

  | `outcome` | Meaning |
  | --- | --- |
  | `:observed_cohort_after_switch` | Both commands were accepted, the network is the same and every named device answered |
  | `:partial` | Some of it was seen |
  | `:unconfirmed` | Not known |

  `update` and `switch` are the answers of the coordinator to each command. Also after a
  failure, the new key can be stored or the switch can still happen. `before`,
  `before_switch` and `after` are what the coordinator said about its network. That does not
  include the key number or the counters.

  `activation` is always `:unconfirmed`, because no answer shows which key was used. Check the
  key and the counters in another way before you trust the change.

  Every device that you named has a result, also if it was not asked. After a key was written,
  the coordinator process stops. Nothing is undone.
  """

  alias Wotex.Zigbee.{ChannelMigration, Error, KeyRotation, Reply}
  alias Wotex.Zigbee.Network.Snapshot

  @enforce_keys [
    :request,
    :owner_epoch,
    :before,
    :before_switch,
    :after,
    :update,
    :switch,
    :peers,
    :outcome,
    :activation,
    :issue
  ]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          request: KeyRotation.t(),
          owner_epoch: reference(),
          before: Snapshot.t() | nil,
          before_switch: Snapshot.t() | nil,
          after: Snapshot.t() | nil,
          update: Reply.t() | nil,
          switch: Reply.t() | nil,
          peers: [ChannelMigration.Result.peer_result()],
          outcome: :observed_cohort_after_switch | :partial | :unconfirmed,
          activation: :unconfirmed,
          issue: Error.kind() | nil
        }
end
