alias Wotex.Streams.{Descriptor, Frame, Status}

sample = JSON.decode!(File.read!("priv/vectors/session.json"))
limits = sample["limits"]
descriptor = sample["descriptor"]
frame = Map.put(sample["frame"], "payload", Base.decode16!(sample["payload_hex"]))

Benchee.run(
  %{
    "validate descriptor" => fn -> {:ok, _} = Descriptor.new(descriptor, limits) end,
    "validate frame" => fn -> {:ok, _} = Frame.new(frame, descriptor, limits) end,
    "validate status" => fn -> {:ok, _} = Status.new(sample["status"], descriptor, limits) end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/values.md",
     title: "# Stream value validation",
     description: "One track with a four-byte payload and no protocol or media processing."}
  ]
)
