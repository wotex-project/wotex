Code.require_file("../test/support/continuation_fixtures.exs", __DIR__)

alias Wotex.Routines.{PredicateMachine, Profile}
alias Wotex.Routines.Test.ContinuationFixtures

%{profile: base} = ContinuationFixtures.fixture()
{:ok, profile} = Profile.new(Map.put(base.data, "predicate_nodes", 4096))

inputs =
  for width <- [2, 64, 4095], into: %{} do
    suffix = [["literal", "unknown"], ["all", width]]
    program = List.duplicate(["literal", true], width - 1) ++ suffix
    {:ok, "unknown"} = PredicateMachine.run(program, %{}, profile)
    {"#{width} operands", program}
  end

Benchee.run(
  %{
    "64 evaluations" => fn program ->
      Enum.each(1..64, fn _ -> PredicateMachine.run(program, %{}, profile) end)
    end
  },
  inputs: inputs,
  warmup: 1,
  time: 5,
  memory_time: 1,
  formatters: [
    Benchee.Formatters.Console,
    {Benchee.Formatters.Markdown,
     file: "bench/output/predicate.md",
     title: "# Predicate evaluation",
     description: """
     Each sample runs one program 64 times. Time and allocation are per batch.

     Each program pushes true values followed by one unknown and combines them
     with `all`. There is no decisive false value. The largest program uses all
     4,096 instructions. The measurement includes stack construction and reduction.
     Compilation and fixture setup happen before the timer starts.
     """}
  ]
)
