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

pieces = fn text, size -> for <<piece::binary-size(^size) <- text>>, do: piece end

inputs =
  for kib <- [4, 64, 256], size <- [16, 512], into: %{} do
    bytes = kib * 1_024
    long = "data: " <> String.duplicate("x", bytes - 8) <> "\n\n"
    lines = String.duplicate("data: x\n", div(bytes, 8) - 2) <> "data: 1234567\n\n\n"
    {"#{kib} KiB in #{size}-byte pieces", %{long: pieces.(long, size), lines: pieces.(lines, size)}}
  end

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
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/sse_parser.md",
     title: "# SSE parser",
     description: """
     `Wotex.Lab.Adapters.HTTP.SSE.Parser.feed/2` with one event of 4, 64 or 256
     KiB that arrives in pieces of 16 or 512 bytes. `one long line` is a single `data`
     line. `many data lines` uses repeated `data: x` lines.

     A server decides how large an event is and how it is cut, so the time
     should grow with the size and not faster. Both jobs must return exactly
     one event.
     """}
  ]
)
