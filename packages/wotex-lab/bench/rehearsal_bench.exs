alias Wotex.Lab.Rehearsal

plan = %{
  channels: %{
    "motion" => %{source: "sensor", domain: :boolean, max_age_ms: 10_000},
    "light" => %{source: "meter", domain: {:integer, 0, 100_000, "mlx"}, max_age_ms: 10_000},
    "level" => %{source: "lamp", domain: {:integer, 0, 100, "%"}, max_age_ms: 5_000}
  },
  rule: %{
    trigger: "motion",
    guards: [{"light", :lt, 20_000}],
    feedback: "level",
    action: "set-level",
    desired: 65,
    manual: nil,
    hold_ms: 0,
    timeout_ms: 5_000
  }
}

short = [
  {:sample, "motion", 1, 1, 0, false},
  {:sample, "light", 1, 1, 0, 19_999},
  {:sample, "level", 1, 1, 0, 0},
  {:sample, "motion", 1, 2, 0, true},
  {:approve, 4, :unknown},
  {:advance, 1},
  {:sample, "level", 1, 2, 1, 65}
]

long = short ++ for(i <- 2..122, do: {:sample, "light", 1, i, 1, i})
invalid = List.replace_at(long, -1, {:sample, "light", 1, 122, 1, -1})
{:ok, %{trace: trace}} = Rehearsal.play(plan, short)
:matched = List.last(trace).outcome
{:ok, %{trace: trace}} = Rehearsal.play(plan, long)
128 = length(trace)
{:error, %{code: :invalid_event, path: "/events/128"}} = Rehearsal.play(plan, invalid)

Benchee.run(
  %{
    "review, missing reply and feedback" => fn -> Rehearsal.play(plan, short) end,
    "full trace" => fn -> Rehearsal.play(plan, long) end,
    "invalid final sample" => fn -> Rehearsal.play(plan, invalid) end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/rehearsal.md",
     title: "# Capability rehearsal",
     description: """
     Each call validates the plan and replays immutable input from time zero.
     The seven-event trace includes an ambiguous reply and independent feedback.
     The 128-event traces add a run of sensor readings and either complete or
     reject the last value. Inputs are prepared outside the timed function.
     """}
  ]
)
