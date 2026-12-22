defmodule Wotex.Zigbee.Frame do
  @moduledoc """
  Reads and writes the messages on the serial line.

  A message is `0xFE`, the length, two command bytes, the contents and a checksum (XOR).
  `feed/3` takes the bytes that you received and returns the complete messages. It keeps an
  incomplete message for the next call, and skips bytes until the next good message after
  noise or a wrong checksum.

  The format is that of TI CC26x2 SDK 2.30.00.34, Monitor/Test API SWRA198 revision 1.14. This
  module does not use a serial port.
  """

  import Bitwise

  alias Wotex.Zigbee.Error

  @enforce_keys [:type, :subsystem, :id, :payload]
  defstruct [:type, :subsystem, :id, :payload]

  @type type :: :sreq | :srsp | :areq
  @type t :: %__MODULE__{
          type: type(),
          subsystem: 0..31,
          id: 0..255,
          payload: binary()
        }

  @doc "Encodes one supported Monitor/Test frame with at most 250 data bytes."
  @spec encode(t()) :: {:ok, binary()} | {:error, Error.t()}
  def encode(%__MODULE__{type: type, subsystem: subsystem, id: id, payload: payload})
      when type in [:sreq, :srsp, :areq] and is_integer(subsystem) and subsystem in 0..31 and
             is_integer(id) and id in 0..255 and is_binary(payload) and byte_size(payload) <= 250 do
    cmd0 = type_bits(type) ||| subsystem
    length = byte_size(payload)
    {:ok, <<0xFE, length, cmd0, id, payload::binary, checksum(length, cmd0, id, payload)>>}
  end

  def encode(_), do: {:error, %Error{kind: :invalid_frame, operation: :encode}}

  @doc """
  Parses a bounded serial chunk and returns frames, the incomplete tail and
  the number of discarded malformed bytes or frames. A chunk that would
  exceed `max_buffer` is rejected before allocation of a combined buffer.
  """
  @spec feed(binary(), binary(), pos_integer()) ::
          {:ok, [t()], binary(), non_neg_integer()} | {:error, Error.t()}
  def feed(buffer, chunk, max_buffer \\ 4_096)

  def feed(buffer, chunk, max_buffer)
      when is_binary(buffer) and is_binary(chunk) and is_integer(max_buffer) and
             max_buffer >= 5 and byte_size(buffer) + byte_size(chunk) <= max_buffer do
    parse(buffer <> chunk, [], 0)
  end

  def feed(_, _, _), do: {:error, %Error{kind: :overload, operation: :feed}}

  defp parse(<<>>, frames, faults), do: {:ok, Enum.reverse(frames), <<>>, faults}

  defp parse(bytes, frames, faults) do
    case :binary.match(bytes, <<0xFE>>) do
      :nomatch ->
        {:ok, Enum.reverse(frames), <<>>, faults + byte_size(bytes)}

      {offset, 1} when offset > 0 ->
        <<_::binary-size(^offset), rest::binary>> = bytes
        parse(rest, frames, faults + offset)

      {0, 1} ->
        parse_frame(bytes, frames, faults)
    end
  end

  defp parse_frame(bytes, frames, faults) when byte_size(bytes) < 5,
    do: {:ok, Enum.reverse(frames), bytes, faults}

  defp parse_frame(<<0xFE, length, cmd0, id, tail::binary>> = bytes, frames, faults) do
    cond do
      length > 250 ->
        <<_, rest::binary>> = bytes
        parse(rest, frames, faults + 1)

      byte_size(tail) < length + 1 ->
        {:ok, Enum.reverse(frames), bytes, faults}

      true ->
        <<payload::binary-size(^length), fcs, rest::binary>> = tail

        with {:ok, type} <- type_from_bits(cmd0 &&& 0xE0),
             ^fcs <- checksum(length, cmd0, id, payload) do
          # A queued payload must not keep the whole receive buffer alive.
          frame = %__MODULE__{
            type: type,
            subsystem: cmd0 &&& 0x1F,
            id: id,
            payload: :binary.copy(payload)
          }

          parse(rest, [frame | frames], faults)
        else
          _ ->
            <<_, after_sof::binary>> = bytes
            parse(after_sof, frames, faults + 1)
        end
    end
  end

  defp checksum(length, cmd0, id, payload),
    do: bxor(fold(payload, 0), bxor(length, bxor(cmd0, id)))

  # Seven bytes stay within an immediate integer, so the fold allocates nothing.
  defp fold(<<word::56, rest::binary>>, sum), do: fold(rest, bxor(sum, word))

  defp fold(rest, sum) do
    sum = bxor(sum, sum >>> 32)
    sum = bxor(sum, sum >>> 16)
    fold_bytes(rest, bxor(sum, sum >>> 8) &&& 0xFF)
  end

  defp fold_bytes(<<byte, rest::binary>>, sum), do: fold_bytes(rest, bxor(sum, byte))
  defp fold_bytes(<<>>, sum), do: sum

  defp type_bits(:sreq), do: 0x20
  defp type_bits(:areq), do: 0x40
  defp type_bits(:srsp), do: 0x60

  defp type_from_bits(0x20), do: {:ok, :sreq}
  defp type_from_bits(0x40), do: {:ok, :areq}
  defp type_from_bits(0x60), do: {:ok, :srsp}
  defp type_from_bits(_), do: :error
end
