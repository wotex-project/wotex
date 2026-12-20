Code.require_file("../support/corebluetooth_probe.ex", __DIR__)

defmodule Wotex.BLE.CoreBluetoothDeviceTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.BLE.CoreBluetoothProbe

  @moduletag :hardware
  @moduletag timeout: 900_000

  test "an explicitly pinned Mac fixture executes the selected installed case" do
    assert :os.type() == {:unix, :darwin}

    path = System.get_env("WOTEX_BLE_COREBLUETOOTH_PLAN")
    pin = System.get_env("WOTEX_BLE_COREBLUETOOTH_SHA256")

    case CoreBluetoothProbe.run_file(path, pin) do
      {:ok, receipt} ->
        IO.binwrite(:stdio, ["CoreBluetooth observation ", Jason.encode!(receipt), "\n"])

      {:error, reason} ->
        flunk("CoreBluetooth case failed (#{reason})")
    end
  end
end
