Code.require_file("../test/support/fixtures.ex", __DIR__)

alias Wotex.Profiles.{Compiler, Interpreter}
alias Wotex.Profiles.Test.Fixtures

limits = Fixtures.limits()
profile = Fixtures.json("compiler-profile")
[template] = profile["channels"]

individual = fn {projection, reports} ->
  Enum.map(reports, fn report ->
    {:ok, proposal} = Interpreter.project(projection, report, limits)
    proposal
  end)
end

batch = fn {projection, reports} ->
  {:ok, proposals} = Interpreter.project_many(projection, reports, limits)
  proposals
end

inputs =
  for count <- [1, 8, 32], into: %{} do
    channels =
      for register <- 1..count do
        id = "sample-#{String.pad_leading(to_string(register), 2, "0")}"

        %{
          template
          | "id" => id,
            "affordance" => %{"kind" => "property", "name" => id},
            "selector" => %{"register" => register}
        }
      end

    {:ok, projection} =
      Compiler.compile(
        %{profile | "channels" => channels},
        Fixtures.closure(),
        Fixtures.json("capture"),
        limits
      )

    reports = for channel <- Enum.reverse(channels), do: Fixtures.report(projection, channel["id"])
    input = {projection, reports}
    true = individual.(input) === batch.(input)
    label = if count == 1, do: "1 report", else: "#{count} reports"
    {label, input}
  end

Benchee.run(
  %{"individual calls" => individual, "one ordered batch" => batch},
  inputs: inputs,
  warmup: 1,
  time: 3,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/report_batch.md",
     title: "# Interpret a set of measurements",
     description: """
     Each channel has one signed integer report. Both paths use the same
     projection and check each report and proposal. A batch checks the
     projection once and also bounds both lists. Setup and the comparison
     of complete outputs run before timing.
     """}
  ]
)
