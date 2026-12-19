defmodule Wotex.Conformance.DependencySecurityTest do
  @moduledoc false

  use ExUnit.Case, async: true

  @decimal_lock {:hex, :decimal, "3.2.1",
                 "32ac83ab7c5e4d6f023886f95c68679d867d688fda3b3ce943f1c02b7397773a", [:mix], [],
                 "hexpm", "d965b1477e3265351fa10f545c318b057254873bee9b86b26e9ed5c474483c75"}

  test "the reviewed Decimal cohort is exact and has no advisory suppression" do
    assert Mix.Dep.Lock.read()[:decimal] == @decimal_lock
    assert Application.spec(:decimal, :vsn) == ~c"3.2.1"

    assert [] ==
             Mix.Project.config()
             |> Keyword.get(:hex, [])
             |> Keyword.get(:ignore_advisories, [])
  end

  test "default parser limits reject the reported payload and enforce exact thresholds" do
    task =
      Task.async(fn ->
        for input <- [
              "1e1000000000",
              "1e-1000000000",
              "1e6145",
              "1e-6145",
              String.duplicate("1", 35)
            ] do
          assert Decimal.parse(input) == :error
          assert Decimal.cast(input) == :error
          assert_raise Decimal.Error, fn -> Decimal.new(input) end
        end

        for input <- ["1e6144", "1e-6144", String.duplicate("1", 34)] do
          assert {%Decimal{}, ""} = Decimal.parse(input)
          assert {:ok, %Decimal{}} = Decimal.cast(input)
          assert %Decimal{} = Decimal.new(input)
        end

        :ok
      end)

    try do
      assert {:ok, :ok} = Task.yield(task, 1_000)
    after
      Task.shutdown(task, :brutal_kill)
    end
  end
end
