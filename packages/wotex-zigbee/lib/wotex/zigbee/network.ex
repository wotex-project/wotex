defmodule Wotex.Zigbee.Network do
  @moduledoc """
  Reads what the coordinator says about itself and its network.

  Use `Wotex.Zigbee.inspect_network/2`; this module has the messages and types behind it.

  | Part | Contents |
  | --- | --- |
  | Device | IEEE address, short address, capabilities, state and up to 64 connected devices |
  | Network | Short address, state, PAN and extended PAN, parent and channel |

  Values that are unknown or not set yet are returned as they are. Getting an answer does
  not mean that the network works or is secure.

  Reading changes nothing, and never includes keys or counters.

  The messages are those of TI SDK 2.30.00.34, described in SWRA198 revision 1.14, sections
  3.10.1.1 and 3.12.1.48.
  """

  alias Wotex.Zigbee.{Error, Frame}

  @type phase :: :device_info | :network_info
  @type device_info :: %{
          status: byte(),
          coordinator_ieee: <<_::64>>,
          network_address: 0..65_535,
          capabilities: byte(),
          device_state: byte(),
          associated_routes: [0..65_535]
        }
  @type network_info :: %{
          network_address: 0..65_535,
          device_state: byte(),
          pan_id: 0..65_535,
          parent_address: 0..65_535,
          extended_pan_id: <<_::64>>,
          parent_ieee: <<_::64>>,
          channel: byte()
        }

  @doc "Builds one empty-payload metadata query without performing serial I/O."
  @spec frame(phase()) :: {:ok, Frame.t()} | {:error, Error.t()}
  def frame(:device_info), do: {:ok, %Frame{type: :sreq, subsystem: 7, id: 0, payload: <<>>}}
  def frame(:network_info), do: {:ok, %Frame{type: :sreq, subsystem: 5, id: 0x50, payload: <<>>}}
  def frame(_), do: failure(:invalid_command)

  @doc """
  Reads what the coordinator says about itself and its devices.

  It has at most 64 devices, in the order of the coordinator. Double and unusual addresses are kept. Look at the status first: if
  it failed, the address is not reliable.
  """
  @spec device_info(binary()) :: {:ok, device_info()} | {:error, Error.t()}
  def device_info(
        <<status, ieee::binary-size(8), address::little-16, capabilities, state, count,
          routes::binary>>
      )
      when count <= 64 and byte_size(routes) == count * 2 do
    {:ok,
     %{
       status: status,
       coordinator_ieee: ieee,
       network_address: address,
       capabilities: capabilities,
       device_state: state,
       associated_routes: for(<<route::little-16 <- routes>>, do: route)
     }}
  end

  def device_info(_), do: failure(:invalid_frame)

  @doc """
  Reads what the coordinator says about its network, in 24 bytes.

  There is no status in it. Without a network, the addresses and channel have unusual values, which are kept.

  The documentation (revision 1.14) shows another layout. The firmware has a byte for the state after the short address, and one
  byte for the channel.
  """
  @spec network_info(binary()) :: {:ok, network_info()} | {:error, Error.t()}
  def network_info(
        <<address::little-16, state, pan::little-16, parent::little-16,
          extended_pan::binary-size(8), parent_ieee::binary-size(8), channel>>
      ),
      do:
        {:ok,
         %{
           network_address: address,
           device_state: state,
           pan_id: pan,
           parent_address: parent,
           extended_pan_id: extended_pan,
           parent_ieee: parent_ieee,
           channel: channel
         }}

  def network_info(_), do: failure(:invalid_frame)

  defp failure(kind), do: {:error, %Error{kind: kind, operation: :network}}
end
