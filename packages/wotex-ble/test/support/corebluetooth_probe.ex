defmodule Wotex.BLE.CoreBluetoothProbe do
  @moduledoc false

  alias Wotex.{BLE, JSON}
  alias Wotex.BLE.{CoreBluetooth, Error, UUID}
  alias Wotex.BLE.CoreBluetooth.{Characteristic, Peer}

  @common ~w(case inventory_sha256 identifier generation timeout_ms pairing
             executable executable_sha256 guardian guardian_sha256)
  @target ~w(service characteristic baseline_sha256)
  @stream ~w(notifications owner_exit sleep revoked adapter_loss)
  @command ~w(command_ready command_blocked)
  @accepted %{write_mode: :without_response, evidence: :native_queue_accepted}
  @max_generation 0xFFFF_FFFF_FFFF_FFFF

  @spec run_file(term(), term()) :: {:ok, map()} | {:error, atom()}
  def run_file(path, pin) do
    with true <- is_binary(path) and Path.type(path) == :absolute,
         {:ok, %{type: :regular, size: size}} when size in 1..8192 <- File.lstat(path),
         {:ok, bytes} when is_binary(bytes) and byte_size(bytes) == size <-
           File.open(path, [:read, :binary], &IO.binread(&1, 8193)) do
      run(bytes, pin)
    else
      _ -> {:error, :fixture_unavailable}
    end
  end

  # Execute one preregistered case. The independent operator owns the
  # privacy, power, readiness and peer stimuli, and checks native cleanup.
  @spec run(binary(), binary()) :: {:ok, map()} | {:error, atom()}
  def run(bytes, pin) do
    with true <- is_binary(bytes) and byte_size(bytes) in 1..8192 and digest(bytes) === pin,
         {:ok, plan} <- JSON.decode(bytes, max_bytes: 8192),
         true <- valid?(plan),
         {:ok, peer} <- Peer.new(plan["identifier"]),
         {:ok, observation} <- observe(plan, peer) do
      {:ok, %{case: plan["case"], plan_sha256: pin, observation: observation}}
    else
      {:error, reason} when is_atom(reason) -> {:error, reason}
      _ -> {:error, :invalid_plan}
    end
  end

  defp valid?(%{"case" => name} = plan) do
    fields = fields(name)

    is_list(fields) and Enum.sort(Map.keys(plan)) == Enum.sort(@common ++ fields) and
      plan["generation"] in 1..@max_generation and plan["timeout_ms"] in 1..60_000 and
      plan["pairing"] == "system" and pin?(plan["inventory_sha256"]) and
      pin?(plan["executable_sha256"]) and pin?(plan["guardian_sha256"]) and
      valid_target?(name, plan)
  end

  defp valid?(_), do: false

  defp fields("denied"), do: []
  defp fields("reopen"), do: ["replacement_generation" | @target]
  defp fields(name) when name in @command, do: ["payload_base64" | @target]
  defp fields(name) when name in @stream, do: ["update_sha256" | @target]
  defp fields(_), do: nil

  defp valid_target?("denied", _), do: true

  defp valid_target?(name, plan) do
    pin?(plan["baseline_sha256"]) and uuid?(plan["service"]) and
      uuid?(plan["characteristic"]) and valid_stimulus?(name, plan)
  end

  defp valid_stimulus?("reopen", plan) do
    plan["replacement_generation"] in 1..@max_generation and
      plan["replacement_generation"] != plan["generation"]
  end

  defp valid_stimulus?(name, plan) when name in @command do
    with encoded when is_binary(encoded) <- plan["payload_base64"],
         {:ok, payload} when byte_size(payload) in 1..512 <- Base.decode64(encoded) do
      Base.encode64(payload) == encoded
    else
      _ -> false
    end
  end

  defp valid_stimulus?(_, plan), do: pin?(plan["update_sha256"])

  defp pin?(v),
    do: is_binary(v) and byte_size(v) == 64 and match?({:ok, _}, Base.decode16(v, case: :lower))

  defp uuid?(v), do: is_binary(v) and match?({:ok, _}, UUID.normalize(v))
  defp digest(bytes), do: :crypto.hash(:sha256, bytes) |> Base.encode16(case: :lower)

  defp observe(plan, peer) do
    caller = self()
    {owner, ref} = spawn_monitor(fn -> hold(caller) end)

    opts = [
      client: CoreBluetooth,
      peer: peer,
      generation: plan["generation"],
      owner: owner,
      permission: :require_authorized,
      pairing: :system,
      timeout: plan["timeout_ms"],
      executable: plan["executable"],
      executable_sha256: plan["executable_sha256"],
      guardian: plan["guardian"],
      guardian_sha256: plan["guardian_sha256"]
    ]

    try do
      execute(plan, opts)
    after
      Process.exit(owner, :kill)

      receive do
        {:DOWN, ^ref, :process, ^owner, _} -> :ok
      end
    end
  end

  defp hold(caller) do
    ref = Process.monitor(caller)

    receive do
      {:DOWN, ^ref, :process, ^caller, _} -> :ok
    end
  end

  defp execute(%{"case" => "denied"}, opts) do
    case BLE.connect(opts) do
      {:error, %Error{code: :not_authorized, details: details}} when map_size(details) == 0 ->
        {:ok, :denied}

      {:ok, session} ->
        close(session, {:error, :unexpected_authorization})

      _ ->
        {:error, :denial_unconfirmed}
    end
  end

  defp execute(%{"case" => "reopen"} = plan, opts) do
    with {:ok, old} <- session(opts, plan, fn _, _, address -> {:ok, address} end) do
      replacement = Keyword.replace!(opts, :generation, plan["replacement_generation"])

      session(replacement, plan, fn current, _, _ ->
        case BLE.read(current, old) do
          {:error, %Error{code: :stale_discovery}} -> {:ok, :old_route_fenced}
          _ -> {:error, :route_not_fenced}
        end
      end)
    end
  end

  defp execute(plan, opts) do
    session(opts, plan, fn current, route, address ->
      if plan["case"] in @command do
        command(current, address, plan)
      else
        stream(current, route, address, plan, opts[:owner])
      end
    end)
  end

  defp session(opts, plan, action) do
    case BLE.connect(opts) do
      {:ok, session} ->
        result =
          try do
            baseline(session, plan, opts[:generation], action)
          catch
            _, _ -> {:error, :observation_interrupted}
          end

        close(session, result)

      _ ->
        {:error, :open_failed}
    end
  end

  defp baseline(session, plan, generation, action) do
    with {:ok, %{connected: true, services_resolved: true}} <- BLE.health_check(session),
         {:ok, %{characteristics: routes, generation: ^generation}} <- BLE.discover(session),
         {:ok, service} <- UUID.normalize(plan["service"]),
         {:ok, uuid} <- UUID.normalize(plan["characteristic"]),
         [route] <- Enum.filter(routes, &(&1.service == service and &1.characteristic == uuid)),
         {:ok, address} <- Characteristic.address(route),
         {:ok, bytes} <- BLE.read(session, address),
         true <- digest(bytes) == plan["baseline_sha256"] do
      action.(session, route, address)
    else
      _ -> {:error, :baseline_failed}
    end
  end

  defp command(session, address, plan) do
    payload = Base.decode64!(plan["payload_base64"])
    result = BLE.write(session, address, payload, write_mode: :without_response)

    case {plan["case"], result} do
      {"command_ready", {:ok, @accepted}} ->
        {:ok, :queue_accepted}

      {"command_blocked", {:error, %Error{code: :timeout, effect: :none, details: details}}}
      when map_size(details) == 0 ->
        {:retired, :expired_unsent}

      {_, {:error, %Error{effect: :unknown}}} ->
        {:error, :unknown_effect}

      {_, {:ok, _}} ->
        {:error, :unexpected_acceptance}

      _ ->
        {:error, :readiness_unconfirmed}
    end
  end

  defp stream(session, route, address, plan, owner) do
    request = %{address: address, mode: :notify, max_queue_length: 64}

    with {:ok, stream} <- BLE.subscribe(session, request),
         :ok <- update(stream.reference, Map.from_struct(route), plan) do
      retire(plan["case"], session, stream, owner, plan["timeout_ms"])
    else
      _ -> {:error, :notification_failed}
    end
  end

  defp update(ref, route, plan) do
    receive do
      {:wotex_ble, ^ref,
       {:ok, bytes,
        %{
          source: :corebluetooth_value_update,
          requested_mode: :notify,
          effective_mode: :notify,
          characteristic: ^route
        }}} ->
        if digest(bytes) == plan["update_sha256"], do: :ok, else: :error

      {:wotex_ble, ^ref, _} ->
        :error
    after
      plan["timeout_ms"] -> :error
    end
  end

  defp retire("notifications", session, stream, _, _) do
    with :ok <- BLE.unsubscribe(session, stream),
         {:ok, %{connected: true}} <- BLE.health_check(session) do
      {:ok, :unsubscribed}
    else
      _ -> {:error, :retirement_failed}
    end
  end

  defp retire(name, _, stream, owner, timeout) do
    if name == "owner_exit" do
      Process.exit(owner, :kill)
    else
      IO.binwrite(:stdio, ["Ready for the independently controlled ", name, " stimulus\n"])
    end

    expected = if name == "revoked", do: :not_authorized, else: :disconnected
    terminal(stream.reference, expected, System.monotonic_time(:millisecond) + timeout, 64)
  end

  defp terminal(ref, expected, deadline, remaining) do
    timeout = max(0, deadline - System.monotonic_time(:millisecond))

    receive do
      {:wotex_ble, ^ref, {:error, %Error{code: ^expected, details: details}}}
      when map_size(details) == 0 ->
        if System.monotonic_time(:millisecond) < deadline,
          do: {:retired, expected},
          else: {:error, :terminal_missing}

      {:wotex_ble, ^ref, {:ok, _, _}} when remaining > 0 ->
        terminal(ref, expected, deadline, remaining - 1)

      {:wotex_ble, ^ref, _} ->
        {:error, :terminal_mismatch}
    after
      timeout -> {:error, :terminal_missing}
    end
  end

  defp close(session, result) do
    case {result, BLE.disconnect(session)} do
      {{:retired, observation}, {:error, %Error{code: :disconnected}}} -> {:ok, observation}
      {{:retired, _}, _} -> {:error, :retirement_failed}
      {result, :ok} -> result
      {{:error, _} = failure, _} -> failure
      _ -> {:error, :cleanup_unconfirmed}
    end
  end
end
