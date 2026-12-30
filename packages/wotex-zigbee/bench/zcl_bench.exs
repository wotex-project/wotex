alias Wotex.Zigbee.ZCL
alias Wotex.Zigbee.ZCL.{Configuration, PollControl}

report = <<8, 7, 10, 0::little-16, 0x21, 42::little-16>>

mixed_report =
  <<8, 7, 10, 0::little-16, 0x25, 4_294_967_298::little-48, 1::little-16, 0x18, 0x81, 2::little-16,
    0x29, -415::little-signed-16, 3::little-16, 0x30, 2>>

full_report =
  <<8, 7, 10>> <>
    for(id <- 1..31, into: <<>>, do: <<id::little-16, 0x20, id>>)

string_report = <<8, 7, 10, 5::little-16, 0x42, 64, :binary.copy("m", 64)::binary>>

writes = for id <- 1..31, do: %{id: id, type: 0x20, value: id}

reporting =
  for id <- 1..12 do
    %{
      id: id,
      report_direction: :send,
      type: 0x20,
      min_interval_s: 1,
      max_interval_s: 60,
      change: 1
    }
  end

{:ok, write_request} = Configuration.write_attributes(writes, 7, :client_to_server)
{:ok, _} = Configuration.configure_reporting(reporting, 7, :client_to_server)
failures = <<8, 7, 4>> <> for(id <- 1..31, into: <<>>, do: <<0x86, id::little-16>>)
checkin = <<9, 7, 0>>
{:ok, %{command: :checkin}} = PollControl.decode(checkin)

Benchee.run(
  %{
    "decode one-attribute report" => fn ->
      {:ok, %{attributes: [_]}} = ZCL.decode_attributes(report)
    end,
    "decode 31-attribute report" => fn ->
      {:ok, %{attributes: [_ | _]}} = ZCL.decode_attributes(full_report)
    end,
    "decode mixed scalar report" => fn ->
      {:ok, %{attributes: [_, _, _, _]}} = ZCL.decode_attributes(mixed_report)
    end,
    "decode 64-byte string report" => fn ->
      {:ok, %{attributes: [_]}} = ZCL.decode_attributes(string_report)
    end,
    "encode 31 writes" => fn ->
      {:ok, _} = Configuration.write_attributes(writes, 7, :client_to_server)
    end,
    "encode 12 reporting records" => fn ->
      {:ok, _} = Configuration.configure_reporting(reporting, 7, :client_to_server)
    end,
    "revalidate 31 writes" => fn -> true = Configuration.valid_request?(write_request) end,
    "decode 31 write failures" => fn ->
      {:ok, %{records: [_ | _]}} = Configuration.decode_response(failures)
    end,
    "decode Check-in" => fn -> {:ok, _} = PollControl.decode(checkin) end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/zcl.md",
     title: "# Wotex Zigbee ZCL codecs",
     description:
       "Finite revision 8 attribute reports, writes, reporting configuration, failure responses and Poll Control Check-in near the 128 byte frame bound. Values are synthetic."}
  ]
)
