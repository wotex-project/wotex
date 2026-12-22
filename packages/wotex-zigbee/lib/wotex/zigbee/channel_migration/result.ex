defmodule Wotex.Zigbee.ChannelMigration.Result do
  @moduledoc """
  Shows how far a move to another channel got.

  | `outcome` | Meaning |
  | --- | --- |
  | `:observed_cohort` | The coordinator is on the new channel and every device that you named answered |
  | `:partial` | Some of it was seen |
  | `:unconfirmed` | Not known |

  `before` and `after` are what the coordinator said about its network. `admission` says that
  it accepted the command, not that other devices heard it.

  `peers` has a result for each device that you named, also if it was not asked. A device that
  answered was reached after the coordinator changed channel. Devices that you did not name
  are not in the result.

  Once the command was sent, the coordinator process stops after these checks. Open it again
  to continue. Nothing is moved back, reset or joined again automatically.
  """

  alias Wotex.Zigbee.{ChannelMigration, Error, Event, Reply, ZCL}
  alias Wotex.Zigbee.Network.Snapshot

  @enforce_keys [:request, :owner_epoch, :before, :after, :admission, :peers, :outcome, :issue]
  defstruct @enforce_keys

  @type peer_result :: %{
          peer: ChannelMigration.peer(),
          token: byte(),
          admission: Reply.t() | nil,
          confirmation: Event.t() | nil,
          response: Event.t() | nil,
          attributes: ZCL.decoded() | nil,
          outcome: :responsive | :ncp_rejected | :aps_failed | :unconfirmed,
          issue: Error.kind() | nil
        }
  @type t :: %__MODULE__{
          request: ChannelMigration.t(),
          owner_epoch: reference(),
          before: Snapshot.t() | nil,
          after: Snapshot.t() | nil,
          admission: Reply.t() | nil,
          peers: [peer_result()],
          outcome: :observed_cohort | :partial | :unconfirmed,
          issue: Error.kind() | nil
        }
end
