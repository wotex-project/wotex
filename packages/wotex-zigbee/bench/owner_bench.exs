Code.require_file("support/custody.exs", __DIR__)
Code.require_file("support/loopback_serial.exs", __DIR__)

alias Wotex.Zigbee
alias Wotex.Zigbee.Bench.{Custody, LoopbackSerial}
alias Wotex.Zigbee.{Config, Frame}

{:ok, config} =
  Config.new(
    serial: LoopbackSerial,
    device_id: "bench-coordinator",
    expected_version: {2, 0, 3, 2, 0},
    max_events: 1_024,
    max_buffer_bytes: 65_536
  )

{:ok, handle} = Zigbee.open(config)
request = Custody.request(1, "bench")

data = <<8, 7, 10, 0::little-16, 0x21, 42::little-16>>

payload =
  <<0::little-16, 0x0402::little-16, 1::little-16, 2, 1, 0, 90, 1, 0::little-32, 7, byte_size(data),
    data::binary>>

{:ok, report} = Frame.encode(%Frame{type: :areq, subsystem: 4, id: 0x81, payload: payload})
burst = :binary.copy(report, 1_024)
port = {:bench, handle.owner}

Benchee.run(
  %{
    "command round trip" => fn -> {:ok, _} = Zigbee.active_endpoints(handle, 1, 1_000) end,
    "AF data admission" => fn -> {:ok, _} = Zigbee.send_data(handle, request, 1_000) end,
    "1,024 coalesced reports" => fn ->
      send(handle.owner, {:zigbee_serial, port, burst})
      {:ok, %{events: events, dropped: 0}} = Zigbee.drain_events(handle, 1_024)
      1_024 = length(events)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/owner.md",
     title: "# Wotex Zigbee coordinator owner",
     description:
       "One negotiated owner over an in-memory serial adapter that answers immediately: command and AF admission round trips, and one maximum event queue received as a single chunk and drained. UART and radio time are absent."}
  ]
)

:ok = Zigbee.close(handle)
