defmodule Wotex.Zigbee.Interview do
  @moduledoc """
  Asks a device what it is.

  Create the settings with this module and start the interview with `Wotex.Zigbee`. It asks for:

  1. the IEEE address;
  2. the node description;
  3. the list of endpoints;
  4. the description of each endpoint from 1 to 240, once;
  5. name, manufacturer and versions, if an endpoint has the Home Automation profile (`0x0104`)
     and the Basic cluster (`0x0000`).

  You supply the IEEE address and short address that you expect, and an endpoint of the
  coordinator that is already registered.

  The attributes of step 5 are ZCLVersion (`0x0000`), ManufacturerName (`0x0004`),
  ModelIdentifier (`0x0005`) and ClusterRevision (`0xFFFD`), from ZCL document 07-5123
  revision 8. The device chooses these texts, so do not trust them.

  `max_endpoints` is 16 by default and at most 77. It counts the complete list, also double
  numbers. A list that is not in order, or has other endpoints, gives a partial
  result. All questions share one deadline.

  An interview changes nothing on the device. It does not prove that the device is what it
  says.
  """

  alias Wotex.Zigbee.Error

  @enforce_keys [:peer_ieee, :route_address, :source_endpoint]
  defstruct [
    :peer_ieee,
    :route_address,
    :source_endpoint,
    max_endpoints: 16,
    basic_attributes: [0x0000, 0x0004, 0x0005, 0xFFFD]
  ]

  @type t :: %__MODULE__{
          peer_ieee: <<_::64>>,
          route_address: 0..0xFFF7,
          source_endpoint: 1..240,
          max_endpoints: 1..77,
          basic_attributes: [0x0000 | 0x0004 | 0x0005 | 0xFFFD]
        }

  @allowed ~w(peer_ieee route_address source_endpoint max_endpoints basic_attributes)a

  @doc "Builds a pure interview policy, rejecting missing, duplicate and unknown options."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(options) when is_list(options) do
    if Keyword.keyword?(options) and length(options) == length(Enum.uniq(Keyword.keys(options))) and
         Enum.all?(Keyword.keys(options), &(&1 in @allowed)) do
      request = struct(__MODULE__, options)
      if valid?(request), do: {:ok, request}, else: invalid()
    else
      invalid()
    end
  end

  def new(_), do: invalid()

  @doc "Revalidates a copied policy at the receiver boundary."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = request) do
    map_size(request) == 6 and valid_ieee?(request.peer_ieee) and
      in_range?(request.route_address, 0, 0xFFF7) and
      in_range?(request.source_endpoint, 1, 240) and
      in_range?(request.max_endpoints, 1, 77) and
      is_list(request.basic_attributes) and length(request.basic_attributes) in 1..4 and
      length(request.basic_attributes) == length(Enum.uniq(request.basic_attributes)) and
      Enum.all?(request.basic_attributes, &(&1 in [0, 4, 5, 0xFFFD]))
  end

  def valid?(_), do: false

  defp valid_ieee?(<<value::64>>), do: value not in [0, 0xFFFFFFFFFFFFFFFF]
  defp valid_ieee?(_), do: false
  defp in_range?(value, first, last), do: is_integer(value) and value in first..last
  defp invalid, do: {:error, %Error{kind: :invalid_value, operation: :interview}}
end
