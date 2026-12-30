defmodule Wotex.Zigbee.ZCL.Value do
  @moduledoc """
  A value of an attribute, with its type.

  Boolean, bitmap, integer, enumeration and short string encodings follow
  Zigbee Cluster Library revision 8. Integers and bitmaps can occupy one
  to eight octets. Enumeration codes occupy one or two. The caller owns
  their meaning. Text stays in bytes since devices can send invalid UTF-8.

  Bitmaps preserve every pattern. Enumerations reserve all ones. Signed
  and unsigned integers have a non-value unless the attribute explicitly
  uses the complete range. Use `full_range` only for those integers.
  """

  import Bitwise

  alias Wotex.Zigbee.Error

  # Sections 2.6.2.6–9 assign contiguous IDs in order of increasing
  # width. Compute the inclusive limits and reserved code once per type.
  @fixed (for type <- 0x18..0x31 do
            width = rem(type, 8) + 1
            high = 1 <<< (8 * width - 1)
            mask = 2 * high - 1

            cond do
              type < 0x20 -> {width, :unsigned, 0, mask, nil}
              type in 0x28..0x2F -> {width, :signed, -high, high - 1, -high}
              true -> {width, :unsigned, 0, mask, mask}
            end
          end)
         |> List.to_tuple()

  defguardp analog(type) when type in 0x20..0x2F

  @doc "Says whether a type counts (analog) or only changes (discrete), for reporting."
  @spec category(byte()) :: {:ok, :analog | :discrete} | {:error, Error.t()}
  def category(type) when analog(type), do: {:ok, :analog}

  def category(type) when type in 0x18..0x31 or type in [0x10, 0x41, 0x42],
    do: {:ok, :discrete}

  def category(_), do: failure(:invalid_value)

  @doc "Writes one value. `:null` means \"no value\"."
  @spec encode(byte(), term(), boolean()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(type, value, full_range \\ false)

  def encode(type, value, full)
      when type in 0x18..0x31 and (full == false or (full == true and analog(type))) do
    encode_fixed(value, full, elem(@fixed, type - 0x18))
  end

  def encode(0x10, :null, false), do: {:ok, <<0xFF>>}
  def encode(0x10, false, false), do: {:ok, <<0>>}
  def encode(0x10, true, false), do: {:ok, <<1>>}
  def encode(type, :null, false) when type in [0x41, 0x42], do: {:ok, <<0xFF>>}

  def encode(type, value, false)
      when type in [0x41, 0x42] and is_binary(value) and byte_size(value) <= 64,
      do: {:ok, <<byte_size(value), value::binary>>}

  def encode(_, _, _), do: failure(:invalid_value)

  defp encode_fixed(:null, false, {width, sign, _, _, non}) when is_integer(non),
    do: {:ok, pack(non, width, sign)}

  defp encode_fixed(value, full, {width, sign, low, high, non})
       when is_integer(value) and value >= low and value <= high and (full or value != non),
       do: {:ok, pack(value, width, sign)}

  defp encode_fixed(_, _, _), do: failure(:invalid_value)

  @doc """
  Reads one value and returns it with its bytes and the rest.

  "No value" becomes `:null`, unless you use `full_range`. An unknown type
  gives `{:unsupported, type}` and all remaining bytes because its length is
  unknown.
  """
  @spec decode(byte(), binary(), boolean()) ::
          {:ok, term(), binary(), binary()} | {:error, Error.t()}
  def decode(type, bytes, full_range \\ false)

  def decode(type, bytes, full)
      when is_integer(type) and type in 0..255 and
             is_binary(bytes) and byte_size(bytes) <= 128 and is_boolean(full) do
    decode_value(type, bytes, full)
  end

  def decode(_, _, _), do: failure(:invalid_frame)

  defp decode_value(type, bytes, full)
       when type in 0x18..0x31 and (not full or analog(type)) do
    {width, sign, _, _, non} = elem(@fixed, type - 0x18)

    if byte_size(bytes) >= width do
      <<raw::binary-size(^width), tail::binary>> = bytes
      value = unpack(raw, width, sign)
      {:ok, if(value == non and not full, do: :null, else: value), raw, tail}
    else
      failure(:invalid_frame)
    end
  end

  defp decode_value(_, _, true), do: failure(:invalid_frame)
  defp decode_value(0x10, <<0xFF, tail::binary>>, false), do: {:ok, :null, <<0xFF>>, tail}

  defp decode_value(0x10, <<value, tail::binary>>, false) when value in [0, 1],
    do: {:ok, value == 1, <<value>>, tail}

  defp decode_value(type, <<0xFF, tail::binary>>, false) when type in [0x41, 0x42],
    do: {:ok, :null, <<0xFF>>, tail}

  defp decode_value(type, <<length, bytes::binary>>, false)
       when type in [0x41, 0x42] and
              length <= 64 and byte_size(bytes) >= length do
    <<value::binary-size(^length), tail::binary>> = bytes
    {:ok, value, <<length, value::binary>>, tail}
  end

  defp decode_value(type, bytes, false) when type not in [0x10, 0x41, 0x42],
    do: {:ok, {:unsupported, type}, bytes, <<>>}

  defp decode_value(_, _, _), do: failure(:invalid_frame)

  defp pack(value, width, :unsigned), do: <<value::little-unsigned-unit(8)-size(width)>>
  defp pack(value, width, :signed), do: <<value::little-signed-unit(8)-size(width)>>

  defp unpack(raw, width, :unsigned) do
    <<value::little-unsigned-unit(8)-size(^width)>> = raw
    value
  end

  defp unpack(raw, width, :signed) do
    <<value::little-signed-unit(8)-size(^width)>> = raw
    value
  end

  defp failure(kind), do: {:error, %Error{kind: kind, operation: :zcl_value}}
end
