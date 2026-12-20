defmodule Wotex.Zigbee.Continuity do
  @moduledoc """
  Explicit, offline backup, restore and recovery under consumer custody.

  Close all serial owners first. The consumer must provide a qualified
  `Wotex.Zigbee.Continuity.Store` and an opaque permission for the exact
  operation. None is built in. Ordinary TI ZNP NV commands do not implement
  this contract. No call opens a serial port, resets a coordinator, forms a
  network or enables joining. Run each transaction in a dedicated consumer
  custody process under its own supervision.

  Local refusal before invoking the adapter returns a typed error. After an
  attempted reservation, inspect the outcome, issue and release separately.
  `:refused` means no commit was dispatched. `:unconfirmed` means a commit
  may have taken effect. Never retry that outcome or assume an old device is
  safe to activate. Reconcile independently under isolation. A confirmed
  offline commit requires a matching independent readback. A failed cleanup
  remains visible even after that readback. No result authorizes activation.

  One 1–60,000 ms budget covers reservation, preparation, commit and readback.
  The store may shorten it. The adapter must independently enforce expiry
  and keep both devices isolated across process loss or delayed calls.
  """

  alias Wotex.Zigbee.Continuity.{Backup, Profile, Store, Transaction}
  alias Wotex.Zigbee.Error

  @type receipt :: %{
          operation: Store.operation(),
          outcome: :refused | :unconfirmed | :stored | :restored_offline | :reenrollment_required,
          issue: Error.kind() | nil,
          release: :confirmed | :unconfirmed | :not_started,
          backup: Backup.t() | nil
        }
  @type result :: {:ok, receipt()} | {:error, Error.t()}

  @doc """
  Publishes a quiesced, sealed snapshot after comparing its complete key and
  counter inventory with independent durable high-water records. Only a
  confirmed publication returns a public locator.
  """
  @spec backup(Store.t(), Profile.t(), reference(), 1..60_000) :: result()
  def backup(store, source, permission, timeout_ms) do
    execute(store, :backup, source, source, nil, permission, timeout_ms)
  end

  @doc """
  Imports an authenticated current snapshot on a fenced target. Only
  `:device_id` may differ between the source and target profiles. Both
  network and link transmit counters must strictly advance and no receive
  floor may regress. A successful import consumes this backup.
  """
  @spec restore(Store.t(), Backup.t(), Profile.t(), reference(), 1..60_000) :: result()
  def restore(store, backup, target, permission, timeout_ms) do
    if Backup.valid?(backup),
      do: execute(store, :restore, backup.source, target, backup, permission, timeout_ms),
      else: failure(:invalid_value, :restore)
  end

  @doc """
  Explicitly retires a lost network under a separate recovery permission.
  Requires a different extended PAN, a fresh key, an empty peer inventory
  and the same coordinator IEEE, build and security policy. No peer is
  re-enrolled here. The consumer must separately authorize each enrollment.
  """
  @spec rekey_and_reenroll(Store.t(), Profile.t(), Profile.t(), reference(), 1..60_000) :: result()
  def rekey_and_reenroll(store, source, target, permission, timeout_ms) do
    execute(store, :rekey_and_reenroll, source, target, nil, permission, timeout_ms)
  end

  defp execute(store, operation, source, target, backup, permission, timeout_ms) do
    cond do
      not Store.valid?(store) or not is_reference(permission) or timeout_ms not in 1..60_000 ->
        failure(:invalid_value, operation)

      not Profile.valid?(source) or not Profile.valid?(target) ->
        failure(:invalid_value, operation)

      not compatible?(operation, source, target) ->
        failure(:unsupported_profile, operation)

      true ->
        intent = %{
          operation: operation,
          attempt: make_ref(),
          source: source,
          target: target,
          backup: backup,
          deadline_ms: System.monotonic_time(:millisecond) + timeout_ms
        }

        {:ok, Transaction.run(store, intent, permission)}
    end
  end

  defp compatible?(:rekey_and_reenroll, source, target) do
    changed = [:device_id, :extended_pan_id, :pan_id, :channel, :network_key_sequence]

    source.extended_pan_id != target.extended_pan_id and
      Map.drop(source, changed) === Map.drop(target, changed)
  end

  defp compatible?(_, source, target), do: %{source | device_id: target.device_id} === target

  defp failure(kind, operation), do: {:error, %Error{kind: kind, operation: operation}}
end
