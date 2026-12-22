defmodule Wotex.BLE.CoreBluetooth do
  @moduledoc """
  Connects to a Bluetooth device on macOS.

  First build the two programs with `mix wotex.ble.corebluetooth.build`.

  | Option | Meaning |
  | --- | --- |
  | `peer` | The device, as a `Wotex.BLE.CoreBluetooth.Peer`. Required |
  | `generation` | A new number above zero for each connection. Required |
  | `pairing` | Must be `:system`: macOS asks the user. Required |
  | `executable`, `executable_sha256` | The program and its SHA-256. Required |
  | `guardian`, `guardian_sha256` | The program that guards it. Required |
  | `permission` | `:require_authorized` (default), or `:request` to let macOS ask the user |
  | `timeout` | From 1 to 60,000 ms. Default 5,000 |
  | `owner` | The process that the connection belongs to. Default: the caller |

  There can be 16 subscriptions, with 64 waiting values together. It does not scan or connect again by itself. If you cancel a
  subscription while a request is busy, the connection can close.

  After a write without response, you only know that macOS has it, not that the device received it.
  """
  @behaviour Wotex.BLE.Client
  alias Wotex.BLE.CoreBluetooth.Connection
  alias Wotex.BLE.Error

  @impl Wotex.BLE.Client
  defdelegate connect(options), to: Connection

  @impl Wotex.BLE.Client
  defdelegate request(handle, message, timeout), to: Connection

  @impl Wotex.BLE.Client
  defdelegate disconnect(handle), to: Connection

  @doc "Starts and links one explicitly owned connection after bounded startup."
  @spec start_link(term()) :: {:ok, pid()} | {:error, Error.t()}
  defdelegate start_link(options), to: Connection

  @doc "Returns the opaque handle of a live explicitly started connection."
  @spec session(term()) :: {:ok, Connection.t()} | {:error, Error.t()}
  defdelegate session(pid), to: Connection

  @doc "Returns the current complete generation-scoped discovery snapshot."
  @spec discover(term(), term()) :: {:ok, map()} | {:error, Error.t()}
  defdelegate discover(handle, timeout), to: Connection

  @doc "Checks the live native owner without reconnecting."
  @spec health_check(term(), term()) :: {:ok, map()} | {:error, Error.t()}
  defdelegate health_check(handle, timeout), to: Connection

  @doc "Starts an explicitly selected, bounded receiver-owned native stream."
  @spec subscribe(term(), term(), term()) :: {:ok, Wotex.BLE.Subscription.t()} | {:error, Error.t()}
  defdelegate subscribe(handle, request, timeout), to: Connection

  @doc "Fences delivery and joins native retirement for a same-session stream."
  @spec unsubscribe(term(), term()) :: :ok | {:error, Error.t()}
  defdelegate unsubscribe(handle, subscription), to: Connection
end
