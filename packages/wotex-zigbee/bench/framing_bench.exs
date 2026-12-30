alias Wotex.Zigbee.Frame

report = %Frame{type: :areq, subsystem: 4, id: 0x81, payload: :binary.copy(<<0x42>>, 25)}
{:ok, report_bytes} = Frame.encode(report)

coalesced = fn limit -> :binary.copy(report_bytes, div(limit, byte_size(report_bytes))) end

# Preserve the original workload. It exercises invalid lengths and command
# types. Its candidates never have both a valid length and a valid type.
headers = fn limit -> :binary.copy(<<0xFE, 0xFE, 0xFE, 249>>, div(limit, 4)) end

# Every four bytes start an AREQ with the maximum length. Each complete
# candidate has the same body, so one bytewise check covers all alignments.
checksums = fn limit ->
  bytes = :binary.copy(<<0xFE, 250, 0x44, 0x81>>, div(limit, 4))
  <<0xFE, body::binary-size(253), check, _::binary>> = bytes
  expected = for <<byte <- body>>, reduce: 0, do: (sum -> Bitwise.bxor(sum, byte))
  true = expected != check
  {:ok, [], tail, faults} = Frame.feed(<<>>, bytes, limit)
  252 = byte_size(tail)
  ^limit = faults + byte_size(tail)
  bytes
end

noise = fn limit -> :binary.copy(<<0x42>>, limit) end

Benchee.run(
  %{
    "feed" => fn {bytes, limit} -> {:ok, _, _, _} = Frame.feed(<<>>, bytes, limit) end
  },
  inputs: %{
    "reports, 4 KiB" => {coalesced.(4_096), 4_096},
    "reports, 64 KiB" => {coalesced.(65_536), 65_536},
    "noise, 64 KiB" => {noise.(65_536), 65_536},
    "bad headers, 4 KiB" => {headers.(4_096), 4_096},
    "bad headers, 64 KiB" => {headers.(65_536), 65_536},
    "bad checksums, 4 KiB" => {checksums.(4_096), 4_096},
    "bad checksums, 64 KiB" => {checksums.(65_536), 65_536}
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/framing.md",
     title: "# Wotex Zigbee serial framing",
     description:
       "One bounded serial chunk at the default 4,096 byte and maximum 65,536 byte buffers: coalesced AF reports, bytes without a start marker, overlapping invalid headers and valid headers with incorrect checksums. No serial device is involved."}
  ]
)
