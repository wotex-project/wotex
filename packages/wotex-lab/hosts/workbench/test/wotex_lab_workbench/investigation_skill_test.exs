defmodule WotexLabWorkbench.InvestigationSkillTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Metrics.Catalogue
  alias WotexLabWorkbench.Investigation.{ContextStore, Skill}

  test "without a running question, every function says that it has no data" do
    callbacks = Skill.callbacks()

    assert callbacks["lab_metric_query"].("nx_batch_rows", "last") ==
             %{available: false, error: "context_store_unavailable"}

    missing = %{available: false, reason: "context_store_unavailable"}
    assert callbacks["lab_run_summary"].("current") == missing
    assert callbacks["lab_compare_runs"].() == missing
    assert Skill.snapshot().run_context == missing
    assert Skill.snapshot().metric_count == length(Catalogue.metrics())
  end

  test "input of any type is accepted, and only the two runs can be read" do
    start_supervised!(ContextStore)
    :ok = ContextStore.put(%{id: "run-2"}, %{id: "run-1"})
    summary = Skill.callbacks()["lab_run_summary"]

    assert inspect(summary.("current")) =~ "run-2"
    assert inspect(summary.("baseline")) =~ "run-1"

    for other <- ["run-1", "", nil, 7, %{}, String.duplicate("x", 100_000)] do
      refute inspect(summary.(other)) =~ "run-"
    end
  end

  test "the model is told about exactly the functions that exist" do
    documented = Regex.scan(~r/^### (\w+)\(/m, Skill.callback_docs(), capture: :all_but_first)
    assert Enum.sort(List.flatten(documented)) == Enum.sort(Map.keys(Skill.callbacks()))
  end
end
