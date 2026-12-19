Code.require_file("../../support/decision_fixtures.exs", __DIR__)
Code.require_file("../../support/decision_reference.exs", __DIR__)

defmodule Wotex.Routines.ArbitrationWorkTest do
  @moduledoc false

  # Function call counts are VM-wide. Do not mix in concurrent arbitrations.
  use ExUnit.Case, async: false

  alias Wotex.Routines.{
    Arbitration,
    Collection,
    Compiler,
    Decision,
    Edge,
    Error,
    Kernel,
    Run,
    Snapshot,
    Transition,
    Validation
  }

  alias Wotex.Routines.Test.{ContinuationFixtures, DecisionFixtures, DecisionReference}

  test "public boundaries regenerate a supplied program even after a successful call" do
    c = ContinuationFixtures.fixture()
    initial = DecisionFixtures.collection(c, DecisionFixtures.capacity_input(c, 1))
    input = DecisionFixtures.retained(initial)
    point = DecisionFixtures.collection(c, input)
    [entry] = input["entries"]
    [transition] = point.data["transitions"]
    run = entry["prior"]["original"]
    spec = entry["program"]
    assert {:ok, _} = Snapshot.new(entry["snapshot"], spec, c.profile, c.limits)
    assert {:ok, _} = Run.new(run, spec, c.profile, c.limits)
    assert :ok = Decision.verify_point(input, point, c.profile, c.limits)

    changed = update_in(spec, ["ir", "run_ms"], &(&1 + 1))
    wrong = put_in(input, ["entries", Access.at(0), "program"], changed)
    claim = put_in(point.data, ["input"], wrong)
    %{"event" => event, "snapshot" => snapshot, "prior" => prior} = entry
    time = input["time"]
    result = transition["result"]

    for refusal <- [
          Snapshot.new(snapshot, changed, c.profile, c.limits),
          Run.to_map(run, changed, c.profile, c.limits),
          Edge.new(nil, changed, c.profile, c.limits),
          Kernel.advance(changed, event, snapshot, time, prior, c.profile, c.limits),
          Transition.verify(changed, event, snapshot, time, prior, result, c.profile, c.limits),
          Collection.evaluate(wrong, c.profile, c.limits),
          Decision.verify_point(wrong, claim, c.profile, c.limits)
        ] do
      assert {:error, %Error{code: :stale_or_forged_program}} = refusal
    end
  end

  test "an unchanged digest cannot admit a floating path in either collection grammar" do
    c = ContinuationFixtures.fixture()
    complete = DecisionFixtures.capacity_input(c, 1)

    for input <- [complete, Map.delete(complete, "format")] do
      point = DecisionFixtures.collection(c, input)
      context = DecisionFixtures.context(c, point)
      assert {:ok, _} = Collection.to_map(point, c.profile, c.limits)

      for path <- [
            ["proposals", Access.at(0), "path"],
            ["transitions", Access.at(0), "result", "proposals", Access.at(0), "path"],
            ["transitions", Access.at(0), "result", "run", "steps", Access.at(1), "path"]
          ] do
        data = update_in(point.data, path, &Enum.map(&1, fn n -> n * 1.0 end))
        assert data !== point.data
        assert data["collection_digest"] == point.data["collection_digest"]

        assert {:error, %Error{code: :stale_or_forged_collection}} =
                 Collection.to_map(data, c.profile, c.limits)

        assert {:error, %Error{code: :stale_or_forged_collection}} =
                 Arbitration.decide(
                   %{point | data: data},
                   context["dispositions"],
                   1,
                   c.profile,
                   c.limits
                 )
      end
    end
  end

  test "selected overrides and whole groups each claim their own domains once" do
    c = ContinuationFixtures.fixture()

    for members <- [1, 16, 64] do
      first = DecisionFixtures.collection(c, DecisionFixtures.capacity_input(c, members))
      retained = DecisionFixtures.collection(c, DecisionFixtures.retained(first))

      dispositions =
        retained.data["proposals"]
        |> Enum.with_index()
        |> Map.new(fn {proposal, index} ->
          override = if rem(index, 2) == 0, do: "selected", else: "none"
          {proposal["step_original"], %{"constraint" => "allowed", "override" => override}}
        end)

      expected = DecisionReference.decide(retained.data, dispositions, 16)
      {result, claims, comparisons, compilations} = work(c, retained, dispositions)
      assert result === expected

      # Each program contributes eight selected overrides, eight ordinary
      # contributors and one group. Every key covers a Thing and a role.
      assert claims == (8 + 1) * 2 * members
      assert comparisons == (8 + 1) * members
      # Collection and Kernel independently regenerate each manual program.
      assert compilations == 2 * members

      if members == 64 do
        assert Enum.frequencies_by(result["decisions"], & &1["outcome"]) == %{
                 "conflict" => 16,
                 "override-suppressed" => 16,
                 "selected" => 16,
                 "coalesced" => 240,
                 "batch-deferred" => 736
               }
      end
    end
  end

  test "a large closed field set still distinguishes missing, optional and extra keys" do
    keys = Enum.map(1..1024, &"key-#{&1}")
    values = Map.new(keys, &{&1, nil})
    extra = Map.put(values, "more", true)
    mixed = Map.delete(extra, List.last(keys))
    assert :ok = Validation.fields(values, keys)
    assert :ok = Validation.fields(extra, keys, ["more"])
    assert {:error, %Error{code: :unknown_field}} = Validation.fields(extra, keys)
    assert {:error, %Error{code: :missing_field}} = Validation.fields(mixed, keys)
    assert {:error, %Error{code: :unknown_field}} = Validation.fields(extra, keys ++ keys)
  end

  defp work(c, collection, dispositions) do
    Code.ensure_loaded!(Arbitration)
    claims = {Arbitration, :claim, 3}
    checks = {Arbitration, :incompatible?, 2}
    compiler = {Compiler, :compile, 4}
    session = :trace.session_create(__MODULE__, self(), [])

    try do
      for mfa <- [claims, checks, compiler],
          do: assert(1 == :trace.function(session, mfa, true, [:call_count]))

      assert {:ok, result} =
               Arbitration.decide(collection, dispositions, 16, c.profile, c.limits)

      {:call_count, insertions} = :trace.info(session, claims, :call_count)
      {:call_count, comparisons} = :trace.info(session, checks, :call_count)
      {:call_count, compilations} = :trace.info(session, compiler, :call_count)
      {result, insertions, comparisons, compilations}
    after
      :trace.session_destroy(session)
    end
  end
end
