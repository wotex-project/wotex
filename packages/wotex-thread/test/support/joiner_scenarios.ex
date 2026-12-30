defmodule Wotex.Thread.JoinerScenarios do
  @moduledoc false

  import ExUnit.Assertions

  alias Wotex.Thread

  alias Wotex.Thread.{
    Error,
    JoinerAdmission,
    JoinerConfig,
    JoinerIdentity,
    JoinerNetwork,
    SoftwareNetwork,
    State
  }

  @spec run(map(), map(), Thread.Dataset.t()) :: pos_integer()
  def run(context, vector, dataset) do
    network = JoinerNetwork.prepare(context.root)
    {:ok, identity} = JoinerIdentity.new(identity(vector["identity"]))

    scenario = %{
      network: network,
      deadline: context.started + 240_000,
      vector: vector,
      identity: identity,
      config: config(identity, "WTEST123"),
      dataset: dataset
    }

    with_node(scenario, :leader, :create_new, fn leader ->
      assert {:ok, %State{role: :leader}} =
               Thread.form_network(leader.session, dataset, budget(scenario, 30_000))

      assert {:ok, %{state: :active}} =
               Thread.commissioner_start(leader.session, timeout: budget(scenario, 10_000))

      try do
        run_control(Map.put(scenario, :leader, leader), vector["control"])
        budget(scenario)
      after
        assert {:ok, %{state: :disabled}} = Thread.commissioner_stop(leader.session, timeout: 2_000)
        await_sample(leader, %{"admissions" => 0}, 2_000)
      end
    end)
  end

  defp identity("eui64"), do: %{eui64: <<0x18, 0xB4, 0x30, 0, 42::32>>}
  defp identity("discerner"), do: %{discerner: %{length: 12, value: 0xA42}}

  defp config(identity, key) do
    input = if identity.kind == :discerner, do: %{discerner: identity}, else: %{}
    {:ok, validated} = JoinerConfig.new(Map.put(input, :pskd, key))
    validated
  end

  defp run_control(s, fault) when fault in ["loss", "deadline"] do
    with_node(s, :joiner, :create_new, fn node ->
      disabled(s, node)
      grant(s, 60)
      attempt = blocked(s, node, if(fault == "deadline", do: 1_500, else: 60_000))
      if fault == "loss", do: send(node.owner, :exit)

      assert {:error, %Error{effect: :unknown, retryable: false, code: code}} =
               Task.await(attempt, budget(s, 5_000))

      if fault == "loss" do
        assert code in [:owner_down, :connection_closed]
      else
        assert code in [:timeout, :joiner_timeout]
      end

      assert JoinerNetwork.sample(node.path)["starts"] == 1
    end)

    assert {:ok, %State{role: :leader}} = Thread.inspect_state(s.leader.session, timeout: budget(s))
    remove(s)

    with_node(s, :joiner, :open_existing, fn node ->
      empty(s, node)

      subscribed(s, node, fn ref ->
        grant(s, 60)
        commission(s, node, ref)
      end)
    end)
  end

  defp run_control(s, control) do
    with_node(s, :joiner, :create_new, fn node ->
      subscribed(s, node, fn ref ->
        grant(s, if(control == "expire", do: 1, else: 60))
        before_success(s, node, control)
        empty(s, node)
        commission(s, node, ref)
      end)
    end)

    if control == "reopen" do
      with_node(s, :joiner, :open_existing, fn node ->
        assert matching_dataset?(s, node)

        assert {:error, %Error{code: :dataset_exists}} =
                 Thread.joiner_start(node.session, s.config, budget(s))

        assert matching_dataset?(s, node)
        await_sample(node, %{"starts" => 0, "active" => false}, budget(s))
      end)
    end
  end

  defp before_success(s, node, control) when control in ["invalid", "wrong", "reopen"] do
    assert {:error, %Error{code: :invalid_joiner_config, effect: :none}} =
             Thread.joiner_start(node.session, %{pskd: "bad"}, budget(s))

    await_sample(node, %{"starts" => 0}, budget(s))

    if control == "wrong" do
      wrong = config(s.identity, "WTEST124")

      assert {:error, %Error{code: :remote_error, details: %{status: 8}, effect: :unknown}} =
               Thread.joiner_start(node.session, wrong, budget(s, 60_000))

      empty(s, node)
      grant(s, 60)
    end
  end

  defp before_success(s, node, control) when control in ["remove", "expire"] do
    if control == "remove" do
      remove(s)
    else
      await_sample(s.leader, %{"admissions" => 0}, budget(s, 5_000))
    end

    assert {:error, %Error{code: :remote_error, details: %{status: status}, effect: :unknown}} =
             Thread.joiner_start(node.session, s.config, budget(s, 60_000))

    assert status in [8, 23]
    await_sample(s.leader, %{"admissions" => 0, "peers" => []}, budget(s))
    empty(s, node)
    grant(s, 60)
  end

  defp before_success(s, node, "stop") do
    attempt = blocked(s, node, 60_000)

    assert {:error, %Error{code: :busy, effect: :none}} =
             Thread.joiner_start(node.session, s.config, budget(s))

    assert :ok = Thread.joiner_stop(node.session, timeout: budget(s))
    assert {:error, %Error{code: :cancelled, effect: :unknown}} = Task.await(attempt, budget(s))
    File.rm!(node.path <> ".hold")
    await_sample(node, %{"starts" => 1, "active" => false}, budget(s, 10_000))
    empty(s, node)
    remove(s)
    grant(s, 60)
  end

  defp blocked(s, node, cap) do
    File.write!(node.path <> ".hold", "", [:exclusive])
    attempt = Task.async(fn -> Thread.joiner_start(node.session, s.config, budget(s, cap)) end)
    await_sample(node, %{"active" => true, "starts" => 1}, budget(s, 1_000))
    attempt
  end

  defp grant(s, lifetime) do
    {:ok, admission} =
      JoinerAdmission.new(%{pskd: "WTEST123", identity: s.identity, lifetime: lifetime})

    assert {:ok, %{lifetime_s: ^lifetime}} =
             Thread.add_joiner(s.leader.session, admission, budget(s))

    await_sample(s.leader, %{"admissions" => 1}, budget(s))
  end

  defp remove(s) do
    assert :ok = Thread.remove_joiner(s.leader.session, s.identity, budget(s))
    await_sample(s.leader, %{"admissions" => 0}, budget(s))
  end

  defp disabled(s, node) do
    assert {:ok, %State{ipv6_enabled: true, role: :disabled, thread_enabled: false}} =
             Thread.set_enabled(node.session, %{ipv6: true, thread: false}, budget(s))
  end

  defp subscribed(s, node, fun) do
    disabled(s, node)

    assert {:ok, subscription} =
             Thread.subscribe(node.session, %{
               type: :state,
               max_queue_length: 64,
               timeout: budget(s)
             })

    ref = subscription.reference

    try do
      assert_receive {:wotex_thread, ^ref, {:ok, %State{role: :disabled}, %{changed_flags: 0}}},
                     budget(s)

      fun.(ref)
    after
      assert :ok = Thread.unsubscribe(node.session, subscription)
    end
  end

  defp empty(s, node) do
    assert {:ok, %State{thread_enabled: false, role: :disabled}} =
             Thread.inspect_state(node.session, timeout: budget(s))

    assert {:error, %Error{code: :dataset_not_found}} =
             Thread.get_dataset(node.session, :active, budget(s))

    await_sample(s.leader, %{"peers" => []}, budget(s))
  end

  defp commission(s, node, ref) do
    assert {:ok, %{joined: true}} = Thread.joiner_start(node.session, s.config, budget(s, 60_000))
    await_sample(node, %{"active" => false, "starts" => s.vector["starts"]}, budget(s))

    assert {:ok, %State{thread_enabled: false, role: :disabled}} =
             Thread.inspect_state(node.session, timeout: budget(s))

    attach = %{s | deadline: min(s.deadline, now() + 30_000)}

    assert {:ok, %State{thread_enabled: true}} =
             Thread.set_enabled(node.session, %{ipv6: true, thread: true}, budget(attach))

    assert_receive {:wotex_thread, ^ref, {:ok, %State{role: role}, %{changed_flags: flags}}}
                   when role in [:child, :router] and flags > 0,
                   budget(attach, 30_000)

    assert :ok =
             SoftwareNetwork.eventually(
               fn ->
                 with {:ok, %State{role: role, rloc16: id}}
                      when role in [:child, :router] and is_integer(id) <-
                        Thread.inspect_state(node.session, timeout: budget(attach)),
                      %{"peers" => peers} <- JoinerNetwork.sample(s.leader.path) do
                   id in peers and matching_dataset?(attach, node) and
                     matching_dataset?(attach, s.leader)
                 else
                   _ -> false
                 end
               end,
               budget(attach, 30_000)
             )
  end

  defp matching_dataset?(s, node) do
    case Thread.get_dataset(node.session, :active, budget(s)) do
      {:ok, value} -> Map.new(value.entries) == Map.new(s.dataset.entries)
      _ -> false
    end
  end

  defp await_sample(node, expected, timeout) do
    assert :ok =
             SoftwareNetwork.eventually(
               fn ->
                 Map.take(JoinerNetwork.sample(node.path), Map.keys(expected)) == expected
               end,
               timeout
             )
  end

  defp with_node(s, role, mode, fun) do
    owner =
      if role == :joiner and mode == :create_new and s.vector["control"] == "loss",
        do:
          spawn_link(fn ->
            receive do
              :exit -> :ok
            end
          end),
        else: self()

    try do
      options = JoinerNetwork.options(s.network, role, mode, owner)
      {:ok, session} = Thread.connect(Keyword.put(options, :timeout, budget(s, 10_000)))
      node = %{owner: owner, path: options[:executable], session: session}
      pids = SoftwareNetwork.native_pids(session)

      try do
        assert Enum.count(
                 pids,
                 &SoftwareNetwork.owned_process?(&1, System.fetch_env!("WOTEX_THREAD_RCP"))
               ) == 1

        fun.(node)
      after
        release(node, pids, options[:interface])
      end
    after
      if owner != self(), do: send(owner, :exit)
    end
  end

  defp release(node, pids, interface) do
    if Process.alive?(node.session.handle.pid) do
      if JoinerNetwork.sample(node.path)["active"] == true,
        do: Thread.joiner_stop(node.session, timeout: 2_000)

      result = Thread.disconnect(node.session)
      assert result == :ok or not Process.alive?(node.session.handle.pid)
    end

    assert :ok =
             SoftwareNetwork.eventually(
               fn ->
                 not Process.alive?(node.session.handle.pid) and
                   Enum.all?(pids, &(not File.exists?("/proc/#{&1}")))
               end,
               5_000
             )

    refute File.exists?("/sys/class/net/#{interface}")
  end

  defp budget(s, cap \\ 2_000) do
    remaining = s.deadline - now()
    if remaining <= 0, do: flunk("simulation deadline exceeded")
    min(cap, remaining)
  end

  defp now, do: System.monotonic_time(:millisecond)
end
