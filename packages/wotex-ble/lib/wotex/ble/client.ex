defmodule Wotex.BLE.Client do
  @moduledoc """
  Connects this package to a Bluetooth stack.

  The package has one for BlueZ (Linux) and one for CoreBluetooth (macOS). Implement this for another stack, or for your tests.

  Finish within the time that you get. Return a `Wotex.BLE.Error` without passwords or long texts from the device. Do not
  repeat a write yourself: the first one may have worked.
  """

  @doc "Opens a client handle using explicit configuration. No simulator fallback is allowed."
  @callback connect(keyword()) :: {:ok, term()} | {:error, term()}

  @doc "Executes a validated operation within a finite timeout, preserving protocol errors."
  @callback request(term(), map(), pos_integer()) :: {:ok, term()} | {:error, term()}

  @doc "Releases only resources owned by this handle; must be idempotent."
  @callback disconnect(term()) :: :ok | {:error, term()}
end
