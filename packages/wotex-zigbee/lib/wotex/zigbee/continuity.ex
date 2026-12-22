defmodule Wotex.Zigbee.Continuity do
  @moduledoc """
  Backs up a coordinator, or moves its network to a new one.

  The coordinator must be offline: first close every connection to it. You also need an
  implementation of `Wotex.Zigbee.Continuity.Store`. This package has none, because the normal
  serial commands cannot do this safely.

  Run each operation in its own supervised process. No function starts a radio, resets a
  coordinator or opens a network.

  ## Results

  | Outcome | What to do |
  | --- | --- |
  | An error, before the store was called | Nothing changed. Correct the request |
  | `:refused` | Nothing was written |
  | `:unconfirmed` | It may have been written. Do not repeat it and do not start either device |
  | `:stored` | The backup was written and read back |
  | `:restored_offline` | The new coordinator has the network and is still offline. This backup cannot be used again |
  | `:reenrollment_required` | There is a new network with a new key and no devices. Let every device join again |

  Look at the outcome, the issue and the release. If the release failed, the lock can still be
  there, also after a good result.

  With `:unconfirmed`, keep both devices offline and find out what happened. Two coordinators
  with the same network at the same time break its security.

  No result starts a coordinator. Do that separately.

  The operation has one time limit of 1 to 60,000 ms for all steps. The store can make it
  shorter, and must also stop by itself when time is up.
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
