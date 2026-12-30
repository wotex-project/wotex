alias Wotex.Binding.MQTT.Topic

prefix = String.duplicate("x", 65_533)
separators = String.duplicate("/", 65_535)
pluses = String.duplicate("+/", 32_767) <> "+"
mixed = String.duplicate("x/+/", 16_383) <> "+"

inputs = [
  {"all separators", {separators, separators, true}},
  {"parent of a final #", {prefix <> "/#", prefix, true}},
  {"literal after a wildcard", {"+/" <> prefix, "x/" <> prefix, true}},
  {"one long level", {"+", prefix, true}},
  {"last byte differs", {prefix <> "/a", prefix <> "/b", false}},
  {"single-level wildcards", {pluses, String.duplicate("/", 32_767), true}},
  {"alternating literals and wildcards", {mixed, String.duplicate("x/v/", 16_383), true}},
  {"misplaced #", {prefix <> "#/", prefix, false}}
]

Benchee.run(
  %{
    "Topic.matches?/2" => fn {filter, name, expected} ->
      ^expected = Topic.matches?(filter, name)
    end
  },
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/topic_levels.md",
     title: "# Topic Filter matching near the byte limit",
     description: """
     Each call validates a Topic Filter and a Topic Name and checks the match
     result. The inputs separate long literal spans from repeated empty levels
     and single-level wildcards. The alternating filter is 65,533 bytes long.
     The single wildcard stands for one 65,533-byte level. The remaining
     filters reach the 65,535-byte limit.
     """}
  ]
)
