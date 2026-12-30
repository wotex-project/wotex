Code.require_file("../test/support/virtual_writes.exs", __DIR__)

alias Wotex.BLE.{Software.WriteTrace, VirtualWrites}

# Alternate full-sized monitor envelopes with short central ATT traffic.
# No controller, capture file or external device is needed.
background = [
  {3, <<0x13, 5, 1, 1, 0, 1, 0>>},
  {4, Base.decode16!("01000700030004000A3412")},
  {5, Base.decode16!("01200B00070004000B010203040506")},
  {65_540, Base.decode16!("01000700030004000A3412")}
]

noise = List.duplicate(background, 2048) |> List.flatten()
trace = VirtualWrites.trace(noise ++ VirtualWrites.packets() ++ noise)
truncated = binary_part(trace, 0, byte_size(trace) - 1)

Benchee.run(
  %{
    "ordered sequence" => fn -> {:ok, _} = WriteTrace.verify(trace) end,
    "truncated final record" => fn ->
      {:error, :invalid_write_trace} = WriteTrace.verify(truncated)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/write_trace.md",
     title: "# Verification of virtual Bluetooth writes",
     description: """
     Each case scans 16,391 generated monitor records from two virtual controllers.
     Seven ATT packets carry one acknowledged write, one command and two
     readbacks. The refusal case loses the final byte of a later record.
     Fixture construction, file I/O and the evidence digest are outside the timer.
     """}
  ]
)
