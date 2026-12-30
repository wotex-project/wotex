defmodule Wotex.Zigbee.Check.Device.Plan do
  @moduledoc false

  alias Wotex.Zigbee.Check.Qualification.Contract, as: C

  @inventory ~w(version run_sha256 inventory_sha256 cohort bindings grants samples)
  @cohort ~w(host installation adapter coordinator firmware protocol network policy isolation mains sleepy)
  @roles ~w(mains sleepy)
  @witness ~w(usb_recovery power_recovery)
  @external ~w(isolated_backup_restore cross_chip_restore channel_migration key_rotation)
  @sources ~w(../device_evidence.exs ../qualification/contract.exs ../../test/support/reporting.exs
              plan.exs samples.exs reader.exs record.exs review.exs cli.exs)

  @spec build!(map()) :: map()
  def build!(inventory) do
    fields!(inventory, @inventory)
    %{"version" => 1, "samples" => [a, b], "grants" => grants} = inventory
    true = C.pin?(inventory["run_sha256"]) and C.pin?(inventory["inventory_sha256"])
    pins!(inventory["cohort"], @cohort)
    pins!(inventory["bindings"], @roles)
    C.device_sample!(a, "mains")
    C.device_sample!(b, "sleepy")
    checklist = C.physical()
    grants!(grants, Enum.map(checklist, & &1["id"]))

    %{
      "version" => 1,
      "scope" => "device_review",
      "inventory" => inventory,
      "reader_sha256" => reader_digest(),
      "cases" => Enum.map(checklist, &row(&1, grants))
    }
  end

  @spec load!(Path.t(), binary()) :: map()
  def load!(path, pin) do
    C.private!(Path.dirname(path))
    bytes = C.read!(path)
    ^pin = C.digest(bytes)
    plan = C.decode(bytes)
    ^plan = build!(plan["inventory"])
    ^bytes = C.encode(plan)
    %{plan: plan, pin: pin, inventory: plan["inventory"]}
  end

  @spec fields!(map(), [binary()]) :: :ok
  def fields!(map, keys) do
    true = Enum.sort(Map.keys(map)) == Enum.sort(keys)
    :ok
  end

  defp pins!(map, keys) do
    fields!(map, keys)
    true = Enum.all?(Map.values(map), &C.pin?/1)
  end

  defp grants!(grants, ids) do
    true = is_map(grants) and map_size(grants) > 0
    true = Enum.all?(grants, fn {id, pin} -> id in ids and C.pin?(pin) end)
    true = map_size(grants) == length(Enum.uniq(Map.values(grants)))

    if Map.has_key?(grants, "cross_chip_restore") do
      true = Map.has_key?(grants, "isolated_backup_restore")
    end
  end

  defp row(%{"id" => id, "requirement" => requirement}, grants) do
    %{
      "id" => id,
      "requirement" => requirement,
      "selected" => Map.has_key?(grants, id),
      "step" => step(id),
      "observations" => observations(id) ++ ["released"]
    }
  end

  defp step(id) when id in @witness, do: "witness_required"
  defp step(id) when id in @external, do: "import"
  defp step(_), do: "collect"

  defp observations("coordinator_usb"), do: ~w(identity exclusive permission_refused reopened)
  defp observations("installed_firmware"), do: ~w(version image drift_refused reset_fenced)

  defp observations(id) when id in ["mains_interview", "sleepy_interview"],
    do:
      ~w(isolated identity descriptor standard_attribute opaque_attribute source_match configuration_error)

  defp observations("reporting_soak"), do: ~w(isolated mains_window sleepy_window)

  defp observations(id) when id in @witness,
    do: ~w(pending_lost stale_refused reopened fresh_interview no_administration)

  defp observations(id) when id in ["isolated_backup_restore", "cross_chip_restore"],
    do: ~w(isolated original_offline identity counters one_time_import peer_traffic)

  defp observations("channel_migration"),
    do: ~w(isolated authorized_manager pacing channel peer_traffic)

  defp observations("key_rotation"),
    do: ~w(isolated pacing sequence counters router_activation sleepy_activation)

  defp reader_digest do
    @sources
    |> Enum.map(fn name ->
      bytes = C.read!(Path.expand(name, __DIR__))
      [name, 0, C.digest(bytes)]
    end)
    |> C.digest()
  end
end
