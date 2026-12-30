alias Wotex.Thread.Software.Run

inventory = Jason.decode!(File.read!("test/software/acceptance.json"))
suite = inventory["lanes"]["normal"]["required"]
selected = Enum.filter(suite, &String.starts_with?(&1["name"], "test WTH08-"))
true = length(selected) == 8

inputs =
  Map.new(
    [
      {"eight Joiner cases", selected, 0},
      {"normal inventory with 230 additional tests", suite, 230}
    ],
    fn {label, required, extra} ->
      others = for n <- 1..extra//1, do: %{"module" => "Ordinary", "name" => "test case #{n}"}

      passed =
        Enum.map_join(required ++ others, fn item ->
          Jason.encode!(Map.put(item, "state", "passed")) <> "\n"
        end)

      repeated = passed <> Jason.encode!(Map.put(hd(required), "state", "passed")) <> "\n"
      {label, %{required: required, passed: passed, repeated: repeated}}
    end
  )

Benchee.run(
  %{
    "accepted suite" => fn input ->
      %{"accepted" => true} = Run.evaluate(input.required, input.passed)
    end,
    "one duplicate result" => fn input ->
      %{"accepted" => false, "duplicates" => [_]} = Run.evaluate(input.required, input.repeated)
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
     file: "bench/output/software_results.md",
     title: "# Thread software case accounting",
     description: """
     Decode ExUnit case lines and check the required inventory, including
     a duplicate of the first case at the end of the stream. Normal-suite
     inputs include synthetic passing tests outside the required inventory.
     These measurements exclude time spent running a simulator.
     """}
  ]
)
