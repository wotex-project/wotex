alias Wotex.Zigbee.Frame

report = %Frame{type: :areq, subsystem: 4, id: 0x81, payload: :binary.copy(<<0x42>>, 25)}
{:ok, report_bytes} = Frame.encode(report)

coalesced = fn limit -> :binary.copy(report_bytes, div(limit, byte_size(report_bytes))) end

# Every byte is a start-of-frame candidate that declares the largest admitted
# payload and fails its checksum, so resynchronization advances one byte at a
# time and has to reject each overlapping candidate.
hostile = fn limit ->
  pattern = <<0xFE, 0xFE, 0xFE, 249>>
  :binary.copy(pattern, div(limit, byte_size(pattern)))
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
    "bad checksums, 4 KiB" => {hostile.(4_096), 4_096},
    "bad checksums, 64 KiB" => {hostile.(65_536), 65_536}
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/framing.md",
     title: "# Wotex Zigbee serial framing",
     description:
       "One bounded serial chunk at the default 4,096 byte and maximum 65,536 byte buffers: coalesced AF reports, bytes without a start marker, and overlapping frame candidates that all fail their checksum. No serial device is involved."}
  ]
)
