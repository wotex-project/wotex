defmodule Wotex.Modbus.Check.RegisterDriver do
  @moduledoc false

  @behaviour Wotex.Modbus.RegisterCodec.Driver

  alias Wotex.Modbus.Check.{RegisterAdmission, RegisterDeployment}
  alias Wotex.Modbus.RegisterCodec
  alias Wotex.Runtime.Implementation.Plan

  @stop ~s({"type":"stop","v":1}\n)

  @spec start!(map(), pid()) :: map()
  def start!(grant, owner) do
    observer = self()
    pid = spawn(fn -> idle(grant, owner, observer) end)

    receive do
      {:lease, ^pid, table} ->
        profile = %{
          pid: pid,
          artifact: grant.binding.artifact,
          enforcement: grant.binding.enforcement,
          codec_contract: RegisterCodec.contract()
        }

        %{
          profile: profile,
          table: table,
          owner: owner,
          plan: grant.plan.sha256,
          limits: grant.binding.limits
        }
    after
      1_000 -> raise "driver did not start"
    end
  end

  @impl RegisterCodec.Driver
  def profile(config), do: {:ok, config.profile}

  @impl RegisterCodec.Driver
  def open(host, owner, channel, plan, limits, config) do
    if self() == host and owner == config.owner and plan.sha256 == config.plan and
         limits == config.limits and is_reference(channel) and
         :ets.insert_new(config.table, {:claim, host, channel}) do
      send(config.profile.pid, {:claim, host, channel, plan})
      :ok
    else
      {:error, :enforcement_unavailable}
    end
  rescue
    ArgumentError -> {:error, :codec_unavailable}
  end

  @impl RegisterCodec.Driver
  def write(channel, data, config) when is_binary(data) and byte_size(data) in 2..131_072 do
    slot = if data == @stop, do: :stop, else: :request
    submit(config, channel, slot, data)
  end

  def write(_, _, _), do: {:error, :overloaded}

  @impl RegisterCodec.Driver
  def close(channel, cleanup_ms, config) when cleanup_ms in 1..1000 do
    submit(config, channel, :close, System.monotonic_time(:millisecond) + cleanup_ms)
  end

  defp submit(config, channel, kind, value) do
    cond do
      :ets.lookup(config.table, :claim) != [{:claim, self(), channel}] ->
        {:error, :codec_unavailable}

      :ets.member(config.table, :close) or not :ets.insert_new(config.table, {kind}) ->
        {:error, :overloaded}

      true ->
        send(config.profile.pid, {kind, channel, value})
        :ok
    end
  rescue
    ArgumentError -> {:error, :codec_unavailable}
  end

  # A single actor owns both the Port and the per-Host reservation table.
  # Its independent owner monitor exists before the Host can claim it.
  defp idle(grant, owner, observer) do
    Process.flag(:trap_exit, true)
    owner_ref = Process.monitor(owner)
    table = :ets.new(:installed_register, [:public, :set])
    send(observer, {:lease, self(), table})

    receive do
      {:claim, host, channel, plan} ->
        true = :ets.lookup(table, :claim) == [{:claim, host, channel}]

        state = %{
          host: host,
          host_ref: Process.monitor(host),
          owner: owner,
          owner_ref: owner_ref,
          observer: observer,
          table: table,
          channel: channel,
          stopping: false
        }

        claim(state, plan, grant)

      {:DOWN, ^owner_ref, :process, ^owner, _} ->
        :ok

      :discard ->
        :ok
    after
      5_000 -> :ok
    end
  end

  defp claim(state, plan, grant) do
    case acquire(state, plan, grant) do
      {:ok, port} ->
        serving(Map.merge(state, %{port: port, phase: :opening}))

      {:error, code} ->
        notify(state, {:failed, code})
        released(state, :confirmed_local)
    end
  end

  defp acquire(state, plan, grant) do
    with {:ok, observed} <- RegisterDeployment.verify(grant.approval.deployment.pin),
         :ok <- revalidate(grant, plan, observed),
         true <- Process.alive?(state.host) and Process.alive?(state.owner),
         false <- :ets.member(state.table, :close) do
      {:ok, RegisterDeployment.open!(grant.selection)}
    else
      {:error, :artifact_unverified} -> {:error, :artifact_unverified}
      _ -> {:error, :enforcement_unavailable}
    end
  rescue
    _ -> {:error, :startup_failed}
  end

  defp revalidate(grant, plan, observed) do
    binding = RegisterAdmission.observed(%{grant.approval | deployment: observed}, grant.selection)

    Plan.revalidate_native(plan, grant.current.(), %{
      instance_key: grant.plan.instance_key,
      plan_sha256: grant.plan.sha256,
      artifact: binding.artifact,
      entrypoint: binding.entrypoint,
      closure_sha256: observed.assembly["closure_sha256"],
      deployment_evidence_sha256: observed.evidence,
      enforcement: binding.enforcement
    })
  end

  defp serving(%{channel: channel, port: port} = state) do
    receive do
      {^port, {:data, data}} ->
        response(state, data)

      {^port, {:exit_status, status}} ->
        unless state.stopping, do: notify(state, :exited)
        released(state, outcome(status))

      {:EXIT, ^port, _} ->
        notify(state, :exited)
        released(state, :unconfirmed)

      {:request, ^channel, data} when state.phase == :ready ->
        dispatch(state, :pending, data)

      {:stop, ^channel, @stop} ->
        dispatch(%{state | stopping: true}, :closing, @stop)

      {:close, ^channel, until} ->
        finish(state, until)

      {:DOWN, ref, :process, pid, _} when ref == state.host_ref and pid == state.host ->
        finish(state, System.monotonic_time(:millisecond) + 1000)

      {:DOWN, ref, :process, pid, _} when ref == state.owner_ref and pid == state.owner ->
        retire_owner(state)

      _ ->
        serving(state)
    end
  end

  defp response(%{phase: :opening} = state, <<"O", child::32>>) when child > 1 do
    {:os_pid, guardian} = Port.info(state.port, :os_pid)
    send(state.observer, {:native, self(), guardian, child})
    notify(state, :opened)
    serving(%{state | phase: :ready})
  end

  defp response(%{phase: :pending} = state, line) when byte_size(line) in 2..131_072 do
    true = :ets.delete(state.table, :request)
    notify(state, {:stdout, line})
    serving(%{state | phase: :ready})
  end

  defp response(state, _) do
    notify(state, {:failed, :codec_unavailable})
    retire_owner(state)
  end

  defp dispatch(state, phase, data) do
    if command(state.port, data) do
      serving(%{state | phase: phase})
    else
      notify(state, {:failed, :overloaded})
      retire_owner(%{state | stopping: false})
    end
  end

  defp command(port, data) do
    Port.command(port, data, [:nosuspend])
  rescue
    ArgumentError -> false
  end

  # The owner may disappear before the Host asks for closure. Retire
  # independently and retain only the result for the one pending close.
  defp retire_owner(state) do
    outcome = cleanup(state, System.monotonic_time(:millisecond) + 1000)
    released(state, outcome)
  end

  defp released(%{channel: channel} = state, result) do
    receive do
      {:close, ^channel, until} -> confirm(state, result, until)
      {:DOWN, ref, :process, pid, _} when ref == state.host_ref and pid == state.host -> :ok
    after
      1_000 -> :ok
    end
  end

  defp finish(state, until), do: confirm(state, cleanup(state, until), until)

  defp cleanup(%{port: port} = state, until) do
    unless state.stopping, do: command(port, <<0>>)

    receive do
      {^port, {:exit_status, status}} -> outcome(status)
      {:EXIT, ^port, _} -> :unconfirmed
    after
      max(0, until - System.monotonic_time(:millisecond)) ->
        if Port.info(port), do: Port.close(port)
        :unconfirmed
    end
  end

  defp outcome(status) when status in [0, 64, 65], do: :confirmed_local
  defp outcome(_), do: :unconfirmed

  defp confirm(state, outcome, until) do
    result = if System.monotonic_time(:millisecond) < until, do: outcome, else: :unconfirmed
    notify(state, {:closed, result})
    send(state.observer, {:retired, self(), result})
    :ok
  end

  defp notify(state, message), do: send(state.host, {:wotex_modbus_codec, state.channel, message})
end
