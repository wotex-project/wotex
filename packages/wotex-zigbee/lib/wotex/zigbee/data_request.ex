defmodule Wotex.Zigbee.DataRequest do
  @moduledoc """
  A message to a device.

  | Member | Meaning |
  | --- | --- |
  | `peer_ieee` | The fixed address of the device: the eight bytes from its interview |
  | `route_address` | Its short address now. It can change when the device joins again |
  | `correlation_id` | Your own reference |

  The first and last are not sent. They are for you, to connect the answer to the request.
  Check with `Wotex.Zigbee.Routes` that the short address still belongs to the device; this
  package does not guess it.

  Keep the request to recognise the later answers. When the coordinator accepts it, the
  device has not received it yet.

  A request has no field for keys. They stay in the coordinator.
  """

  alias Wotex.Zigbee.Error

  @enforce_keys [
    :peer_ieee,
    :route_address,
    :destination_endpoint,
    :source_endpoint,
    :cluster,
    :transaction,
    :correlation_id,
    :data
  ]
  defstruct [
    :peer_ieee,
    :route_address,
    :destination_endpoint,
    :source_endpoint,
    :cluster,
    :transaction,
    :correlation_id,
    :data,
    radius: 5,
    aps_ack: true,
    aps_security: true
  ]

  @type t :: %__MODULE__{
          peer_ieee: <<_::64>>,
          route_address: 0..0xFFFE,
          destination_endpoint: 1..240,
          source_endpoint: 1..240,
          cluster: 0..0xFFFF,
          transaction: byte(),
          correlation_id: binary(),
          data: binary(),
          radius: 1..30,
          aps_ack: boolean(),
          aps_security: boolean()
        }

  @allowed ~w(peer_ieee route_address destination_endpoint source_endpoint cluster transaction correlation_id data radius aps_ack aps_security)a

  @doc "Builds a finite request and rejects missing, duplicate or unknown fields."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(options) when is_list(options) do
    if Keyword.keyword?(options) and Enum.all?(Keyword.keys(options), &(&1 in @allowed)) and
         length(options) == length(Enum.uniq(Keyword.keys(options))) do
      request = struct(__MODULE__, options)
      if valid?(request), do: {:ok, request}, else: invalid()
    else
      invalid()
    end
  end

  def new(_), do: invalid()

  @doc "Checks a request again after a caller has copied or modified its struct."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = request) do
    map_size(request) == length(@allowed) + 1 and
      Enum.all?(@allowed, &Map.has_key?(request, &1)) and
      valid_target?(request) and valid_transfer?(request)
  end

  def valid?(_), do: false

  defp valid_target?(request) do
    valid_ieee?(request.peer_ieee) and
      in_range?(request.route_address, 0, 0xFFFE) and
      in_range?(request.destination_endpoint, 1, 240) and
      in_range?(request.source_endpoint, 1, 240) and
      in_range?(request.cluster, 0, 0xFFFF)
  end

  defp valid_transfer?(request) do
    in_range?(request.transaction, 0, 255) and
      is_binary(request.correlation_id) and
      byte_size(request.correlation_id) in 1..64 and
      is_binary(request.data) and byte_size(request.data) <= 128 and
      in_range?(request.radius, 1, 30) and
      is_boolean(request.aps_ack) and is_boolean(request.aps_security)
  end

  defp valid_ieee?(<<value::64>>), do: value not in [0, 0xFFFFFFFFFFFFFFFF]
  defp valid_ieee?(_), do: false

  defp in_range?(value, minimum, maximum),
    do: is_integer(value) and value >= minimum and value <= maximum

  defp invalid, do: {:error, %Error{kind: :invalid_command, operation: :request}}
end
