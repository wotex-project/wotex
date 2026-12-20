defmodule Wotex.Zigbee.Network.Identity do
  @moduledoc false

  alias Wotex.Zigbee.Network.Snapshot

  @doc false
  @spec valid?(map()) :: boolean()
  def valid?(%{coordinator_ieee: ieee, extended_pan_id: extended, pan_id: pan, channel: channel}) do
    identity?(ieee) and identity?(extended) and pan in 0..65_534 and channel in 11..26
  end

  def valid?(_), do: false

  @doc false
  @spec matches_snapshot?(map(), Snapshot.t()) :: boolean()
  def matches_snapshot?(expected, snapshot) do
    if Snapshot.valid?(snapshot) and snapshot.outcome == :observed and
         snapshot.consistency == :matching do
      [%{value: device}, %{value: network}] = snapshot.readings

      device.coordinator_ieee === expected.coordinator_ieee and device.network_address === 0 and
        device.device_state === 9 and Bitwise.band(device.capabilities, 1) == 1 and
        network.extended_pan_id === expected.extended_pan_id and
        network.pan_id === expected.pan_id and network.channel === expected.channel
    else
      false
    end
  end

  defp identity?(<<value::64>>), do: value not in [0, 0xFFFFFFFFFFFFFFFF]
  defp identity?(_), do: false
end
