for source <- ~w(contract installation evidence runner) do
  Code.require_file("qualification/#{source}.exs", __DIR__)
end

defmodule Wotex.Zigbee.Check.InstalledQualificationTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Zigbee.Check.Qualification.{Contract, Installation, Runner}

  @moduletag timeout: 3_650_000

  test "the pinned installation rejects drift before launch and gives two equivalent runs" do
    source = System.fetch_env!("WOTEX_ZIGBEE_QUALIFICATION_INSTALL")
    pin = System.fetch_env!("WOTEX_ZIGBEE_QUALIFICATION_PIN")
    manifest = Installation.verify!(source)
    assert Contract.digest(Contract.encode(manifest)) == pin
    root = Path.join(source, "qualification-test-" <> Base.encode16(:crypto.strong_rand_bytes(12)))
    Contract.create!(root)
    on_exit(fn -> File.rm_rf!(root) end)

    # Tamper only with the temporary copy. Even a failed negative test must
    # leave the original archive, driver and operator workspace intact.
    for name <- ~w(installation installation.json) do
      File.cp_r!(Path.join(source, name), Path.join(root, name))
    end

    File.chmod!(Path.join(root, "installation"), 0o700)
    assert Installation.verify!(root) == manifest

    for fixture <- ["inventory", "inventory-v2"] do
      exercise(root, pin, fixture)
    end

    assert Installation.verify!(source) == manifest
  end

  defp exercise(root, pin, fixture) do
    inventory = File.read!("test/support/qualification/#{fixture}.json")
    data = Contract.decode(inventory)
    data = %{data | "installation_sha256" => pin, "inventory_sha256" => Contract.digest(inventory)}
    input = Path.join(root, fixture <> ".json")
    plan = Path.join(root, fixture <> "-plan.json")
    Contract.write!(input, Contract.encode(data))
    assert {0, %{"plan_sha256" => digest}} = Runner.command(["plan", input, plan])
    assert digest == Contract.digest(Contract.read!(plan))
    reject_changes(root, plan, digest)
    first = run(root, fixture <> "-first", plan, digest)
    second = run(root, fixture <> "-second", plan, digest)
    assert first == second

    if data["version"] == 2 do
      verify_bindings(Path.join(root, fixture <> "-first"), plan, digest)
    end
  end

  defp verify_bindings(output, plan, digest) do
    file = Path.join(output, "mains.observation.json")
    bytes = Contract.read!(file)
    other = Contract.read!(Path.join(output, "sleepy.observation.json"))
    sample = Contract.decode(bytes)
    altered = %{sample | "selector_sha256" => sample["input_sha256"]}

    for bad <- [other, Contract.encode(altered)] do
      File.write!(file, bad)
      assert {1, report} = Runner.command(["verify", plan, digest, output])
      assert %{"id" => "mains", "status" => "failed"} = Enum.at(report["cases"], 3)
      assert report["physical_cases"] == Contract.physical()
    end

    File.write!(file, bytes)
    assert {0, _} = Runner.command(["verify", plan, digest, output])
  end

  defp reject_changes(root, plan, digest) do
    result = Path.join(root, "refused")
    assert {2, _} = Runner.command(["simulate", plan, String.duplicate("0", 64), result])
    refute File.exists?(result)

    for path <-
          ~w(archive.tar circuits_uart/priv/circuits_uart test/support/znp_pty.py test/support/qualification/worker.exs) do
      copy = Path.join([root, "installation", path])
      bytes = File.read!(copy)
      File.write!(copy, bytes <> <<0>>)
      assert {2, _} = Runner.command(["simulate", plan, digest, result])
      refute File.exists?(result)
      File.write!(copy, bytes)
    end
  end

  defp run(root, name, plan, digest) do
    output = Path.join(root, name)
    assert {0, report} = Runner.command(["simulate", plan, digest, output])
    assert {0, ^report} = Runner.command(["verify", plan, digest, output])
    assert report["complete"] and report["scope"] == "software only"
    assert report["physical_cases"] == Contract.physical()
    assert length(report["physical_cases"]) == 11
    assert Enum.all?(report["physical_cases"], &(&1["status"] == "not_run"))

    assert Enum.map(report["cases"], & &1["id"]) ==
             ~w(negotiate interview reset mains sleepy loss offline)

    assert Enum.all?(report["cases"], &(&1["status"] == "passed"))
    refute File.exists?(Path.join(output, ".case"))

    for row <- report["cases"] do
      # Scheduling changes the observed gap. Verification has already
      # recomputed it against the pinned bound on both edges of the window.
      update_in(row["counters"], &Map.delete(&1, "longest_gap_ms"))
    end
  end
end
