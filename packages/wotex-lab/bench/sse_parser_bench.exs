# Reads one event of a given size that arrives in small pieces, as from a slow
# network. The time per byte should not grow with the size of the event.

alias Wotex.Lab.Adapters.HTTP.SSE.Parser

limits = [max_line_bytes: 1_048_576, max_event_bytes: 1_048_576]

read = fn chunks ->
  Enum.reduce(chunks, {0, Parser.new(limits)}, fn chunk, {count, parser} ->
    {:ok, events, parser} = Parser.feed(parser, chunk)
    {count + length(events), parser}
  end)
end

pieces = fn text -> for <<piece::binary-size(16) <- text>>, do: piece end

inputs =
  Map.new([{"4 KiB", 4_096}, {"64 KiB", 65_536}, {"256 KiB", 262_144}], fn {label, bytes} ->
    long = "data: " <> String.duplicate("x", bytes - 8) <> "\n\n"
    lines = String.duplicate("data: x\n", div(bytes, 8) - 2) <> "data: 1234567\n\n\n"
    {label, %{long: pieces.(long), lines: pieces.(lines)}}
  end)

for {_, %{long: long, lines: lines}} <- inputs do
  {1, _} = read.(long)
  {1, _} = read.(lines)
end

Benchee.run(
  %{
    "one long line" => fn %{long: chunks} -> read.(chunks) end,
    "many data lines" => fn %{lines: chunks} -> read.(chunks) end
  },
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/sse_parser.md",
     title: "# SSE parser",
     description: """
     `Wotex.Lab.Adapters.HTTP.SSE.Parser.feed/2` with one event of 4, 64 or 256
     KiB that arrives in pieces of 16 bytes. `one long line` is a single `data`
     line; `many data lines` has one `data: x` line for every 8 bytes.

     A server decides how large an event is and how it is cut, so the time
     should grow with the size and not faster. Both jobs must return exactly
     one event.
     """}
  ]
)
