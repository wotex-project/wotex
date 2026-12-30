Code.require_file("../test/support/decision_fixtures.exs", __DIR__)
Code.require_file("../test/support/decision_bound_reference.exs", __DIR__)

alias Wotex.Routines.{Arbitration, Decision, Error, Limits}
alias Wotex.Routines.Test.{ContinuationFixtures, DecisionBoundReference, DecisionFixtures}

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
    bytes = IO.iodata_length(DecisionBoundReference.canonical(decision.data))
    {:ok, short} = Limits.new(%{c.limits.data | "max_bytes" => bytes - 1})

    {:error, %Error{code: :limit_or_json_error}} =
      Decision.check(decision, context, c.profile, short)

    {"#{count * 16} retained proposals",
     %{collection: retained, decision: decision, context: context, short: short}}
  end

Benchee.run(
  %{
    "arbitrate" => fn %{collection: collection, context: context} ->
      {:ok, _} = Arbitration.decide(collection, context["dispositions"], 16, c.profile, c.limits)
    end,
    "verify decision" => fn %{decision: decision, context: context} ->
      {:ok, _} = Decision.check(decision, context, c.profile, c.limits)
    end,
    "refuse one byte over budget" => fn %{decision: decision, context: context, short: short} ->
      {:error, %Error{code: :limit_or_json_error}} =
        Decision.check(decision, context, c.profile, short)
    end
  },
  inputs: inputs,
  warmup: 1,
  time: 5,
  memory_time: 1,
  reduction_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/decision.md",
     title: "# Arbitration and decision verification",
     description: """
     Each program retains sixteen effects. Every other contributor has a selected
     override. The last of 64 programs conflicts with the first. The batch limit
     is sixteen groups. The timing includes public input and output checks.
     The refusal case sets the byte limit one below the independently
     encoded size of the decision, before checking the full input envelope.
     Fixture construction and application effects are outside the measurement.
     """}
  ]
)
