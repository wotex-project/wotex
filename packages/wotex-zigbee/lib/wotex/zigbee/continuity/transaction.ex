defmodule Wotex.Zigbee.Continuity.Transaction do
  @moduledoc false

  alias Wotex.Zigbee.Continuity
  alias Wotex.Zigbee.Continuity.{Backup, Ledger, Store}

  @max_generation 0x7FFFFFFFFFFFFFFF
  @last_before_commit @max_generation - 1

  @doc false
  @spec run(Store.t(), Store.intent(), reference()) :: Continuity.receipt()
  def run(store, intent, permission) do
    {outcome, issue, backup, release} =
      if ready?(store.adapter) and timely?(intent) do
        result = reserve(store, intent, permission)
        cleanup = invoke(store, :release, [intent.attempt])
        {outcome, issue, backup} = result
        {outcome, issue, backup, if(cleanup == :ok, do: :confirmed, else: :unconfirmed)}
      else
        {:refused, if(timely?(intent), do: :credentials, else: :timeout), nil, :not_started}
      end

    %{operation: intent.operation, outcome: outcome, issue: issue, release: release, backup: backup}
  end

  defp ready?(module) do
    Code.ensure_loaded?(module) and
      Enum.all?(Store.behaviour_info(:callbacks), fn {name, arity} ->
        function_exported?(module, name, arity)
      end)
  end

  defp reserve(store, %{attempt: attempt} = intent, permission) do
    case invoke(store, :reserve, [permission, intent]) do
      {:ok, ^attempt, expires} when is_integer(expires) and expires <= @max_generation ->
        prepare(store, %{intent | deadline_ms: min(intent.deadline_ms, expires)})

      :denied ->
        {:refused, :credential_denied, nil}

      :busy ->
        {:refused, :isolation_unconfirmed, nil}

      _ ->
        {:refused, :credentials, nil}
    end
  end

  defp prepare(store, intent) do
    with :ok <- check_time(intent),
         {:ok, prepared} <- stage(store, intent),
         :ok <- check_time(intent),
         :ok <- validate(intent, prepared),
         :ok <- check_time(intent) do
      commit(store, intent, prepared)
    else
      issue -> {:refused, issue, nil}
    end
  end

  defp stage(store, intent) do
    case invoke(store, :prepare, [intent]) do
      {:ok, _} = data -> data
      _ -> :continuity_unconfirmed
    end
  end

  defp validate(%{attempt: attempt} = intent, %{attempt: attempt} = prepared)
       when map_size(prepared) == 12 do
    with :ok <- isolated(intent, prepared),
         :ok <- current_backup(intent, prepared) do
      check_counters(intent.operation, prepared)
    end
  end

  defp validate(_, _), do: :continuity_unconfirmed

  defp isolated(intent, %{
         source: source,
         target: target,
         isolation: :exclusive,
         joining: :closed,
         security: security,
         procedure: procedure
       }) do
    cond do
      source !== intent.source or target !== intent.target -> :network_mismatch
      security != :install_code_only -> :security_mismatch
      procedure != :qualified_atomic -> :unsupported_profile
      true -> :ok
    end
  end

  defp isolated(_, _), do: :isolation_unconfirmed

  defp current_backup(intent, %{generation: generation, backup: backup})
       when generation in 0..@last_before_commit do
    case intent.operation do
      :backup ->
        if generation < @last_before_commit and Backup.valid?(backup) and
             backup.source === intent.source and
             backup.generation == generation + 1,
           do: :ok,
           else: :stale_backup

      :restore ->
        if backup === intent.backup and backup.generation == generation,
          do: :ok,
          else: :stale_backup

      :rekey_and_reenroll ->
        if is_nil(backup), do: :ok, else: :continuity_unconfirmed
    end
  end

  defp current_backup(_, _), do: :stale_backup

  defp check_counters(operation, %{watermark: prior, snapshot: image, staged: next}),
    do: Ledger.check(operation, prior, image, next)

  defp check_counters(_, _), do: :continuity_unconfirmed

  # Once commit is entered even a timeout or callback fault may mean that
  # the intended change took effect. Do not retry or report a safe refusal.
  defp commit(store, intent, prepared) do
    with :ok <- invoke(store, :commit, [intent]),
         :ok <- check_time(intent),
         {:ok, observation} <- invoke(store, :read_back, [intent]),
         :ok <- check_time(intent),
         true <- observation === expected(intent, prepared),
         :ok <- check_time(intent) do
      confirmed(intent.operation, prepared.backup)
    else
      :timeout -> {:unconfirmed, :timeout, nil}
      _ -> {:unconfirmed, :continuity_unconfirmed, nil}
    end
  end

  defp expected(intent, prepared) do
    %{
      attempt: intent.attempt,
      target: intent.target,
      isolation: :exclusive,
      joining: :closed,
      security: :install_code_only,
      generation: prepared.generation + 1,
      backup: prepared.backup,
      status: status(intent.operation),
      resident: prepared.staged,
      watermark: prepared.staged
    }
  end

  defp status(:backup), do: :published
  defp status(:restore), do: :consumed
  defp status(:rekey_and_reenroll), do: :retired

  defp confirmed(:backup, backup), do: {:stored, nil, backup}
  defp confirmed(:restore, _), do: {:restored_offline, nil, nil}
  defp confirmed(:rekey_and_reenroll, _), do: {:reenrollment_required, nil, nil}

  defp timely?(intent), do: System.monotonic_time(:millisecond) < intent.deadline_ms
  defp check_time(intent), do: if(timely?(intent), do: :ok, else: :timeout)

  defp invoke(store, operation, args) do
    apply(store.adapter, operation, [store.handle | args])
  rescue
    _ -> :fault
  catch
    _, _ -> :fault
  end
end
