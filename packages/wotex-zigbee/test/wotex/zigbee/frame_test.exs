defmodule Wotex.Zigbee.FrameTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Bitwise

  alias Wotex.Zigbee.{Error, Frame}

  test "the pinned SYS_VERSION vector has exact bytes" do
    frame = %Frame{type: :sreq, subsystem: 1, id: 2, payload: <<>>}
    assert {:ok, <<0xFE, 0, 0x21, 2, 0x23>> = bytes} = Frame.encode(frame)
    assert {:ok, [^frame], <<>>, 0} = Frame.feed(<<>>, bytes)
  end

  test "fragmented and coalesced frames preserve order and incomplete tails" do
    first = %Frame{type: :srsp, subsystem: 1, id: 2, payload: <<2, 0, 3, 0, 0>>}
    second = %Frame{type: :areq, subsystem: 4, id: 0x80, payload: <<0, 1, 7>>}
    {:ok, first_bytes} = Frame.encode(first)
    {:ok, second_bytes} = Frame.encode(second)
    <<prefix::binary-size(3), tail::binary>> = first_bytes

    assert {:ok, [], ^prefix, 0} = Frame.feed(<<>>, prefix)

    assert {:ok, [^first, ^second], <<0xFE, 0>>, 0} =
             Frame.feed(prefix, tail <> second_bytes <> <<0xFE, 0>>)
  end

  test "garbage, invalid checksum and invalid type resynchronize" do
    valid = %Frame{type: :areq, subsystem: 4, id: 0x80, payload: <<0, 1, 7>>}
    {:ok, bytes} = Frame.encode(valid)
    bad_fcs = <<0xFE, 0, 0x21, 2, 0>>
    reserved_type = <<0xFE, 0, 0x81, 2, 0x83>>

    assert {:ok, [^valid], <<>>, faults} =
             Frame.feed(<<>>, <<0, 1>> <> bad_fcs <> reserved_type <> bytes)

    assert faults > 0
  end

  test "oversized inputs and malformed values fail with typed errors" do
    invalid = %Frame{type: :sreq, subsystem: 1, id: 2, payload: :binary.copy(<<0>>, 251)}
    assert {:error, %Error{kind: :invalid_frame}} = Frame.encode(invalid)
    assert {:error, %Error{kind: :overload}} = Frame.feed(<<0::40>>, <<1>>, 5)
    assert {:ok, [], <<0xFE, 0, 0x21>>, 0} = Frame.feed(<<>>, <<0xFE, 0, 0x21>>)

    assert {:ok, [], <<0xFE, 2, 0x21, 2, 0, 1>>, 0} =
             Frame.feed(<<>>, <<0xFE, 2, 0x21, 2, 0, 1>>)

    assert {:ok, [], <<>>, faults} = Frame.feed(<<>>, <<0xFE, 251, 0x21, 2, 0>>)
    assert faults > 0
  end

  test "a retained payload does not keep its receive buffer alive" do
    for length <- [3, 64, 65, 250] do
      frame = %Frame{type: :areq, subsystem: 4, id: 0x81, payload: :binary.copy(<<7>>, length)}
      {:ok, bytes} = Frame.encode(frame)
      chunk = :binary.copy(<<0>>, 60_000) <> bytes

      assert {:ok, [parsed], <<>>, 60_000} = Frame.feed(<<>>, chunk, 65_536)
      assert parsed == frame
      # OTP 27 reports a binary of at most 64 bytes in bits.
      assert :binary.referenced_byte_size(parsed.payload) in [length, length * 8]
    end
  end

  test "incomplete frames release a large source buffer before the next read" do
    frame = %Frame{type: :areq, subsystem: 4, id: 0x81, payload: :binary.copy(<<7>>, 250)}
    assert {:ok, bytes} = Frame.encode(frame)

    for size <- [1, 4, 5, 65, 144, 254] do
      <<head::binary-size(^size), rest::binary>> = bytes
      chunk = :binary.copy(<<0>>, 60_000) <> head

      assert {:ok, [], saved, 60_000} = Frame.feed(<<>>, chunk, 65_536)
      assert saved == head
      assert :binary.referenced_byte_size(saved) in [size, size * 8]
      assert {:ok, [^frame], <<>>, 0} = Frame.feed(saved, rest)
    end
  end

  test "overlapping maximum-length candidates reach checksum verification and resynchronize" do
    pattern = <<0xFE, 250, 0x44, 0x81>>
    bytes = :binary.copy(pattern, 16_384)
    <<0xFE, body::binary-size(253), check, _::binary>> = bytes
    assert check != bytewise(body)
    expected_tail = :binary.copy(pattern, 63)
    assert {:ok, [], ^expected_tail, 65_284} = Frame.feed(<<>>, bytes, 65_536)

    # Deliver the remaining three bytes with the correct checksum.
    <<0xFE, prefix::binary>> = expected_tail
    checksum = bytewise(prefix <> <<1, 2>>)
    assert {:ok, [frame], <<>>, 0} = Frame.feed(expected_tail, <<1, 2, checksum>>)
    assert frame.type == :areq
    assert frame.id == 0x81
    assert frame.payload == :binary.copy(pattern, 62) <> <<1, 2>>
  end

  test "every payload length and any single corrupted byte agree with a bytewise checksum" do
    for length <- 0..250 do
      payload = :binary.list_to_bin(for index <- 1..length//1, do: rem(index * 37 + length, 256))
      frame = %Frame{type: :areq, subsystem: 4, id: 0x81, payload: payload}
      assert {:ok, <<0xFE, body::binary-size(^length + 3), fcs>> = bytes} = Frame.encode(frame)
      assert fcs == bytewise(body)
      assert {:ok, [^frame], <<>>, 0} = Frame.feed(<<>>, bytes)

      # Flip one body byte other than the length; no value may excuse it.
      offset = rem(length * 7, length + 2) + 2
      <<head::binary-size(^offset), byte, tail::binary>> = bytes
      corrupted = <<head::binary, bxor(byte, 0x01), tail::binary>>
      assert {:ok, frames, _, _} = Frame.feed(<<>>, corrupted)
      refute frame in frames
    end
  end

  test "frames, tail and faults do not depend on how the serial stream is split" do
    :rand.seed(:exsss, {2_026, 12, 22})

    for _ <- 1..300 do
      stream = for _ <- 1..Enum.random(1..12), into: <<>>, do: segment()
      assert {:ok, frames, tail, faults} = Frame.feed(<<>>, stream, 65_536)
      assert split(stream, <<>>, [], 0) == {frames, tail, faults}
    end
  end

  defp segment do
    payload = :rand.bytes(Enum.random([0, 1, 7, 8, 56, 64, 250]))
    type = Enum.random([:sreq, :srsp, :areq])
    {:ok, bytes} = Frame.encode(%Frame{type: type, subsystem: 4, id: 1, payload: payload})

    case Enum.random(1..4) do
      1 -> :rand.bytes(Enum.random(1..40))
      2 -> :binary.copy(<<0xFE>>, Enum.random(1..40))
      3 -> binary_part(bytes, 0, Enum.random(1..byte_size(bytes)))
      4 -> bytes
    end
  end

  defp split(<<>>, tail, frames, faults), do: {frames, tail, faults}

  defp split(stream, buffer, frames, faults) do
    size = min(byte_size(stream), Enum.random(1..64))
    <<chunk::binary-size(^size), rest::binary>> = stream
    {:ok, parsed, tail, count} = Frame.feed(buffer, chunk, 65_536)
    split(rest, tail, frames ++ parsed, faults + count)
  end

  defp bytewise(bytes), do: for(<<byte <- bytes>>, reduce: 0, do: (sum -> bxor(sum, byte)))
end
