defmodule Wotex.Zigbee.Reporting do
  @moduledoc false

  alias Wotex.Zigbee
  alias Wotex.Zigbee.Continuity.Profile
  alias Wotex.Zigbee.Freshness
  alias Wotex.Zigbee.Freshness.Policy
  alias Wotex.Zigbee.{Handle, Interview, Routes}

  @fields ~w(role inventory_sha256 duration_ms max_gap_ms minimum_reports poll_ms batch
             timeout_ms remote_endpoint profile_id cluster attribute_id type manufacturer)a
  @limit 1_000_000

  # The consumer owns the handle, the exclusive event drain and any external
  # stimulus. The optional start signal never receives an identity or a value.
  @spec observe(Handle.t(), Profile.t(), Interview.t(), map(), {pid(), reference()} | nil) ::
          {:ok, map()} | {:error, atom()}
  def observe(handle, profile, request, plan, ready \\ nil),
    do: collect_sample(handle, profile, request, plan, ready, nil)

  @spec observe_offsets(Handle.t(), Profile.t(), Interview.t(), map(), {pid(), reference()}) ::
          {:ok, map()} | {:error, atom()}
  def observe_offsets(handle, profile, request, plan, ready),
    do: collect_sample(handle, profile, request, plan, ready, [])

  defp collect_sample(handle, profile, request, plan, ready, offsets) do
    with {:ok, policy} <- validate(profile, request, plan, ready),
         {:ok, host} <- installation(),
         {:ok, identity} <- Zigbee.firmware(handle),
         :ok <- verify_network(handle, identity, profile, plan.timeout_ms),
         {:ok, interview} <- Zigbee.interview(handle, request, plan.timeout_ms),
         {:ok, routes} <- adopt(identity.owner_epoch, interview, plan),
         {:ok, table} <- Freshness.new(identity.owner_epoch, 1),
         start = now(),
         {:ok, armed} <- Freshness.arm(table, policy, start),
         :ok <- signal(ready),
         window = %{start: start, stop: start + plan.duration_ms, plan: plan, routes: routes},
         {:ok, sample} <- collect(handle, window, initial(armed, start, offsets)),
         {:ok, ^host} <- installation() do
      cohort = digest({host, profile, request, plan, fingerprint(interview)})
      {:ok, Map.put(sample, :cohort_sha256, cohort)}
    else
      {:ok, _} -> {:error, :installation_changed}
      {:error, reason} when is_atom(reason) -> {:error, reason}
      _ -> {:error, :interrupted}
    end
  end

  defp validate(profile, request, plan, ready) do
    with true <- valid_signal?(ready) and valid_plan?(plan),
         true <- Profile.valid?(profile) and valid_request?(request),
         true <- request.peer_ieee != profile.coordinator_ieee,
         {:ok, policy} <- policy(request, plan) do
      {:ok, policy}
    else
      _ -> {:error, :invalid_plan}
    end
  end

  defp valid_request?(%Interview{} = request) do
    Enum.all?(Map.keys(Interview.__struct__()), &Map.has_key?(request, &1)) and
      Interview.valid?(request)
  end

  defp valid_request?(_), do: false

  defp valid_plan?(plan) when is_map(plan) and map_size(plan) == length(@fields) do
    Enum.all?(@fields, &Map.has_key?(plan, &1)) and plan.role in [:mains, :sleepy] and
      match?(<<_::256>>, plan.inventory_sha256) and plan.duration_ms in 100..86_200_000 and
      plan.max_gap_ms in 1..plan.duration_ms and plan.minimum_reports in 1..@limit and
      plan.poll_ms in 1..1_000 and plan.poll_ms <= plan.duration_ms and
      plan.timeout_ms in 1..60_000 and plan.batch in 1..1_024 and plan.profile_id in 0..65_535
  end

  defp valid_plan?(_), do: false

  defp policy(request, plan) do
    Policy.report(
      peer_ieee: request.peer_ieee,
      remote_endpoint: plan.remote_endpoint,
      local_endpoint: request.source_endpoint,
      cluster: plan.cluster,
      attribute_id: plan.attribute_id,
      type: plan.type,
      manufacturer: plan.manufacturer,
      expected_interval_ms: plan.max_gap_ms
    )
  end

  defp verify_network(handle, identity, profile, timeout) do
    with true <- identity.sha256 === profile.firmware_sha256,
         true <- identity.device_id === profile.device_id and identity.version === profile.version,
         {:ok, snapshot} <- Zigbee.inspect_network(handle, timeout),
         true <- Profile.matches?(profile, identity, snapshot) do
      :ok
    else
      _ -> {:error, :unverified_network}
    end
  end

  defp adopt(epoch, interview, plan) do
    with {:ok, empty} <- Routes.new(epoch, 1),
         {:ok, routes} <- Routes.adopt(empty, interview, now(), 86_400_000),
         true <- Enum.any?(interview.steps, &server?(&1, plan)) do
      {:ok, routes}
    else
      _ -> {:error, :unverified_endpoint}
    end
  end

  defp server?(%{stage: {:simple, endpoint}, response: event}, plan) do
    descriptor = event.zdo.descriptor

    endpoint == plan.remote_endpoint and descriptor.profile == plan.profile_id and
      plan.cluster in descriptor.input_clusters
  end

  defp server?(_, _), do: false

  defp valid_signal?(nil), do: true
  defp valid_signal?({pid, ref}), do: is_pid(pid) and node(pid) == node() and is_reference(ref)
  defp valid_signal?(_), do: false

  defp signal(nil), do: :ok

  defp signal({pid, ref}) do
    send(pid, {:reporting_started, ref})
    :ok
  end

  defp initial(table, start, offsets) do
    %{
      offsets: offsets,
      table: table,
      last: start,
      sequence: nil,
      reports: 0,
      repeated: 0,
      rejected: 0,
      unrelated: 0,
      outside: 0,
      dropped: 0,
      framing_faults: 0,
      longest_gap_ms: 0,
      events: 0
    }
  end

  defp collect(handle, window, state) do
    before_drain = now()

    with {:ok, batch} <- Zigbee.drain_events(handle, window.plan.batch),
         true <- state.events + length(batch.events) <= @limit do
      at = now()
      sample = count_batch(batch, state, window, at)

      cond do
        at > window.stop + window.plan.timeout_ms ->
          {:error, :overrun}

        length(batch.events) == window.plan.batch ->
          collect(handle, window, sample)

        before_drain > window.stop ->
          finish(sample, window)

        true ->
          Process.sleep(min(window.plan.poll_ms, max(window.stop + 1 - at, 0)))
          collect(handle, window, sample)
      end
    else
      false -> {:error, :event_limit}
      _ -> {:error, :interrupted}
    end
  end

  defp count_batch(batch, state, window, at) do
    state = %{
      state
      | events: state.events + length(batch.events),
        dropped: state.dropped + batch.dropped,
        framing_faults: state.framing_faults + batch.framing_faults
    }

    Enum.reduce(batch.events, state, &track(&1, &2, window, at))
  end

  defp track(event, %{offsets: nil} = state, window, at), do: count(event, state, window, at)

  defp track(event, state, window, at) do
    updated = count(event, state, window, at)

    kind =
      Enum.find([:outside, :unrelated, :reports, :repeated, :rejected], &(updated[&1] > state[&1]))

    offset = event.received_at_ms - window.start
    if state.events > 128, do: raise("simulation event bound exceeded")
    %{updated | offsets: [[Atom.to_string(kind), offset] | state.offsets]}
  end

  defp count(%{received_at_ms: t}, state, window, _) when t <= window.start or t > window.stop,
    do: %{state | outside: state.outside + 1}

  defp count(%{kind: :af_incoming} = event, state, window, at) do
    case Freshness.observe(state.table, window.routes, event, at) do
      {:ok, %{matched: []} = obs} ->
        %{state | table: obs.table, unrelated: state.unrelated + 1}

      {:ok, %{matched: [%{receipt: %{disposition: :value}}]} = obs} when event.security_used ->
        accept(%{state | table: obs.table}, event.received_at_ms, obs.message.sequence)

      _ ->
        %{state | rejected: state.rejected + 1}
    end
  end

  defp count(_, state, _, _), do: %{state | unrelated: state.unrelated + 1}

  defp accept(%{sequence: sequence} = state, _, sequence),
    do: %{state | repeated: state.repeated + 1}

  defp accept(state, t, sequence) do
    %{
      state
      | sequence: sequence,
        last: t,
        longest_gap_ms: max(state.longest_gap_ms, t - state.last),
        reports: state.reports + 1
    }
  end

  defp finish(state, window) do
    gap = max(state.longest_gap_ms, window.stop - state.last)

    within_limits =
      state.reports >= window.plan.minimum_reports and gap <= window.plan.max_gap_ms and
        state.rejected == 0 and state.dropped == 0 and state.framing_faults == 0

    sample =
      state
      |> Map.drop([:table, :sequence, :last])
      |> Map.merge(%{longest_gap_ms: gap, within_limits: within_limits, role: window.plan.role})

    case state.offsets do
      nil -> {:ok, Map.delete(sample, :offsets)}
      offsets -> {:ok, Map.put(sample, :offsets, Enum.reverse(offsets))}
    end
  end

  # Exclude changing transaction IDs, timestamps and owner references.
  defp fingerprint(interview) do
    Enum.map(interview.steps, fn
      %{stage: {:basic, _} = stage, attributes: attributes} -> {stage, attributes.attributes}
      step -> {step.stage, step.response.zdo}
    end)
  end

  @spec installation_digest() :: {:ok, binary()} | {:error, :installation_unavailable}
  def installation_digest do
    with {:ok, digest} <- installation() do
      {:ok, Base.encode16(digest, case: :lower)}
    end
  end

  defp installation do
    driver = Application.app_dir(:circuits_uart, "priv/circuits_uart")

    versions =
      {System.version(), :erlang.system_info(:system_version), :os.type(), :os.version(),
       :erlang.system_info(:system_architecture)}

    modules =
      for app <- [:wotex_zigbee, :circuits_uart], module <- Application.spec(app, :modules) do
        {:module, ^module} = Code.ensure_loaded(module)
        file = Application.app_dir(app, "ebin/#{module}.beam")
        {module, module.module_info(:md5), :crypto.hash(:sha256, File.read!(file))}
      end

    runner = :crypto.hash(:sha256, File.read!(__ENV__.file))
    {:ok, digest({runner, versions, modules, :crypto.hash(:sha256, File.read!(driver))})}
  rescue
    _ -> {:error, :installation_unavailable}
  end

  defp digest(term), do: :crypto.hash(:sha256, :erlang.term_to_binary(term, [:deterministic]))
  defp now, do: System.monotonic_time(:millisecond)
end
