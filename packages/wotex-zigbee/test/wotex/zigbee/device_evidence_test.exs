Code.require_file("../../support/device_inventory.exs", __DIR__)

defmodule Wotex.Zigbee.DeviceEvidenceTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Zigbee.Check.Device.{CLI, Plan, Record}
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C
  alias Wotex.Zigbee.TestDeviceInventory, as: Fixtures

  @moduletag :tmp_dir

  setup %{tmp_dir: temp} do
    %{paths: Fixtures.private(temp), inventory: Fixtures.inventory()}
  end

  test "an operator selects the cohort, reporting targets and individual grants", ctx do
    inv = ctx.inventory
    primary = inv["grants"]["coordinator_usb"]

    for rejected <- [
          Map.delete(inv, "run_sha256"),
          put_in(inv, ["cohort", "host"], "host"),
          update_in(inv, ["cohort"], &Map.delete(&1, "protocol")),
          put_in(inv, ["bindings", "extra"], primary),
          put_in(inv, ["grants", "power_recovery"], primary),
          put_in(inv, ["grants", "unknown"], C.digest("unknown")),
          Map.put(inv, "grants", %{}),
          Map.put(inv, "grants", %{"cross_chip_restore" => primary}),
          put_in(inv, ["samples", Access.at(0), "remote_endpoint"], 0),
          put_in(inv, ["samples", Access.at(1), "duration_ms"], 86_200_001),
          put_in(inv, ["samples", Access.at(1), "type"], 0xFF)
        ] do
      File.write!(ctx.paths.input, C.encode(rejected))
      assert {2, _} = CLI.command(["plan", ctx.paths.input, ctx.paths.plan])
      refute File.exists?(ctx.paths.plan)
    end

    longer =
      inv
      |> put_in(["samples", Access.at(1), "duration_ms"], 86_200_000)
      |> put_in(["samples", Access.at(1), "batch"], 1_024)
      |> put_in(["samples", Access.at(1), "timeout_ms"], 60_000)
      |> put_in(["samples", Access.at(1), "manufacturer"], 0)

    assert Plan.build!(longer)["inventory"] == longer
    refute Plan.build!(inv) == Plan.build!(longer)
  end

  test "private paths, immutable pins, size and object closure precede review", ctx do
    p = ctx.paths

    for bytes <- [~S({"version":1,"version":1}), :binary.copy("a", 65_537)] do
      File.write!(p.input, bytes)
      assert {2, _} = CLI.command(["plan", p.input, p.plan])
    end

    File.rm!(p.input)
    c = freeze(ctx)
    assert {2, _} = CLI.command(["plan", p.input, p.plan])
    assert {2, _} = CLI.command(["plan", p.input, p.input])
    assert {2, _} = CLI.command(["next", p.plan, C.digest("changed"), p.directory])
    assert {2, _} = CLI.command(["next", p.plan, c.pin, p.directory <> "/."])
    assert {2, _} = CLI.command(["simulate", p.plan, c.pin, p.directory])
    assert {2, _} = CLI.command(["plan", p.input, p.plan, "--extra"])
    link = p.plan <> "-alias"
    File.ln_s!(p.plan, link)
    assert {2, _} = CLI.command(["next", link, c.pin, p.directory])
    File.chmod!(p.directory, 0o755)
    assert {1, _} = next(c)
    File.chmod!(p.directory, 0o700)
    File.ln_s!(p.plan, file(c, "coordinator_usb"))
    assert {1, _} = seal(c)
    File.rm!(file(c, "coordinator_usb"))
    File.write!(file(c, "coordinator_usb"), :binary.copy("x", 65_537))
    assert {1, _} = seal(c)
    refute File.exists?(p.index)
  end

  test "all eleven steps retain both witnesses, independent evidence and explicit review", ctx do
    c = freeze(ctx)
    assert length(c.plan["cases"]) == 11

    for row <- c.plan["cases"] do
      id = row["id"]
      assert {0, %{"id" => ^id, "step" => step, "observations" => required}} = next(c)
      assert "released" in required

      if id in ["power_recovery", "usb_recovery"] do
        assert step == "witness_required"
      end

      if id in ~w(isolated_backup_restore cross_chip_restore channel_migration key_rotation) do
        assert step == "import"
      end

      retain(c, id, record(c, id))
    end

    assert {0, %{"step" => "ready_for_review"}} = next(c)
    assert {0, %{"index_sha256" => index}} = seal(c)
    assert {2, _} = seal(c)
    assert {2, _} = review(c, C.digest("different"))
    assert {0, result} = review(c, index)
    assert {0, ^result} = review(c, index)
    assert result["complete"] and result["physical_acceptance"] == "not_assessed"
    assert Enum.all?(result["cases"], &(&1["status"] == "recorded"))
    refute C.encode(result) =~ ~r/[0-9a-f]{64}|passed|\\.json|source|[\/]/
    assert Enum.map(result["cases"], & &1["id"]) == Enum.map(C.physical(), & &1["id"])
  end

  test "partial grants do not block preparation and conditional cases stay unrun", ctx do
    grants = Map.take(ctx.inventory["grants"], ["power_recovery"])
    c = freeze(%{ctx | inventory: %{ctx.inventory | "grants" => grants}})
    assert {0, %{"step" => "witness_required", "id" => "power_recovery"}} = next(c)
    retain(c, "power_recovery", record(c, "power_recovery"))
    assert {0, %{"step" => "grant_required", "id" => "coordinator_usb"}} = next(c)
    assert {0, %{"index_sha256" => index}} = seal(c)
    assert {1, result} = review(c, index)
    assert Enum.count(result["cases"], &(&1["status"] == "not_run")) == 10
    assert status(result, "power_recovery") == "recorded"
    assert status(result, "channel_migration") == "not_run"
  end

  test "an incomplete or wrong witness can never clear a disruption", ctx do
    c = freeze(ctx)
    id = "usb_recovery"
    data = record(c, id)
    assert assess(c, id, %{data | "witness" => nil}) == "incomplete"

    for changed <- [
          put_in(data, ["witness", "run_sha256"], C.digest("different")),
          put_in(data, ["witness", "id"], "power_recovery"),
          put_in(data, ["witness", "stimulus_ms"], 3),
          put_in(data, ["witness", "recovered_ms"], 86_400_001),
          %{data | "grant_sha256" => c.inventory["grants"]["power_recovery"]},
          %{data | "id" => "power_recovery"},
          %{data | "cohort_sha256" => C.digest("firmware changed")},
          Map.put(data, "unrecognized", 1)
        ] do
      assert assess(c, id, changed) == "changed"
    end

    duplicate = put_in(data, ["witness", "source_sha256"], data["source_sha256"])
    retain(c, id, duplicate)
    assert {1, %{"id" => ^id, "step" => "review_required"}} = next(c)
    assert {1, _} = seal(c)
  end

  test "independent window counters cannot hide stale readings, loss or extra fields", ctx do
    c = freeze(ctx)
    id = "reporting_soak"
    full = record(c, id)
    [first, second] = full["samples"]
    assert assess(c, id, full) == "recorded"
    assert assess(c, id, %{full | "samples" => [first]}) == "incomplete"
    assert assess(c, id, %{full | "samples" => [second, first]}) == "changed"

    for changed <- [
          %{first | "events" => 5},
          %{first | "plan_sha256" => C.digest("other")},
          %{first | "longest_gap_ms" => 69},
          %{first | "longest_gap_ms" => 351},
          %{first | "cohort_sha256" => second["cohort_sha256"]},
          %{first | "events" => 1_000_001, "reports" => 1_000_001},
          Map.put(first, "within_limits", true)
        ] do
      assert assess(c, id, %{full | "samples" => [changed, second]}) == "changed"
    end

    for failed <- [
          %{first | "reports" => 3, "repeated" => 1},
          %{first | "reports" => 3, "rejected" => 1},
          %{first | "framing_faults" => 1},
          %{first | "dropped" => 1}
        ] do
      assert assess(c, id, %{full | "samples" => [failed, second]}) == "failed"
    end
  end

  test "both edges count and no report leaves a complete interval of silence", ctx do
    inv = put_in(ctx.inventory, ["samples", Access.at(0), "max_gap_ms"], 100)
    c = freeze(%{ctx | inventory: inv})
    id = "reporting_soak"
    data = record(c, id)
    [first, second] = data["samples"]

    for {gap, status} <- [{70, "recorded"}, {100, "recorded"}, {101, "failed"}] do
      changed = %{first | "longest_gap_ms" => gap}
      assert assess(c, id, %{data | "samples" => [changed, second]}) == status
    end

    silent = %{first | "events" => 0, "reports" => 0, "longest_gap_ms" => 350}
    assert assess(c, id, %{data | "samples" => [silent, second]}) == "failed"
  end

  test "incomplete, failed and interrupted checks survive sealing and later file changes", ctx do
    c = freeze(ctx)
    id = "coordinator_usb"
    failed = put_in(record(c, id), ["observations", "exclusive"], "failed")
    retain(c, id, failed)
    interrupted = %{record(c, "sleepy_interview") | "outcome" => "interrupted"}
    retain(c, "sleepy_interview", interrupted)

    missing =
      update_in(record(c, "installed_firmware"), ["observations"], &Map.delete(&1, "released"))

    retain(c, "installed_firmware", missing)
    assert {0, %{"step" => "review_required", "id" => ^id}} = next(c)
    assert {0, %{"index_sha256" => index}} = seal(c)
    assert {1, review} = review(c, index)
    assert status(review, id) == "failed"
    assert status(review, "sleepy_interview") == "interrupted"
    assert status(review, "installed_firmware") == "incomplete"
    File.write!(file(c, id), C.encode(record(c, id)))
    File.rm!(file(c, "installed_firmware"))
    retain(c, "power_recovery", record(c, "power_recovery"))
    assert {1, changed} = review(c, index)
    assert status(changed, "sleepy_interview") == "interrupted"

    for changed_id <- [id, "installed_firmware", "power_recovery"] do
      assert status(changed, changed_id) == "changed"
    end

    C.write!(Path.join(c.paths.directory, "other.json"), "{}")
    assert {1, %{"error" => "invalid evidence"}} = review(c, index)
  end

  test "a simulation or another run cannot supply device records", ctx do
    c = freeze(ctx)
    row = record(c, "mains_interview")
    assert assess(c, "mains_interview", %{"scope" => "software only"}) == "changed"

    for key <- ["plan_sha256", "grant_sha256", "run_sha256"] do
      assert assess(c, "mains_interview", Map.put(row, key, C.digest("another"))) == "changed"
    end

    retain(c, "mains_interview", row)
    duplicate = %{record(c, "sleepy_interview") | "source_sha256" => row["source_sha256"]}
    retain(c, "sleepy_interview", duplicate)
    assert {1, _} = seal(c)
    refute File.exists?(c.paths.index)
  end

  test "only the selected conditional checks are needed for a complete set", ctx do
    inv = update_in(ctx.inventory, ["grants"], &Map.drop(&1, ~w(channel_migration key_rotation)))
    c = freeze(%{ctx | inventory: inv})

    for id <- Map.keys(inv["grants"]) do
      retain(c, id, record(c, id))
    end

    assert {0, %{"index_sha256" => pin}} = seal(c)
    assert {0, result} = review(c, pin)
    assert status(result, "cross_chip_restore") == "recorded"
    assert status(result, "channel_migration") == "not_run"
    assert status(result, "key_rotation") == "not_run"
    assert result["physical_acceptance"] == "not_assessed"
  end

  defp freeze(%{paths: p, inventory: inventory}) do
    C.write!(p.input, C.encode(inventory))
    assert {0, %{"plan_sha256" => pin}} = CLI.command(["plan", p.input, p.plan])
    Map.put(Plan.load!(p.plan, pin), :paths, p)
  end

  defp next(c), do: CLI.command(["next", c.paths.plan, c.pin, c.paths.directory])
  defp seal(c), do: CLI.command(["seal", c.paths.plan, c.pin, c.paths.directory, c.paths.index])

  defp review(c, pin),
    do: CLI.command(["review", c.paths.plan, c.pin, c.paths.directory, c.paths.index, pin])

  defp file(c, id), do: Path.join(c.paths.directory, id <> ".json")
  defp retain(c, id, data), do: C.write!(file(c, id), C.encode(data))
  defp row(c, id), do: Enum.find(c.plan["cases"], &(&1["id"] == id))
  defp status(report, id), do: Enum.find(report["cases"], &(&1["id"] == id))["status"]
  defp assess(c, id, data), do: elem(Record.assess(c, row(c, id), data), 0)

  defp record(c, id) do
    %{
      "version" => 1,
      "scope" => "device_observation",
      "id" => id,
      "plan_sha256" => c.pin,
      "run_sha256" => c.inventory["run_sha256"],
      "cohort_sha256" => C.digest(C.encode(c.inventory["cohort"])),
      "grant_sha256" => c.inventory["grants"][id],
      "source_sha256" => C.digest("receipt " <> id),
      "outcome" => "completed",
      "observations" => Map.new(row(c, id)["observations"], &{&1, "observed"}),
      "witness" => witness(c, id),
      "samples" => if(id == "reporting_soak", do: samples(c), else: [])
    }
  end

  defp witness(c, id) when id in ["usb_recovery", "power_recovery"] do
    %{
      "id" => id,
      "run_sha256" => c.inventory["run_sha256"],
      "source_sha256" => C.digest("witness " <> id),
      "before_ms" => 1,
      "stimulus_ms" => 2,
      "recovered_ms" => 3
    }
  end

  defp witness(_, _), do: nil

  defp samples(c) do
    for role <- ["mains", "sleepy"] do
      %{
        "role" => role,
        "cohort_sha256" => C.digest(role),
        "plan_sha256" => c.pin,
        "events" => 4,
        "reports" => 4,
        "unrelated" => 0,
        "repeated" => 0,
        "outside" => 0,
        "rejected" => 0,
        "dropped" => 0,
        "framing_faults" => 0,
        "longest_gap_ms" => 100
      }
    end
  end
end
