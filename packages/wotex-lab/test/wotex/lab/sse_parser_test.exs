defmodule Wotex.Lab.SSEParserTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Lab.Adapters.HTTP.SSE.Parser

  @stream ":hello\r\nid: 7\revent: note\ndata: caf\u00e9\r\ndata: two\n\ndata: next\r\r\n"

  test "events do not depend on where the stream is cut" do
    expected = [{"caf\u00e9\ntwo", "note", "7"}, {"next", nil, "7"}]
    assert read([@stream]) == expected

    for size <- 1..byte_size(@stream) do
      assert read(cut(@stream, size)) == expected, "pieces of #{size} bytes"
    end
  end

  test "a line and an event may be exactly as long as their limit" do
    assert read(["data: 1234\n\n"], max_line_bytes: 10) == [{"1234", nil, nil}]

    for pieces <- [["data: 12345\n\n"], ["data: ", "12345"], cut("data: 12345\n", 1)] do
      assert read(pieces, max_line_bytes: 10) == :sse_line_too_long
    end

    two_lines = "data: 12\ndata: 34\n\n"
    assert read([two_lines], max_event_bytes: 5) == [{"12\n34", nil, nil}]
    assert read([two_lines], max_event_bytes: 4) == :sse_event_too_large
  end

  test "a final CR waits for its LF without spending a byte of the line budget" do
    for ending <- ["\r", "\n", "\r\n"] do
      bytes = ": init" <> ending <> "data: 12" <> ending <> ending <> ":"

      for offset <- 0..byte_size(bytes) do
        <<left::binary-size(^offset), right::binary>> = bytes
        assert read([left, "", right], max_line_bytes: 8) == [{"12", nil, nil}]
      end
    end
  end

  test "an unfinished oversize line fails on the feed that crosses the limit" do
    for prefix <- ["", ": ok\n", "id: x\r\n", "data: 0\n\n"],
        suffix <- ["", "\r", "\n", "\r\n"] do
      bytes = prefix <> "data: 123" <> suffix

      for offset <- 0..byte_size(bytes) do
        <<left::binary-size(^offset), right::binary>> = bytes
        assert read([left, right], max_line_bytes: 8) == :sse_line_too_long
      end
    end
  end

  test "a field keeps every colon and all but the first space after its name" do
    bytes = "id: k:v\nid: bad\0value\nunknown\n: keepalive\nevent:  update\ndata:  a:b\ndata\n\n"

    for size <- 1..byte_size(bytes) do
      assert read(cut(bytes, size)) == [{" a:b\n", " update", "k:v"}]
    end
  end

  test "a split multibyte value is validated when the event is dispatched" do
    assert {:ok, [], parser} = Parser.feed(Parser.new(), "data: " <> <<0xC3>>)
    assert {:ok, [%{data: "é"}], _} = Parser.feed(parser, <<0xA9>> <> "\r\n\r\n")
    assert {:error, %{code: :sse_event_invalid}} = Parser.feed(parser, "x\r\n\r\n")
  end

  test "the size of an event starts again after each event" do
    stream = String.duplicate("data: 12345\n\n", 50)
    assert length(read(cut(stream, 7), max_event_bytes: 5)) == 50
  end

  test "four times as many lines take about four times the work" do
    work = fn lines ->
      pieces = cut(String.duplicate("data: x\n", lines), 16)
      {:reductions, before} = Process.info(self(), :reductions)
      assert read(pieces) == []
      {:reductions, later} = Process.info(self(), :reductions)
      later - before
    end

    assert work.(8_000) < 8 * work.(2_000)
  end

  defp cut(<<>>, _), do: []
  defp cut(bytes, size) when byte_size(bytes) <= size, do: [bytes]

  defp cut(bytes, size),
    do: [binary_part(bytes, 0, size) | cut(binary_part(bytes, size, byte_size(bytes) - size), size)]

  defp read(pieces, limits \\ []), do: read(pieces, Parser.new(limits), [])

  defp read([], _, events), do: events

  defp read([piece | rest], parser, events) do
    case Parser.feed(parser, piece) do
      {:ok, new, parser} -> read(rest, parser, events ++ Enum.map(new, &{&1.data, &1.event, &1.id}))
      {:error, error} -> error.code
    end
  end
end
