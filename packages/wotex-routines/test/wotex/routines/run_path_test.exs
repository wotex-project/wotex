Code.require_file("../../support/decision_fixtures.exs", __DIR__)

defmodule Wotex.Routines.RunPathTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Compiler, Decision, Error, Run, Transition, Validation}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F
  alias Wotex.Routines.Test.DecisionFixtures, as: D

  test "a compiled path must match regenerated integers even when its old digest is retained" do
    c = conditional(1, true)
    data = c.program.data
    assert :ok = Compiler.current(data, c.context, c.profile, c.limits)

    for branch <- ~w(then else) do
      wrong = update_in(data, ["ir", "steps", branch, "path"], &float_coordinate/1)

      assert {:error, %Error{code: :stale_or_forged_program}} =
               Compiler.current(wrong, c.context, c.profile, c.limits)

      assert {:error, %Error{code: :stale_or_forged_program}} =
               Compiler.to_map(%{c.program | data: wrong}, c.profile, c.limits)
    end
  end

  test "retained original and busy state reject float coordinates before kernel traversal" do
    for grammar <- [1, 2], truth <- [true, false] do
      c = conditional(grammar, truth)
      assert {:ok, %{"run" => run}} = F.advance(c)
      assert {:ok, %Run{data: ^run}} = Run.new(run, c.program, c.profile, c.limits)
      assert {:ok, _} = F.advance(F.resume(c), run)

      assert Enum.map(run["steps"], & &1["path"]) === [[], [0], [1]]

      for index <- [1, 2] do
        wrong = change_step(run, index)
        assert wrong !== run

        assert {:error, %Error{code: :invalid_run_paths}} =
                 Run.new(wrong, c.program, c.profile, c.limits)

        assert {:error, %Error{code: :invalid_run_paths}} =
                 Run.to_map(%Run{data: wrong}, c.program, c.profile, c.limits)

        assert {:error, %Error{code: :invalid_run_paths}} = F.advance(F.resume(c), wrong)
        assert {:error, %Error{code: :invalid_run_paths}} = F.advance(c, nil, nil, wrong)
      end
    end
  end

  test "transition verification rejects both chosen and unused branch aliases" do
    for grammar <- [1, 2], truth <- [true, false] do
      c = conditional(grammar, truth)
      {:ok, result} = F.advance(c)
      prior = %{"original" => nil, "busy" => nil, "edge" => nil}
      assert :ok = verify(c, prior, result)

      for index <- [1, 2] do
        wrong = update_in(result, ["run"], &change_step(&1, index))
        assert {:error, %Error{code: :invalid_run_paths}} = verify(c, prior, wrong)
      end
    end
  end

  test "rehashing a complete collection and decision cannot repair even an unused step" do
    for grammar <- [1, 2], truth <- [true, false] do
      c = conditional(grammar, truth)
      input = D.input(c, [c])
      collection = D.collection(c, input)
      decision = D.decision(c, collection)
      current = D.context(c, collection)
      assert {:ok, _} = D.proof(fn -> Decision.check(decision, current, c.profile, c.limits) end)

      for index <- [1, 2] do
        changed =
          collection.data
          |> update_in(["transitions", Access.at(0), "result", "run"], &change_step(&1, index))
          |> rehash("collection_digest", c.limits)

        claim =
          decision.data
          |> Map.put("collection", changed)
          |> rehash("decision_digest", c.limits)

        D.proof(fn ->
          assert {:error, %Error{code: :invalid_run_paths}} =
                   Decision.verify_point(input, changed, c.profile, c.limits)

          assert {:error, %Error{code: :invalid_run_paths}} =
                   Decision.new(changed, c.profile, c.limits)

          assert {:error, %Error{code: :invalid_run_paths}} =
                   Decision.to_map(claim, c.profile, c.limits)

          assert {:error, %Error{code: :invalid_run_paths}} =
                   Decision.check(claim, current, c.profile, c.limits)
        end)
      end
    end
  end

  defp conditional(grammar, truth) do
    steps = %{
      "id" => "conditional",
      "kind" => "if",
      "condition" => %{"op" => "literal", "value" => truth},
      "then" => F.effect("on", true),
      "else" => F.effect("off", false)
    }

    c = F.compile(F.fixture(), %{"steps" => steps})
    time = Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})
    if grammar == 2, do: %{c | time: time}, else: c
  end

  defp float_coordinate(path), do: List.update_at(path, -1, &(&1 * 1.0))

  defp change_step(run, index),
    do: update_in(run, ["steps", Access.at(index), "path"], &float_coordinate/1)

  defp verify(c, prior, result) do
    D.proof(fn ->
      Transition.verify(c.program, c.event, c.snapshot, c.time, prior, result, c.profile, c.limits)
    end)
  end

  defp rehash(map, field, limits) do
    {:ok, digest} = Validation.hash(Map.delete(map, field), limits)
    Map.put(map, field, digest)
  end
end
