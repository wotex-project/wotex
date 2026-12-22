Code.require_file("support/custody.exs", __DIR__)

alias Wotex.Zigbee.Bench.Custody
alias Wotex.Zigbee.{Downlinks, Freshness, Routes}

inputs =
  for count <- [8, 128, 1_024], into: %{} do
    epoch = make_ref()
    label = String.pad_leading(Integer.to_string(count), 4)

    {"#{label} entries",
     %{
       routes: Custody.routes(epoch, count),
       queue: Custody.downlinks(epoch, count),
       table: Custody.freshness(epoch, count),
       event: Custody.report(epoch, count, count + 1, 2),
       limit: min(count, 128),
       epoch: epoch
     }}
  end

Benchee.run(
  %{
    "resolve a source" => fn input ->
      {:ok, _} = Routes.resolve(input.routes, input.event, 2)
    end,
    "expire downlinks" => fn input ->
      {:ok, %{expired: []}} = Downlinks.expire(input.queue, 2)
    end,
    "take one downlink" => fn input ->
      {:ok, %{ready: [_]}} = Downlinks.take(input.queue, input.routes, Custody.ieee(1), 2)
    end,
    "take one full peer" => fn input ->
      {:ok, %{refused: []}} =
        Downlinks.take(input.queue, input.routes, Custody.ieee(1), 2, input.limit)
    end,
    "observe a report" => fn input ->
      {:ok, %{matched: [_]}} = Freshness.observe(input.table, input.routes, input.event, 2)
    end,
    "snapshot cadence" => fn input -> {:ok, _} = Freshness.snapshot(input.table, 2) end
  },
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/custody.md",
     title: "# Wotex Zigbee consumer custody",
     description:
       "Route, downlink and freshness tables with 8, 128 and 1,024 entries. Every call revalidates the complete supplied value. A full peer holds at most 128 downlinks and each stream retains one report."}
  ]
)
