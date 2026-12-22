defmodule Wotex.Zigbee.PermitJoin do
  @moduledoc """
  Opens the network for new devices for a short time, or closes it.

  Create a request with `new/1` and send it with `Wotex.Zigbee.permit_join/4`. The duration
  is 1 to 254 seconds, or 0 to close the network. A duration of 255, which would keep it open
  forever, is not accepted.

  The request names the coordinator and the network: IEEE address, extended PAN, PAN and
  channel. They are compared with the real ones first, so you cannot open the wrong network.
  Your `Wotex.Zigbee.Credentials` module must also give permission.

  Only the coordinator itself is opened, not other routers.

  The coordinator accepting the command does not prove that the network is open or closed, or
  that a device joined securely. The result keeps each answer separately.
  """

  alias Wotex.Zigbee.{Error, Frame}
  alias Wotex.Zigbee.Network.{Identity, Snapshot}

  @enforce_keys [
    :coordinator_ieee,
    :extended_pan_id,
    :pan_id,
    :channel,
    :duration_s,
    :tc_significance,
    :correlation_id
  ]
  defstruct @enforce_keys

  @type t :: %__MODULE__{
          coordinator_ieee: <<_::64>>,
          extended_pan_id: <<_::64>>,
          pan_id: 0..65_534,
          channel: 11..26,
          duration_s: 0..254,
          tc_significance: 0 | 1,
          correlation_id: binary()
        }
  @type response :: %{source_address: 0..65_535, status: byte()}
  @type indication :: %{duration_s: byte()}

  @doc "Builds an inert request with an explicit expected network and finite duration."
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(options) do
    if Keyword.keyword?(options) and length(options) == length(@enforce_keys) and
         Enum.sort(Keyword.keys(options)) == Enum.sort(@enforce_keys) do
      request = struct(__MODULE__, options)
      if valid?(request), do: {:ok, request}, else: failure(:invalid_value)
    else
      failure(:invalid_value)
    end
  end

  @doc "Revalidates every field, rejecting copied values with foreign or missing fields."
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = request) do
    map_size(request) == 8 and Enum.all?(@enforce_keys, &Map.has_key?(request, &1)) and
      Identity.valid?(request) and
      in_range?(request.duration_s, 0, 254) and request.tc_significance in [0, 1] and
      is_binary(request.correlation_id) and byte_size(request.correlation_id) in 1..64
  end

  def valid?(_), do: false

  @doc "Builds the exact five-byte MT request for address mode 2 and coordinator address 0."
  @spec frame(t()) :: {:ok, Frame.t()} | {:error, Error.t()}
  def frame(request) do
    if valid?(request) do
      {:ok,
       %Frame{
         type: :sreq,
         subsystem: 5,
         id: 0x36,
         payload: <<2, 0::little-16, request.duration_s, request.tc_significance>>
       }}
    else
      failure(:invalid_value)
    end
  end

  @doc "Checks expected identity against complete matching coordinator metadata, without granting authority."
  @spec matches_snapshot?(t(), Snapshot.t()) :: boolean()
  def matches_snapshot?(request, snapshot) do
    valid?(request) and Identity.matches_snapshot?(request, snapshot)
  end

  @doc "Decodes a raw management response; it carries no duration or transaction token."
  @spec response(binary()) :: {:ok, response()} | {:error, Error.t()}
  def response(<<source::little-16, status>>),
    do: {:ok, %{source_address: source, status: status}}

  def response(_), do: failure(:invalid_frame)

  @doc "Decodes a local change indication, preserving even an unsupported reported duration."
  @spec indication(binary()) :: {:ok, indication()} | {:error, Error.t()}
  def indication(<<duration>>), do: {:ok, %{duration_s: duration}}
  def indication(_), do: failure(:invalid_frame)

  defp in_range?(value, low, high), do: is_integer(value) and value >= low and value <= high
  defp failure(kind), do: {:error, %Error{kind: kind, operation: :permit_join}}
end
