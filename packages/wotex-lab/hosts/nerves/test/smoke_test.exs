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

    for target <- [:rpi5, :rpi3, :rpi4, :qemu_aarch64] do
      Application.put_env(key, :target, target)
      assert {:ok, %{evidence: evidence}} = Smoke.run()
      assert [%{id: "WLB-C10:host-boot", status: :not_run} | rest] = evidence.assertions
      assert Enum.all?(rest, &(&1.status == :pass))
      assert %{target: "host", hardware: "not-run"} = evidence.outcomes
      assert "target:host" in evidence.inputs
      refute "target:#{target}" in evidence.inputs
    end
  end

  test "each firmware target has its own locked system and the host has none" do
    systems =
      for {app, version, opts} <- Mix.Project.config()[:deps],
          target = opts[:targets],
          into: %{} do
        assert opts[:runtime] == false
        assert {:hex, ^app, ^version, _, _, _, _, _} = Mix.Dep.Lock.read()[app]
        {target, {app, version}}
      end

    assert systems == %{
             rpi5: {:nerves_system_rpi5, "2.1.2"},
             rpi3: {:nerves_system_rpi3, "2.1.2"},
             rpi4: {:nerves_system_rpi4, "2.1.2"},
             qemu_aarch64: {:nerves_system_qemu_aarch64, "0.4.2"}
           }
  end

  test "host cohort exercises the target code without claiming hardware boot" do
    assert {:ok,
            %{
              result: %{proposal: 22.0, before_restart: 20.0, after_restart: 21.0},
              evidence: %Record{} = evidence
            }} = Smoke.run()

    assert evidence.scenario_id == "nerves-host-smoke"
    assert Enum.find(evidence.assertions, &(&1.id == "WLB-C10:host-boot")).status == :not_run
    assert Enum.all?(Enum.drop(evidence.assertions, 1), &(&1.status == :pass))
    assert evidence.cleanup == %{status: :ok, details: %{things: 0}}
    refute inspect(evidence) =~ "/" <> "Users/"
  end
end
