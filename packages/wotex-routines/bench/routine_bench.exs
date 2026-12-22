Code.require_file("../test/support/continuation_fixtures.exs", __DIR__)

alias Wotex.Routines.{Compiler, Kernel}
alias Wotex.Routines.Test.ContinuationFixtures

source = %{
  "format" => "wotex.routines.source@1",
  "profile" => "bounded-composition@1",
  "id" => "cool-the-room",
  "revision" => "1",
  "parameters" => %{},
  "bindings" => ["actuator", "sensor"],
  "trigger" => %{
    "kind" => "edge",
    "binding" => "sensor",
    "direction" => "rising",
    "hysteresis" => %{"enter" => 2600, "exit" => 2400},
    "debounce_ms" => 0,
    "cooldown_ms" => 60_000
  },
  "condition" => %{"op" => "literal", "value" => true},
  "steps" => %{
    "id" => "fan-on",
    "kind" => "effect",
    "binding" => "actuator",
    "input" => true,
    "completion" => "reported_match"
  },
  "overlap" => "reject",
  "run_ms" => 10_000
}

fixture = ContinuationFixtures.fixture(sensor: true)
c = ContinuationFixtures.compile(fixture, source)

advance = fn report, edge ->
  prior = %{"original" => nil, "busy" => nil, "edge" => edge}

  {:ok, result} =
    Kernel.advance(
      c.program,
      report.event,
      report.snapshot,
      report.time,
      prior,
      c.profile,
      c.limits
    )

  result
end

# The first report sets the baseline; the third passes the threshold.
[first, quiet, hot] =
  for {value, sequence} <- [{2_200, 1}, {2_300, 2}, {2_700, 3}],
      do: ContinuationFixtures.sample(c, sequence, sequence * 100, value)

baseline = advance.(first, nil)["edge"]
%{"proposals" => []} = advance.(quiet, baseline)
%{"proposals" => [_]} = advance.(hot, baseline)

Benchee.run(
  %{
    "compile a routine" => fn ->
      {:ok, _} = Compiler.compile(source, c.context, c.profile, c.limits)
    end,
    "report without a trigger" => fn -> %{"proposals" => []} = advance.(quiet, baseline) end,
    "report that proposes an Action" => fn -> %{"proposals" => [_]} = advance.(hot, baseline) end
  },
  warmup: 1,
  time: 5,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/routine.md",
     title: "# One routine from source to proposal",
     description: """
     The routine from the package README: a fan starts when a room passes 26 degrees.
     Each report is checked in full, including the compiled program that the caller
     supplies. Sending the Action is not part of the measurement.
     """}
  ]
)
