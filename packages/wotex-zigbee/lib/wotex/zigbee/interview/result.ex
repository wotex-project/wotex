defmodule Wotex.Zigbee.Interview.Result do
  @moduledoc """
  Shows what a device told about itself.

  `outcome` is `:complete` if every question was answered without a problem. With `:partial`,
  look at the `issues` of each step to see what is missing or wrong. Everything that did
  arrive is kept.

  `identity_matches` says that the device answered with the IEEE address and short address
  that you expected. This is not proof of identity: the answers are not signed and anyone can
  copy them.

  ## Endpoints

  The list of endpoints is kept exactly as the device sent it. Three things are reported, each
  at most once and in this order:

  | Issue | Meaning |
  | --- | --- |
  | `:invalid_endpoint` | 0 or 255. Not asked further |
  | `:unsupported_endpoint` | 241 to 254, which are reserved. Not asked further |
  | `:endpoint_order` | The numbers are not in ascending order |

  The rules are in ZigBee document 05-3474-21, section 2.3.2.5.1. The same number twice in a
  row is not a problem.

  ## Other answers

  Attributes keep their order, status, type and bytes, also if one occurs twice. Answers that
  do not belong to a question stay in the normal event queue of the coordinator process.
  """

  alias Wotex.Zigbee.{Event, Reply, ZCL}

  @enforce_keys [:peer_ieee, :route_address, :owner_epoch, :outcome, :identity_matches, :steps]
  defstruct [:peer_ieee, :route_address, :owner_epoch, :outcome, :identity_matches, :steps]

  @type stage :: :identity | :node | :active | {:simple, byte()} | {:basic, byte()}
  @type step :: %{
          stage: stage(),
          admission: Reply.t() | nil,
          response: Event.t() | nil,
          confirmation: Event.t() | nil,
          attributes: ZCL.decoded() | nil,
          issues: [atom()]
        }
  @type t :: %__MODULE__{
          peer_ieee: <<_::64>>,
          route_address: 0..0xFFF7,
          owner_epoch: reference(),
          outcome: :complete | :partial,
          identity_matches: boolean(),
          steps: [step()]
        }
end
