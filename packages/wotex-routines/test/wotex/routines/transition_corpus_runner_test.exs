source = Path.expand("../../../bin/check_transition_corpus.exs", __DIR__)
{:__block__, _, forms} = Code.string_to_quoted!(File.read!(source))

module =
  Enum.find(forms, fn
    {:defmodule, _, [{:__aliases__, _, [:Wotex, :Routines, :TransitionCorpus]}, _]} -> true
    _ -> false
  end)

Code.compile_quoted(module, source)

defmodule Wotex.Routines.TransitionCorpusRunnerTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.TransitionCorpus

  test "the unmodified corpus requires the entire distribution with no harness failures" do
    valid = %{total: 114, failures: 0, skipped: 0, excluded: 0}
    counts = %{assertions: 0, errors: 0}
    relations = TransitionCorpus.expected_relations()
    assert TransitionCorpus.baseline_valid?(valid, counts, relations)

    totals =
      Enum.reduce(relations, %{}, fn {{axis, _}, count}, totals ->
        Map.update(totals, axis, count, &(&1 + count))
      end)

    assert totals === %{
             event: 1233,
             outcome: 1233,
             time: 1233,
             run: 1233,
             edge_proof: 72,
             bounded_refusal: 1
           }

    for {key, value} <- relations, replacement <- [value - 1, value + 1, value * 1.0] do
      refute TransitionCorpus.baseline_valid?(valid, counts, Map.put(relations, key, replacement))
    end

    swapped = Map.merge(relations, %{{:event, "due"} => 10, {:event, "elapsed_due"} => 3})

    for {result, failures, coverage} <- [
          {%{valid | total: 113}, counts, relations},
          {%{valid | total: 115}, counts, relations},
          {%{valid | failures: 1}, counts, relations},
          {%{valid | skipped: 1}, counts, relations},
          {%{valid | excluded: 1}, counts, relations},
          {valid, %{counts | errors: 1}, relations},
          {valid, %{counts | assertions: 1}, relations},
          {valid, counts, swapped},
          {valid, counts, Map.delete(relations, {:run, nil})},
          {valid, counts, Map.put(relations, {:event, "other"}, 0)}
        ] do
      refute TransitionCorpus.baseline_valid?(result, failures, coverage)
    end
  end

  test "only the complete current corpus with assertion-only failures qualifies" do
    valid = %{total: 13, failures: 1, skipped: 0, excluded: 0}
    assertions = %{assertions: 1, errors: 0}
    assert TransitionCorpus.mutation_valid?(valid, assertions)

    for {result, counts} <- [
          {%{valid | total: 12}, assertions},
          {%{valid | total: 14}, assertions},
          {%{valid | failures: 0}, %{assertions | assertions: 0}},
          {%{valid | failures: 14}, %{assertions | assertions: 14}},
          {valid, %{assertions | assertions: 2}},
          {valid, %{assertions | errors: 1}},
          {%{valid | skipped: 1}, assertions},
          {%{valid | excluded: 1}, assertions},
          {Map.put(valid, :unexpected, 1), assertions},
          {valid, Map.put(assertions, :unexpected, 1)},
          {%{valid | failures: "1"}, assertions},
          {:invalid, assertions},
          {valid, :invalid}
        ] do
      refute TransitionCorpus.mutation_valid?(result, counts)
    end
  end

  test "the actual point mutation entry accepts all current transition tests" do
    script = Path.expand("../../../bin/check_transition_corpus.exs", __DIR__)
    paths = Enum.flat_map(:code.get_path(), &["-pa", to_string(&1)])

    environment = [
      {"WOTEX_PATH_DEPS", nil},
      {"WOTEX_ROUTINES_COMPILER_BASIS", nil},
      {"MIX_ENV", nil},
      {"MIX_BUILD_PATH", nil},
      {"MIX_BUILD_ROOT", nil},
      {"MIX_DEPS_PATH", nil}
    ]

    {output, status} =
      System.cmd("elixir", paths ++ [script, "--mutant", "point_basis"],
        cd: File.cwd!(),
        env: environment,
        stderr_to_stdout: true
      )

    assert status == 0, output
    [[_, marker]] = Regex.scan(~r/^POINT_MUTANT (.+)$/m, output)
    result = JSON.decode!(marker)
    assert result["name"] == "point_basis"
    assert result["tests"] == 13
    assert result["errors"] == 0
    assert result["failures"] > 0
    assert result["assertions"] == result["failures"]
  end
end
