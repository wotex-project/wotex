Code.require_file("../test/support/device_inventory.exs", __DIR__)
Code.require_file("../test/wotex/zigbee/serial_pty_test.exs", __DIR__)
Code.require_file("device/reader.exs", __DIR__)

defmodule Wotex.Zigbee.DeviceReaderTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.Zigbee
  alias Wotex.Zigbee.Check.Device.{Plan, Reader}
  alias Wotex.Zigbee.Check.Qualification.Contract, as: C
  alias Wotex.Zigbee.{SerialPtyTest, TestDeviceInventory}

  @moduletag :tmp_dir
  @moduletag :device_reader
  @fields ~w(remote_endpoint profile_id cluster attribute_id type manufacturer duration_ms timeout_ms)a

  for {role, index} <- [mains: 0, sleepy: 1] do
    test "read-only #{role} measurement on a private UART without automatic release", %{
      tmp_dir: tmp
    } do
      paths = TestDeviceInventory.private(tmp)
      inventory = TestDeviceInventory.inventory()
      sample = Enum.at(inventory["samples"], unquote(index))
      plan = Map.new(@fields, &{&1, sample[Atom.to_string(&1)]})

      read = fn handle, profile, request, ^plan, signal ->
        {:ok, binding} = Reader.binding_digest(profile, request)
        assert {:error, :invalid_binding} = Reader.binding_digest(%{}, request)
        assert {:error, :invalid_binding} = Reader.binding_digest(profile, %{})
        {:ok, installation} = Zigbee.Reporting.installation_digest()
        inv = put_in(inventory, ["bindings", sample["role"]], binding)
        inv = put_in(inv, ["cohort", "installation"], installation)
        pin = freeze(paths.plan, inv)
        :ok = reject_changes(paths, pin, unquote(role), handle, profile, request, inv)

        result = Reader.observe(paths.plan, pin, unquote(role), handle, profile, request, signal)
        assert {:ok, %{"plan_sha256" => ^pin}} = result
        assert {:ok, _} = Zigbee.firmware(handle)
        result
      end

      assert {:ok, counters} = SerialPtyTest.exercise_reader(plan, read)
      assert counters["role"] == sample["role"]
      assert counters["reports"] == 4 and counters["events"] == 10
      assert counters["repeated"] == 1 and counters["unrelated"] == 3
      assert counters["outside"] == 2 and counters["rejected"] == 0
      assert C.pin?(counters["cohort_sha256"])
      assert C.pin?(counters.selector_sha256)
      refute Map.has_key?(counters, "within_limits")
    end
  end

  defp freeze(file, inventory) do
    bytes = C.encode(Plan.build!(inventory))
    C.write!(file, bytes)
    C.digest(bytes)
  end

  defp reject_changes(paths, pin, role, owner, profile, request, inventory) do
    path = paths.plan
    bad_image = put_in(inventory, ["cohort", "firmware"], C.digest("changed"))
    drift = put_in(inventory, ["cohort", "installation"], C.digest("different driver"))
    unselected = update_in(inventory, ["grants"], &Map.delete(&1, "reporting_soak"))
    other = if role == :mains, do: :sleepy, else: :mains

    for {file, expected, target, binding} <- [
          {path, pin, other, profile},
          {path, C.digest("other"), role, profile},
          {path, pin, role, %{profile | channel: 16}},
          {path <> "-drift", freeze(path <> "-drift", drift), role, profile},
          {path <> "-image", freeze(path <> "-image", bad_image), role, profile},
          {path <> "-grant", freeze(path <> "-grant", unselected), role, profile}
        ] do
      assert {:error, :invalid_plan} =
               Reader.observe(file, expected, target, owner, binding, request)
    end

    :ok
  end
end
