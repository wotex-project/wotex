defmodule Wotex.Zigbee.TestContinuityStore do
  @moduledoc false

  @behaviour Wotex.Zigbee.Continuity.Store

  alias Wotex.Zigbee.Continuity.Backup

  @peer <<0x80::64>>

  @spec initial(Wotex.Zigbee.Continuity.Profile.t()) :: map()
  def initial(profile) do
    peer = %{link: make_ref(), network_in: 3, link_in: 22, link_out: 71}
    inventory = %{network: make_ref(), network_out: 4_000, peers: %{@peer => peer}}

    %{
      profile: profile,
      generation: 0,
      resident: inventory,
      watermark: inventory,
      published: nil,
      last: nil,
      grants: %{},
      active: nil,
      history: [],
      faults: %{},
      stage: nil
    }
  end

  @spec authorize(pid(), atom()) :: reference()
  def authorize(pid, operation) do
    grant = make_ref()
    Agent.update(pid, &put_in(&1, [:grants, grant], operation))
    grant
  end

  @spec fault(pid(), atom(), function() | nil) :: :ok
  def fault(pid, phase, action) do
    Agent.update(pid, &put_in(&1, [:faults, phase], action))
  end

  @spec history(pid()) :: [tuple()]
  def history(pid), do: Agent.get(pid, &Enum.reverse(&1.history))

  @impl Wotex.Zigbee.Continuity.Store
  def reserve(pid, permission, intent) do
    result =
      Agent.get_and_update(pid, fn state ->
        {operation, grants} = Map.pop(state.grants, permission)
        state = %{state | grants: grants}

        cond do
          intent.operation != operation -> {:denied, state}
          state.active != nil -> {:busy, state}
          true -> {{:ok, intent.attempt, intent.deadline_ms}, %{state | active: intent.attempt}}
        end
      end)

    step(pid, :reserve, intent, result)
  end

  @impl Wotex.Zigbee.Continuity.Store
  def prepare(pid, intent) do
    result =
      Agent.get_and_update(pid, fn state ->
        if state.active == intent.attempt and state.profile === intent.source do
          {backup, snapshot, staged} = plan(state, intent)

          prepared = %{
            attempt: intent.attempt,
            source: state.profile,
            target: intent.target,
            isolation: :exclusive,
            joining: :closed,
            security: :install_code_only,
            procedure: :qualified_atomic,
            generation: state.generation,
            backup: backup,
            watermark: state.watermark,
            snapshot: snapshot,
            staged: staged
          }

          {{:ok, prepared}, %{state | stage: prepared}}
        else
          {{:error, "private-canary"}, state}
        end
      end)

    step(pid, :prepare, intent, result)
  end

  defp plan(state, %{operation: :backup}) do
    next = state.generation + 1
    {:ok, image} = Backup.new(state.profile, next, <<next::256>>)
    {image, state.resident, state.resident}
  end

  defp plan(%{published: {backup, snapshot}}, %{operation: :restore}) do
    peers =
      Map.new(snapshot.peers, fn {ieee, peer} ->
        {ieee, %{peer | link_out: peer.link_out + 5}}
      end)

    next = %{snapshot | network_out: snapshot.network_out + 7, peers: peers}
    {backup, snapshot, next}
  end

  defp plan(state, %{operation: :restore}), do: {nil, nil, state.resident}

  defp plan(_, %{operation: :rekey_and_reenroll}),
    do: {nil, nil, %{network: make_ref(), network_out: 0, peers: %{}}}

  @impl Wotex.Zigbee.Continuity.Store
  def commit(pid, intent) do
    result =
      Agent.get_and_update(pid, fn state ->
        stage = state.stage

        if state.active == intent.attempt and state.generation == stage.generation and
             state.watermark === stage.watermark and now() < intent.deadline_ms do
          {:ok, persist(state, intent, stage)}
        else
          {{:error, "private-canary"}, state}
        end
      end)

    step(pid, :commit, intent, result)
  end

  defp persist(state, intent, stage) do
    {status, published} =
      case intent.operation do
        :backup -> {:published, {stage.backup, stage.snapshot}}
        :restore -> {:consumed, nil}
        :rekey_and_reenroll -> {:retired, nil}
      end

    %{
      state
      | generation: state.generation + 1,
        profile: intent.target,
        resident: stage.staged,
        watermark: stage.staged,
        published: published,
        last: {intent.attempt, status, stage.backup},
        stage: nil
    }
  end

  @impl Wotex.Zigbee.Continuity.Store
  def read_back(pid, intent) do
    state = Agent.get(pid, & &1)
    {attempt, status, backup} = state.last

    observation = %{
      attempt: attempt,
      status: status,
      backup: backup,
      target: state.profile,
      isolation: :exclusive,
      joining: :closed,
      security: :install_code_only,
      generation: state.generation,
      resident: state.resident,
      watermark: state.watermark
    }

    step(pid, :read_back, intent, {:ok, observation})
  end

  @impl Wotex.Zigbee.Continuity.Store
  def release(pid, attempt) do
    Agent.update(pid, fn state ->
      if state.active == attempt, do: %{state | active: nil, stage: nil}, else: state
    end)

    step(pid, :release, %{attempt: attempt}, :ok)
  end

  defp step(pid, phase, intent, result) do
    fault =
      Agent.get_and_update(pid, fn state ->
        entry = {phase, intent.attempt, Map.get(intent, :deadline_ms)}
        {state.faults[phase], %{state | history: [entry | state.history]}}
      end)

    if is_nil(fault), do: result, else: fault.(intent, result)
  end

  defp now, do: System.monotonic_time(:millisecond)
end
