defmodule WotexLabNerves.SmokeTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Lab.Evidence.Record
  alias WotexLabNerves.Smoke

  test "the host cohort neither requires nor starts the firmware bootstrap" do
    assert Mix.target() == :host
    assert Mix.Project.config()[:archives] == []
    refute List.keymember?(Application.started_applications(), :nerves_bootstrap, 0)
  end

  test "a runtime target setting cannot turn a host smoke into a device boot" do
    key = :wotex_lab_nerves
    original = Application.fetch_env!(key, :target)
    on_exit(fn -> Application.put_env(key, :target, original) end)
    Application.put_env(key, :target, :rpi4)

    assert {:ok, %{evidence: evidence}} = Smoke.run()
    assert [%{id: "WLB-C10:rpi4-boot", status: :not_run} | rest] = evidence.assertions
    assert Enum.all?(rest, &(&1.status == :pass))
    assert %{target: "host", hardware: "not-run"} = evidence.outcomes
    assert "target:host" in evidence.inputs
    refute "target:rpi4" in evidence.inputs
  end

  test "host cohort exercises the target code without claiming hardware boot" do
    assert {:ok,
            %{
              result: %{proposal: 22.0, before_restart: 20.0, after_restart: 21.0},
              evidence: %Record{} = evidence
            }} = Smoke.run()

    assert evidence.scenario_id == "nerves-rpi4-smoke"
    assert Enum.find(evidence.assertions, &(&1.id == "WLB-C10:rpi4-boot")).status == :not_run
    assert Enum.all?(Enum.drop(evidence.assertions, 1), &(&1.status == :pass))
    assert evidence.cleanup == %{status: :ok, details: %{things: 0}}
    refute inspect(evidence) =~ "/" <> "Users/"
  end
end
