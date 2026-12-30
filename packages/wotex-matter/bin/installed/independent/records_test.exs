Code.require_file("records.exs", __DIR__)

defmodule InstalledBridge.RecordsTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias InstalledBridge.Records

  @ticket %{
    "case" => "WMA10-T1",
    "controller" => "a",
    "ordinal" => 4,
    "generation" => 1,
    "step" => "light"
  }
  @record Map.merge(@ticket, %{"outcome" => 0, "observation" => [false, 0xFFFF_FFFF]})
  @row ["a", "light", 0, [false, "=initial"]]

  test "five finite cases, one closed record for every controller step" do
    for index <- 1..5 do
      id = "WMA10-T#{index}"
      plan = Records.plan!(id)
      assert length(plan) in 5..256
      assert [["a", "pair", 0, []], ["a", "window", 0, []], ["b", "pair", 0, []] | _] = plan
      assert Enum.take(plan, -2) == [["a", "close", 0, []], ["b", "close", 0, []]]

      Enum.with_index(plan, 1)
      |> Enum.reduce(%{}, fn
        {["host", _], _}, versions ->
          versions

        {[who, step, status, expected | _] = row, n}, versions ->
          ticket = %{
            "case" => id,
            "controller" => who,
            "ordinal" => n,
            "generation" => 1,
            "step" => step
          }

          values =
            Enum.map(expected, fn
              "boolean" -> false
              "=" <> _ -> n
              "!" <> _ -> n
              key when is_binary(key) -> Map.fetch!(versions, key)
              x -> x
            end)

          line = JSON.encode!(Map.merge(ticket, %{"outcome" => status, "observation" => values}))
          Records.accept!(line, ticket, row, versions)
      end)
    end

    assert_raise KeyError, fn -> Records.plan!("unknown") end
  end

  test "a late, duplicated, reordered, wrong-path or untyped reply never advances the case" do
    line = JSON.encode!(@record)
    assert %{"initial" => 0xFFFF_FFFF} = Records.accept!(line, @ticket, @row, %{})

    for change <- [
          %{"step" => "on"},
          %{"generation" => 2},
          %{"ordinal" => 5},
          %{"controller" => "b"},
          %{"extra" => nil},
          %{"outcome" => 126},
          %{"observation" => [true, 0]},
          %{"observation" => [false, 0x100000000]}
        ] do
      invalid = JSON.encode!(Map.merge(@record, change))
      assert catch_error(Records.accept!(invalid, @ticket, @row, %{}))
    end

    duplicate = String.replace(line, "{", ~s({"generation":1,))
    assert catch_error(Records.accept!(duplicate, @ticket, @row, %{}))
    assert catch_error(Records.accept!(String.duplicate("x", 4097), @ticket, @row, %{}))
    assert catch_error(Records.accept!(line, @ticket, ["a", "on", 0, []], %{}))
  end
end
