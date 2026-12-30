defmodule Wotex.Lab.RehearsalLimitsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Wotex.Lab.Test.RehearsalFixture

  alias Wotex.Lab.{Error, Rehearsal}

  @max 9_007_199_254_740_991

  test "an unsupported or ambiguous plan fails before any event" do
    good = plan()

    bad_plans = [
      nil,
      %{},
      :atom,
      %{good | rule: :wrong},
      Map.put(good, :__struct__, __MODULE__),
      Map.put(good, :unknown, "private"),
      %{good | channels: %{}},
      %{good | channels: %{"A" => good.channels["lux"]}},
      put_in(good, [:channels, "lux", :source], String.duplicate("x", 33)),
      put_in(good, [:channels, "edge", :source], <<255>>),
      put_in(good, [:channels, "button"], nil),
      put_in(good, [:channels, "edge", :max_age_ms], 0),
      put_in(good, [:channels, "level", :domain], {:integer, 1, 0, "C"}),
      put_in(good, [:channels, "level", :domain], {:counter, 0, 100, "Wh"}),
      put_in(good, [:channels, "energy", :domain], {:counter, -1, 100, "J"}),
      put_in(good, [:channels, "energy", :domain], {:integer, 0, @max + 1, "W"}),
      put_in(good, [:channels, "lux", :domain], {:integer, 0, 100, ""}),
      put_in(good, [:channels, "lux", :domain], {:integer, 0, 100, "m\n"}),
      put_in(good, [:channels, "energy", :domain], {:integer, 0, 10, String.duplicate("z", 25)}),
      put_in(good, [:rule, :feedback], "missing"),
      put_in(good, [:rule, :trigger], "level"),
      put_in(good, [:rule, :action], "contains spaces"),
      put_in(good, [:rule, :manual], "edge"),
      put_in(good, [:rule, :manual], "energy"),
      put_in(good, [:rule, :desired], 101),
      put_in(good, [:rule, :timeout_ms], 60_001),
      put_in(good, [:rule, :hold_ms], -1),
      put_in(good, [:rule, :guards], :bad),
      put_in(good, [:rule, :guards], [:invalid]),
      put_in(good, [:rule, :guards], [{"lux", :lt, 1} | nil]),
      put_in(good, [:rule, :guards], [{"lux", :lt, 10}, {"lux", :gt, 5}]),
      put_in(good, [:rule, :guards], [{"missing", :eq, 1}]),
      put_in(good, [:rule, :guards], [{"button", :lt, true}]),
      put_in(good, [:rule, :guards], [{"edge", :eq, false}]),
      put_in(good, [:rule, :guards], [{"level", :gt, 1}]),
      put_in(good, [:rule, :guards], [{"lux", :unknown, 1}]),
      put_in(good, [:rule, :guards], [{"lux", :eq, 0.0}])
    ]

    for bad <- bad_plans do
      assert {:error, %Error{code: :invalid_plan, phase: :rehearsal} = error} =
               Rehearsal.play(bad, [:invalid])

      refute inspect(error) =~ "private"
    end
  end

  test "exact plan limits and one over" do
    channel = %{source: String.duplicate("a", 32), domain: :boolean, max_age_ms: 3_600_000}
    channels = Map.new(1..32, &{"test-#{&1}", channel})
    guards = Enum.map(4..11, &{"test-#{&1}", :eq, true})

    rule = %{
      plan().rule
      | manual: "test-1",
        trigger: "test-2",
        feedback: "test-3",
        guards: guards,
        desired: true,
        timeout_ms: 60_000,
        hold_ms: 3_600_000
    }

    large = %{channels: channels, rule: rule}
    assert {:ok, _} = Rehearsal.play(large, [])

    assert {:error, %{code: :invalid_plan}} =
             Rehearsal.play(put_in(large, [:channels, "extra"], channel), [])

    extra = put_in(large, [:rule, :guards], [{"test-12", :eq, true} | guards])
    assert {:error, %{code: :invalid_plan}} = Rehearsal.play(extra, [])
  end

  test "invalid events identify the step without disclosing any input" do
    for bad <- [
          :unknown,
          {:advance, -1},
          {:advance, 0},
          {:approve, 1, :maybe},
          {:cancel, 0},
          {:disconnect, "private"},
          {:replace, "missing"},
          sample("private", 1),
          sample("edge", 1),
          sample("level", 65.0),
          sample("level", 101),
          sample("level", 5, 0),
          sample("level", 5, @max + 1),
          sample("level", 5, 1, -1),
          sample("level", 5, 1, 1),
          sample("edge", true, 1, 0, 0),
          sample(["level"], 1)
        ] do
      assert {:error, %Error{code: :invalid_event, phase: :rehearsal, path: "/events/5"} = e} =
               Rehearsal.play(plan(), followed_by(edge(), bad))

      refute inspect(e) =~ "private"
    end

    assert {:error, %{code: :invalid_event}} = Rehearsal.play(plan(), nil)
    assert {:error, %{code: :invalid_event}} = Rehearsal.play(plan(), [{:advance, 1} | :improper])
  end

  test "bounded traces leave space for deadlines" do
    max_clock = @max - 3_600_000
    full = List.duplicate({:advance, 1}, 128)
    assert {:ok, %{now_ms: 128, trace: trace}} = Rehearsal.play(plan(), full)
    assert length(trace) == 128
    assert {:error, %{code: :event_limit}} = Rehearsal.play(plan(), [{:advance, 1} | full])
    assert {:ok, %{now_ms: ^max_clock}} = Rehearsal.play(plan(), [{:advance, max_clock}])

    assert {:error, %{code: :time_overflow}} =
             Rehearsal.play(plan(), [{:advance, max_clock}, {:advance, 1}])
  end
end
