defmodule Wotex.Lab.RehearsalTest do
  @moduledoc false

  use ExUnit.Case, async: true

  import Wotex.Lab.Test.RehearsalFixture

  alias Wotex.Lab.Rehearsal

  defp play(events, plan \\ plan()) do
    assert {:ok, snapshot} = Rehearsal.play(plan, events)
    snapshot
  end

  defp outcome(snapshot), do: List.last(snapshot.trace).outcome

  test "a source can combine channels or split them without changing the decision" do
    combined = play(edge())
    split = play(edge(), put_in(plan(), [:channels, "lux", :source], "sky"))
    assert map_size(combined.sources) == 4
    assert map_size(split.sources) == 5
    assert combined.pending == split.pending

    assert combined.pending == %{
             ticket: 4,
             action: "set-level",
             desired: 65,
             feedback: "level",
             stage: :review,
             at_ms: 0,
             deadline_ms: 5_000
           }

    assert {:ok, ^combined} = Rehearsal.play(plan(), edge())
    assert Enum.map(combined.trace, & &1.step) == [1, 2, 3, 4]
    assert outcome(combined) == :review
    assert play([]).trace == []
  end

  test "monitoring is open to other units and distinguishes reset from negative usage" do
    channels = %{
      "travel" => %{source: "drive", domain: {:integer, -500, 500, "um"}, max_age_ms: 1},
      "ticks" => %{source: "counter", domain: {:counter, 0, 999, "turn"}, max_age_ms: 2}
    }

    events = [
      sample("ticks", 999),
      sample("travel", -500),
      sample("ticks", 0, 2),
      sample("travel", 500, 2),
      {:advance, 2},
      {:approve, 1, :accepted}
    ]

    s = play(events, %{channels: channels, rule: nil})
    assert %{resets: 1, value: 0, fresh: true} = s.readings["ticks"]
    assert %{resets: 0, value: 500, fresh: false} = s.readings["travel"]
    assert is_nil(s.pending)
    assert outcome(s) == :ignored
  end

  test "only a fresh rising edge can open review" do
    for events <- [
          [sample("edge", true)],
          [sample("edge", false), sample("edge", true, 2)],
          followed_by(baseline(), sample("edge", true, 1)),
          followed_by(baseline(), sample("edge", true, 3)),
          baseline() ++ [sample("lux", 20_000, 2), sample("edge", true, 2)],
          baseline() ++ [sample("level", 65, 2), sample("edge", true, 2)],
          baseline() ++ [{:advance, 15_001}, sample("edge", true, 2, 15_001)],
          baseline() ++ [{:advance, 15_001}, sample("edge", true, 2, 0)]
        ] do
      assert is_nil(play(events).pending)
    end

    assert play(baseline() ++ [{:advance, 15_000}, sample("edge", true, 2, 15_000)]).pending
    fast = put_in(plan(), [:channels, "lux", :max_age_ms], 1)
    assert outcome(play(followed_by(edge(), {:advance, 2}), fast)) == :invalidated
    assert outcome(play(followed_by(edge(), {:advance, 5_000}))) == :expired
    assert outcome(play(followed_by(edge(), {:advance, 4_999}))) == :advanced
  end

  test "all guards must match and a boolean output has its own domain" do
    custom =
      plan()
      |> put_in([:channels, "level", :domain], :boolean)
      |> put_in([:rule, :desired], true)
      |> put_in([:rule, :manual], nil)
      |> put_in([:rule, :guards], [{"button", :eq, true}, {"energy", :gt, 5}])

    events = [sample("button", true), sample("level", false), sample("edge", false)]
    assert play(events ++ [sample("energy", 6), sample("edge", true, 2)], custom).pending
    refute play(events ++ [sample("energy", 5), sample("edge", true, 2)], custom).pending
  end

  test "an intervention closes review and duplicate delivery cannot extend the hold" do
    manual = followed_by(edge(), sample("button", true))
    assert %{pending: nil, hold_until: 10_000} = play(manual)
    held = manual ++ [{:advance, 9_999}, sample("button", true), sample("edge", false, 3)]
    assert outcome(play(followed_by(held, sample("edge", true, 4)))) == :held
    assert play(held ++ [{:advance, 1}, sample("edge", true, 4, 10_000)]).pending
    assert play(followed_by(manual, {:replace, "sensor"})).hold_until == 10_000

    expired = play([{:advance, 15_001}, sample("button", true)])
    assert expired.hold_until == 0
    assert outcome(expired) == :stale
  end

  test "an unrelated observation cannot invalidate a review or become feedback" do
    pending = followed_by(edge(), sample("energy", 65))
    assert play(pending).pending == play(edge()).pending
    assert play(followed_by(pending, {:replace, "meter"})).pending == play(edge()).pending
    assert outcome(play(followed_by(pending, sample("lux", 1, 2)))) == :invalidated
    assert outcome(play(followed_by(pending, sample("level", 65, 2)))) == :invalidated
    assert outcome(play(followed_by(pending, sample("edge", false, 3)))) == :invalidated
    assert outcome(play(followed_by(pending, {:cancel, 4}))) == :cancelled
    assert outcome(play(followed_by(pending, {:approve, 4, :refused}))) == :refused
    assert play(followed_by(pending, {:approve, 5, :accepted})).pending.stage == :review
    refute play(pending ++ [{:cancel, 4}, {:approve, 4, :accepted}]).pending
  end

  for status <- [:accepted, :unknown] do
    test "#{status} needs a later independent sample with no replay" do
      request = followed_by(edge(), {:approve, 4, unquote(status)})
      assert play(request).pending.stage == unquote(status)

      prefix = request ++ [{:advance, 1}, sample("level", 65, 2, 0), {:approve, 4, :accepted}]
      assert outcome(play(prefix)) == :ignored
      assert play(prefix).pending.stage == unquote(status)
      assert outcome(play(followed_by(prefix, sample("level", 64, 3, 1)))) == :mismatched
      s = play(followed_by(prefix, sample("level", 65, 3, 1)))
      assert outcome(s) == :matched
      assert s.pending == nil
      assert Enum.count(s.trace, &(&1.outcome in [:unknown, :accepted])) == 1

      timeout = followed_by(request, {:advance, 5_000})
      assert outcome(play(timeout)) == :unconfirmed
      refute play(followed_by(timeout, sample("level", 65, 2, 5_000))).pending
      assert outcome(play(followed_by(request, sample("button", true)))) == :unconfirmed
      assert outcome(play(followed_by(request, {:disconnect, "lamp"}))) == :unconfirmed
    end
  end

  test "loss retires every channel on a source and replacement needs a new baseline" do
    loss = followed_by(edge(), {:disconnect, "sensor"})
    assert outcome(play(loss)) == :invalidated
    refute play(loss).sources["sensor"].online
    assert play(loss).readings |> Map.keys() == ["level"]
    assert outcome(play(followed_by(loss, sample("lux", 1, 2)))) == :ignored
    restored = loss ++ [{:replace, "sensor"}, sample("edge", true, 3)]
    assert outcome(play(restored)) == :ignored
    assert play(restored).sources["sensor"] == %{generation: 2, online: true}
    fresh = restored ++ [sample("lux", 1, 1, 0, 2), sample("edge", true, 1, 0, 2)]
    refute play(fresh).pending
    assert play(fresh ++ [sample("edge", false, 2, 0, 2), sample("edge", true, 3, 0, 2)]).pending
  end

  test "offline manual input blocks a new review until the operator replaces that source" do
    disabled = [{:disconnect, "remote"} | edge()]
    assert outcome(play(disabled)) == :missing
    enabled = disabled ++ [{:replace, "remote"}, sample("edge", false, 3), sample("edge", true, 4)]
    assert play(enabled).pending
  end

  test "a regressing timestamp cannot refresh the last sample" do
    events = [{:advance, 10}, sample("lux", 15, 5, 10), sample("lux", 2, 6, 9)]
    assert %{sequence: 5, value: 15, observed_ms: 10} = play(events).readings["lux"]
    assert outcome(play(events)) == :ignored
  end
end
