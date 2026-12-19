defmodule Wotex.DependencySecurityTest do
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

  test "attacker-controlled rounding scales complete under a small heap and retain numeric meaning" do
    owner = self()
    tag = make_ref()

    {pid, monitor} =
      spawn_monitor(fn ->
        Process.flag(:max_heap_size, %{size: 262_144, kill: true, error_logger: false})
        number = Decimal.new("1.5")

        assert_raise Decimal.Error, fn -> Decimal.round(number, -10_000_000) end
        assert_raise Decimal.Error, fn -> Decimal.round(number, 10_000_000) end
        Decimal.Context.set(%{Decimal.Context.get() | emin: :infinity, emax: :infinity})
        zero = Decimal.round(number, -10_000_000)
        assert zero.coef == 0
        assert Decimal.to_integer(zero) == 0
        assert Decimal.to_float(zero) == 0.0
        assert_raise Decimal.Error, fn -> Decimal.round(number, 10_000_000) end
        send(owner, {tag, :bounded})
      end)

    try do
      assert_receive {^tag, :bounded}, 5_000
      assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}, 1_000
    after
      if Process.alive?(pid), do: Process.exit(pid, :kill)
      Process.demonitor(monitor, [:flush])
    end
  end
end
