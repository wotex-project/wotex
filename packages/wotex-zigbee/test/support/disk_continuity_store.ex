defmodule Wotex.Zigbee.DiskContinuityStore do
  @moduledoc false

  @behaviour Wotex.Zigbee.Continuity.Store

  use GenServer, restart: :temporary

  alias Wotex.Zigbee.Continuity.Store
  alias Wotex.Zigbee.TestContinuityFiles, as: Files

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(options), do: GenServer.start_link(__MODULE__, options)

  @spec permit(pid(), pid(), atom(), struct(), struct(), struct() | nil) :: reference()
  def permit(pid, owner, operation, source, target, locator) do
    GenServer.call(pid, {:permit, owner, {operation, source, target, locator}})
  end

  @spec interrupt(pid(), atom()) :: :ok
  def interrupt(pid, point), do: GenServer.call(pid, {:interrupt, point})

  @spec release_claim!(map(), pid()) :: :ok
  def release_claim!(vault, previous) do
    false = Process.alive?(previous)
    true = File.read!(claim(vault)) == :erlang.term_to_binary(previous)
    File.rm!(claim(vault))
  end

  @impl Store
  def reserve(pid, grant, intent), do: request(pid, {:reserve, grant, intent}, intent)

  @impl Store
  def prepare(pid, intent), do: request(pid, {:prepare, intent}, intent)

  @impl Store
  def commit(pid, intent), do: request(pid, {:commit, intent}, intent)

  @impl Store
  def read_back(pid, intent), do: request(pid, {:read_back, intent}, intent)

  @impl Store
  def release(pid, attempt), do: GenServer.call(pid, {:release, attempt}, 1_000)

  @impl GenServer
  def init(options) do
    case File.write(claim(options.vault), :erlang.term_to_binary(self()), [:exclusive]) do
      :ok -> {:ok, Map.merge(options, %{grants: %{}, active: nil, interrupt: nil})}
      {:error, _} -> {:stop, {:shutdown, :claimed}}
    end
  end

  @impl GenServer
  def format_status(status), do: Map.new(status, fn {key, _} -> {key, :private} end)

  @impl GenServer
  def handle_call({:permit, owner, scope}, {admin, _}, %{admin: admin} = state) do
    grant = make_ref()
    {:reply, grant, put_in(state, [:grants, grant], {owner, scope})}
  end

  def handle_call({:interrupt, point}, {admin, _}, %{admin: admin} = state) do
    {:reply, :ok, %{state | interrupt: point}}
  end

  def handle_call({:reserve, grant, intent}, {owner, _}, state) do
    {permission, grants} = Map.pop(state.grants, grant)
    state = expire(%{state | grants: grants})
    scope = {intent.operation, intent.source, intent.target, intent.backup}

    cond do
      permission !== {owner, scope} or not current?(owner, intent) ->
        {:reply, :denied, state}

      state.active != nil ->
        {:reply, :busy, state}

      true ->
        monitor = Process.monitor(owner)

        timer =
          Process.send_after(self(), {:expire, intent.attempt}, max(0, intent.deadline_ms - now()))

        active = %{owner: owner, intent: intent, monitor: monitor, timer: timer, phase: :prepare}
        {:reply, {:ok, intent.attempt, intent.deadline_ms}, %{state | active: active}}
    end
  end

  def handle_call(
        {:release, attempt},
        {owner, _},
        %{active: %{owner: owner, intent: %{attempt: attempt}}} = state
      ),
      do: {:reply, :ok, clear(state)}

  def handle_call({:release, _}, _, state), do: {:reply, :ok, state}

  def handle_call(
        {phase, intent},
        {owner, _},
        %{active: %{owner: owner, intent: intent, phase: phase}} = state
      ) do
    true = current?(owner, intent)
    execute(phase, state, intent)
  rescue
    _ -> {:reply, {:error, :refused}, clear(state)}
  end

  def handle_call(_, _, state), do: {:reply, {:error, :refused}, state}

  @impl GenServer
  def handle_info({:DOWN, ref, :process, _, _}, %{active: %{monitor: ref}} = state),
    do: {:noreply, clear(state)}

  def handle_info({:expire, attempt}, %{active: %{intent: %{attempt: attempt}}} = state),
    do: {:noreply, clear(state)}

  def handle_info(_, state), do: {:noreply, state}

  defp execute(:prepare, state, intent) do
    vault = state.vault
    previous = Files.current!(vault)
    true = previous.profile === intent.source and intent.target in state.profiles
    true = previous.watermark === previous.resident
    generation = previous.generation + 1
    {status, locator, image, next} = changes(state, intent, previous)
    stage = Files.stage!(vault, generation, intent.target, status, next, locator)
    refs = references([previous.watermark, image, next])

    active =
      Map.merge(state.active, %{
        phase: :commit,
        previous: previous,
        stage: stage,
        refs: refs,
        image: image
      })

    prepared =
      Map.merge(observation(intent), %{
        source: intent.source,
        procedure: :qualified_atomic,
        generation: previous.generation,
        backup: locator,
        watermark: view(previous.watermark, refs),
        snapshot: view(image, refs),
        staged: view(next, refs)
      })

    {:reply, {:ok, prepared}, %{state | active: active}}
  end

  defp execute(:commit, %{active: active, vault: vault} = state, intent) do
    true = Files.current!(vault) === active.previous
    :ok = Files.verify!(vault, active.stage)

    if active.image do
      true = Files.image!(vault, active.stage.expected.backup) === active.image
    end

    crash(state, :before_publication)
    true = current?(active.owner, intent)

    :ok =
      Files.publish!(vault, active.stage, fn ->
        crash(state, :after_fence)
        true = current?(active.owner, intent)
        :ok
      end)

    crash(state, :after_publication)
    {:reply, :ok, %{state | active: %{active | phase: :read_back}}}
  end

  defp execute(:read_back, %{active: active} = state, intent) do
    row = Files.current!(state.vault)
    true = row === active.stage.expected

    fresh =
      Map.merge(observation(intent), %{
        generation: row.generation,
        status: row.status,
        backup: row.backup,
        resident: view(row.resident, active.refs),
        watermark: view(row.watermark, active.refs)
      })

    {:reply, {:ok, fresh}, %{state | active: %{active | phase: :release}}}
  end

  defp changes(state, %{operation: :backup}, previous) do
    locator =
      Files.snapshot!(state.vault, previous.profile, previous.generation + 1, previous.resident)

    {:published, locator, previous.resident, previous.resident}
  end

  defp changes(state, %{operation: :restore, backup: locator}, previous) do
    true = previous.status == :published and previous.backup === locator
    image = Files.image!(state.vault, locator)
    true = image === previous.watermark and image === previous.resident

    # These are explicit test allocations for two synthetic peers. No
    # restart increment is derived from real counters or firmware.
    true = state.transmit.network > image.network_out and state.transmit.network < 0xFFFFFFFF
    true = map_size(state.transmit.links) == map_size(image.peers)

    peers =
      Map.new(image.peers, fn {id, peer} ->
        next = Map.fetch!(state.transmit.links, id)
        true = next > peer.link_out and next < 0xFFFFFFFF
        {id, %{peer | link_out: next}}
      end)

    next = %{image | network_out: state.transmit.network, peers: peers}
    {:consumed, locator, image, next}
  end

  defp changes(_, %{operation: :rekey_and_reenroll}, _) do
    {:retired, nil, nil, %{network: Files.opaque(), network_out: 0, peers: %{}}}
  end

  defp observation(intent) do
    %{
      attempt: intent.attempt,
      target: intent.target,
      isolation: :exclusive,
      joining: :closed,
      security: :install_code_only
    }
  end

  defp references(ledgers) do
    ledgers
    |> Enum.reject(&is_nil/1)
    |> Enum.flat_map(fn ledger ->
      [ledger.network | Enum.map(ledger.peers, fn {_, peer} -> peer.link end)]
    end)
    |> Map.new(&{&1, make_ref()})
  end

  defp view(nil, _), do: nil

  defp view(ledger, refs) do
    peers =
      Map.new(ledger.peers, fn {id, peer} ->
        {id, %{peer | link: Map.fetch!(refs, peer.link)}}
      end)

    %{ledger | network: Map.fetch!(refs, ledger.network), peers: peers}
  end

  defp clear(%{active: active} = state) do
    Process.cancel_timer(active.timer)
    Process.demonitor(active.monitor, [:flush])
    %{state | active: nil}
  end

  defp expire(%{active: nil} = state), do: state

  defp expire(%{active: active} = state) do
    if current?(active.owner, active.intent), do: state, else: clear(state)
  end

  defp crash(%{interrupt: point}, point), do: Process.exit(self(), :kill)
  defp crash(_, _), do: :ok
  defp claim(vault), do: Path.join(vault.root, "claim")
  defp current?(owner, intent), do: now() < intent.deadline_ms and Process.alive?(owner)
  defp now, do: System.monotonic_time(:millisecond)
  defp request(pid, call, intent), do: GenServer.call(pid, call, max(1, intent.deadline_ms - now()))
end
