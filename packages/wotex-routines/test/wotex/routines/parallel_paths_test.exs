Code.require_file("../../support/parallel_fixtures.exs", __DIR__)

defmodule Wotex.Routines.ParallelPathsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Witness}
  alias Wotex.Routines.Test.ParallelFixtures, as: P
  alias Wotex.Routines.Test.TraceFixtures, as: T

  @tag timeout: 420_000
  test "every labelled parallel edge replays with both equivalent and opposing decisions" do
    for {inputs, grammar, count} <- [{[false, false], 1, 217}, {[true, false], 2, 209}] do
      c = P.model(inputs, grammar)
      assert length(c.graph.edges) == count

      for edge <- c.graph.edges do
        steps = List.insert_at(Map.fetch!(c.graph.paths, edge["from"]), -1, edge)
        sample = P.sample(c, Enum.map(steps, & &1["event"]))
        assert sample.trace["edges"] == steps
        assert {:ok, direct} = Witness.replay(c.program, sample.witness, c.profile, c.limits)
        assert {:ok, result} = P.replay(sample)
        assert result["witness"] === direct
        assert length(result["cuts"]) == length(steps)
        refute direct["reproduced"]
      end
    end
  end

  @tag timeout: 240_000
  test "the longest legal history keeps both identities and forbids a further charge" do
    c = P.model([true, true], 2)
    labels = ~w(manual hold-right hold-left) ++ List.duplicate("hold-right", 253)

    limits = %{
      "max_states" => 4,
      "max_depth" => 256,
      "max_transitions" => 257,
      "max_output_bytes" => c.limits.data["max_bytes"]
    }

    assert {:ok, result} = P.replay(T.rebind(P.sample(c, labels), limits))
    assert length(result["cuts"]) == 256
    assert [_, _] = Enum.flat_map(result["witness"]["transitions"], & &1["proposals"])
    assert [_, _] = List.last(result["witness"]["transitions"])["run"]["spent"]

    assert {:error, %Error{code: :analysis_bound}} =
             P.replay(T.rebind(P.sample(c, List.insert_at(labels, -1, "hold-left")), limits))
  end
end
