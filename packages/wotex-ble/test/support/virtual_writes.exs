defmodule Wotex.BLE.VirtualWrites do
  @moduledoc false

  @header <<"btsnoop", 0, 1::32, 2001::32>>

  # Central ACL link 1, fixed ATT channel, attribute 0x1234. These
  # literal records do not depend on the host's discovery or codecs.
  @packets [
    {4, "01000D000900040012341261048F2217A1"},
    {5, "012005000100040013"},
    {4, "01000700030004000A3412"},
    {5, "01200B00070004000B61048F2217A1"},
    {4, "01000D000900040052341261048F2217B2"},
    {4, "01000700030004000A3412"},
    {5, "01200B00070004000B61048F2217B2"}
  ]

  @spec packets() :: [{non_neg_integer(), binary()}]
  def packets, do: Enum.map(@packets, fn {f, h} -> {f, Base.decode16!(h)} end)

  @spec trace([{non_neg_integer(), binary()}]) :: binary()
  def trace(packets \\ packets()) do
    @header <>
      for {{flags, packet}, time} <- Enum.with_index(packets, 1), into: <<>> do
        size = byte_size(packet)
        <<size::32, size::32, flags::32, 0::32, time::64, packet::binary>>
      end
  end
end
