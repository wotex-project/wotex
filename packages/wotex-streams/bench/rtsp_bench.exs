alias Wotex.Streams.RTSP

sample = JSON.decode!(File.read!("priv/vectors/session.json"))
fixture = JSON.decode!(File.read!("priv/vectors/rtsp.json"))
pin = RTSP.registration()
limits = Map.put(sample["limits"], "max_frame_bytes", 2048)

track = %{
  "id" => String.duplicate("2", 32),
  "role" => hd(pin["roles"]),
  "format_ref" => hd(pin["format_contracts"]),
  "clock" => nil,
  "maximum_frame_bytes" => 2048
}

descriptor = %{
  sample["descriptor"]
  | "direction" => "receive",
    "profile" => pin["profile"],
    "requires" => [],
    "tracks" => [track]
}

approval = fixture["approval"]
capture = fixture["capture"]
report = fixture["report"]
changed = put_in(capture, ["media", "profile_token"], "other")
lost = put_in(capture, ["exchanges", Access.at(3), "response"], "")

Benchee.run(
  %{
    "review four exchanges" => fn ->
      {:ok, ^report} = RTSP.review(pin, descriptor, limits, approval, capture)
    end,
    "refuse a changed token" => fn ->
      {:error, %{"code" => "stale_basis"}} = RTSP.review(pin, descriptor, limits, approval, changed)
    end,
    "refuse the missing final reply" => fn ->
      {:error, %{"code" => "invalid_input"}} = RTSP.review(pin, descriptor, limits, approval, lost)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/rtsp.md",
     title: "# Offline RTSP control review",
     description:
       "Includes pin, descriptor, service and time checks. The recorded control messages are already separated. No network or media processing."}
  ]
)
