Code.require_file("../test/support/decision_fixtures.exs", __DIR__)

alias Wotex.Routines.{Arbitration, Decision}
alias Wotex.Routines.Test.{ContinuationFixtures, DecisionFixtures}

c = ContinuationFixtures.fixture()

inputs =
  for count <- [1, 16, 64], into: %{} do
    initial = DecisionFixtures.collection(c, DecisionFixtures.capacity_input(c, count))
    retained = DecisionFixtures.collection(c, DecisionFixtures.retained(initial))
    decision = DecisionFixtures.decision(c, retained)

    dispositions =
      retained.data["proposals"]
      |> Enum.with_index()
      |> Map.new(fn {proposal, index} ->
        override = if rem(index, 2) == 0, do: "selected", else: "none"
        {proposal["step_original"], %{"constraint" => "allowed", "override" => override}}
      end)

    context = DecisionFixtures.context(c, retained, 16, dispositions)
    {:ok, result} = Decision.check(decision, context, c.profile, c.limits)
    true = result["arbitration"] === context["arbitration"]
    true = length(result["proposal_states"]) == count * 16
    {"#{count * 16} retained proposals", {retained, decision, context}}
  end

Benchee.run(
  %{
    "arbitrate" => fn {collection, _, context} ->
      {:ok, _} = Arbitration.decide(collection, context["dispositions"], 16, c.profile, c.limits)
    end,
    "verify decision" => fn {_, decision, context} ->
      {:ok, _} = Decision.check(decision, context, c.profile, c.limits)
    end
  },
  inputs: inputs,
  warmup: 1,
  time: 15,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/decision.md",
     title: "# Arbitration and decision verification",
     description: """
     Each program retains sixteen effects. Every other contributor has a selected
     override. The last of 64 programs conflicts with the first. The batch limit
     is sixteen groups. The timing includes public input and output checks.
     Fixture construction and application effects are outside the measurement.
     """}
  ]
)
