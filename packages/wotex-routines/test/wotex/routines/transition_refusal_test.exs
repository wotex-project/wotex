Code.require_file("../../support/continuation_fixtures.exs", __DIR__)

defmodule Wotex.Routines.TransitionRefusalTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Routines.{Error, Transition}
  alias Wotex.Routines.Test.ContinuationFixtures, as: F

  test "the checker refuses the same inputs as the kernel, with the same codes" do
    c = F.fixture() |> F.compile(%{"steps" => F.delayed_effect()})
    {:ok, first} = F.advance(c)
    run = first["run"]
    other = "sha256:" <> String.duplicate("9", 64)
    resume = F.resume(c)

    split_time =
      Map.merge(c.time, %{"format" => "wotex.routines.time@2", "utc_generation" => "utc:1"})

    refused = [
      {:foreign_event, put_in(c, [:event, "program_digest"], other), nil},
      {:missing_original, resume, nil},
      {:inactive_program, put_in(c, [:snapshot, "active_programs"], []), nil},
      {:foreign_original, put_in(resume, [:event, "original"], "original:2"), run},
      {:clock_format_mismatch, %{resume | time: split_time}, run}
    ]

    for {code, wrong, original} <- refused do
      assert {:error, %Error{code: ^code}} = F.advance(wrong, original)

      assert {:error, %Error{code: ^code}} =
               Transition.verify(
                 wrong.program,
                 wrong.event,
                 wrong.snapshot,
                 wrong.time,
                 %{"original" => original, "busy" => nil, "edge" => nil},
                 first,
                 wrong.profile,
                 wrong.limits
               )
    end
  end
end
