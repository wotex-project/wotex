defmodule InstalledLifecycleTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.Implementation.{Admission, Error, Lifecycle, Policy}

  setup_all do
    deployment = InstalledRuntime.deployment()

    {:ok,
     host: InstalledRuntime.install(deployment),
     next: InstalledRuntime.install(deployment, "consumer.next")}
  end

  test "a rejected candidate cannot retire the old route or replay completed messages", %{
    host: host,
    next: next
  } do
    route = ready(host, 1)
    plan = InstalledRuntime.plan(next, 2)
    {:ok, admitted} = Lifecycle.new(plan)
    {:ok, denied} = Policy.new(Map.put(next.inputs.policy.value, "security_status", "denied"))

    assert {:error, %Error{code: :security_denied} = error} =
             Admission.revalidate(plan.admission, %{next.inputs | policy: denied})

    rejected = step(%{plan: plan, lifecycle: admitted}, :revalidation_failed, error.code)
    assert rejected.lifecycle.state == :rejected
    assert rejected.lifecycle.cleanup_outcome == nil
    assert {:error, :instance_not_ready} = switch(route, rejected, next.inputs)

    candidate = starting(next, 3)
    assert {:error, :instance_not_ready} = switch(route, candidate, next.inputs)
    assert {:error, %Error{code: :invalid_input}} = decode(candidate, "probe", "[1,]")
    failed = step(candidate, :failure, :startup_failed, :pending)
    assert {:error, :instance_not_ready} = switch(route, failed, next.inputs)
    assert retire(failed).lifecycle.state == :stopped

    assert {:ok, result} = dispatch(route, "only", "1.2300")
    assert result.instance_key == route.plan.instance_key
    assert result.request_id == "only"
    assert result.descriptor_sha256 == host.descriptor.sha256
    assert retire(step(route, :drain)).lifecycle.state == :stopped
  end

  test "the consumer switches once between messages while an old worker is in flight", %{
    host: host,
    next: next
  } do
    old = ready(host, 3)
    candidate = ready(next, 4)
    refute candidate.supervisor == old.supervisor
    {pending, worker} = paused_call(old, "old")

    {:ok, denied} = Policy.new(Map.put(next.inputs.policy.value, "security_status", "denied"))

    assert {:error, :security_denied} =
             switch(old, candidate, %{next.inputs | policy: denied})

    assert {:error, :stale_generation} = switch(candidate, old, host.inputs)
    assert {:ok, draining, route} = switch(old, candidate, next.inputs)
    assert {:error, :instance_draining} = dispatch(draining, "late", "1.2300")

    assert {:error, %Error{code: :stale_generation}} =
             Lifecycle.transition(route.lifecycle, event(draining, :drain))

    assert {:ok, fresh} = dispatch(route, "new", "2.50")
    assert fresh.request_id == "new"
    assert fresh.instance_key == route.plan.instance_key
    assert fresh.descriptor_sha256 == next.descriptor.sha256
    assert fresh.value == %{"type" => "decimal", "coefficient" => "25", "exponent" => -1}
    assert [^worker] = Task.Supervisor.children(draining.supervisor)

    send(worker, {:current, old.host.inputs})
    assert {:ok, previous} = Task.await(pending)
    assert previous.request_id == "old"
    assert previous.instance_key == old.plan.instance_key
    assert previous.descriptor_sha256 == host.descriptor.sha256
    refute Process.alive?(worker)
    assert retire(draining).lifecycle.state == :stopped
    assert Process.alive?(route.supervisor)
    assert retire(step(route, :drain)).lifecycle.state == :stopped
  end

  @tag capture_log: true
  test "losing the invoking process retires its exact task without a hidden restart", %{host: host} do
    route = ready(host, 5)
    parent = self()

    {owner, owner_ref} =
      spawn_monitor(fn ->
        caller = self()

        dispatch(route, "lost", "1", fn ->
          if self() != caller do
            send(parent, {:worker, caller, self()})

            receive do
              :release -> :ok
            end
          end

          host.inputs
        end)
      end)

    assert_receive {:worker, ^owner, worker}, 1_000
    worker_ref = Process.monitor(worker)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^owner_ref, :process, ^owner, :killed}, 1_000
    failed = step(route, :owner_lost, :owner_lost, :pending)
    assert_receive {:DOWN, ^worker_ref, :process, ^worker, :killed}, 1_000
    stopped = retire(failed)

    assert {:error, %Error{code: :invalid_transition}} =
             Lifecycle.transition(stopped.lifecycle, event(stopped, :start))

    restarted = ready(host, 6)

    assert {:error, %Error{code: :stale_generation}} =
             Lifecycle.transition(restarted.lifecycle, event(stopped, :drain))

    assert retire(step(restarted, :drain)).lifecycle.state == :stopped
  end

  @tag capture_log: true
  test "a consumer stops after two explicit restarts and never reuses a failed generation", %{
    host: host
  } do
    pool = start_supervised!({DynamicSupervisor, strategy: :one_for_one, max_children: 1})
    first = Map.put(ready(host, 7, pool), :restarts_left, 2)
    stopped = lose_supervisor(first)

    assert {:error, :stale_generation} = reopen(stopped, 7)
    assert {:ok, %{restarts_left: 1} = second} = reopen(stopped, 8)
    refute first.supervisor == second.supervisor

    previous = lose_supervisor(second)
    assert {:error, :stale_generation} = reopen(previous, 7)
    assert {:ok, %{restarts_left: 0} = last} = reopen(previous, 9)
    refute last.supervisor in [first.supervisor, second.supervisor]

    exhausted = lose_supervisor(last)
    assert {:error, :budget_exhausted} = reopen(exhausted, 10)
    assert {:error, :budget_exhausted} = reopen(exhausted, 11)
    assert DynamicSupervisor.which_children(pool) == []
  end

  test "revocation closes new work while an admitted worker checks current policy", %{host: host} do
    route = ready(host, 10)
    {pending, worker} = paused_call(route)
    monitor = Process.monitor(worker)
    {:ok, policy} = Policy.new(Map.put(host.inputs.policy.value, "security_status", "denied"))
    draining = step(route, :revoke, :security_denied)
    assert {:error, :instance_draining} = dispatch(draining, "later", "2")
    assert [^worker] = Task.Supervisor.children(route.supervisor)

    send(worker, {:current, %{host.inputs | policy: policy}})
    assert {:error, %Error{code: :security_denied}} = Task.await(pending)
    assert_receive {:DOWN, ^monitor, :process, ^worker, :normal}, 1_000
    assert {:error, :instance_draining} = dispatch(draining, "after", "3")
    assert retire(draining).lifecycle.state == :stopped
  end

  # This example's restart budget belongs to the consumer. It counts only
  # attempts after confirmed cleanup. Runtime never schedules a restart.
  defp reopen(%{lifecycle: %{state: :stopped}} = previous, generation) do
    cond do
      generation <= previous.plan.instance_key.generation ->
        {:error, :stale_generation}

      previous.restarts_left == 0 ->
        {:error, :budget_exhausted}

      true ->
        candidate = ready(previous.host, generation, previous.pool)

        assert {:error, %Error{code: :stale_generation}} =
                 Lifecycle.transition(candidate.lifecycle, event(previous, :drain))

        {:ok, Map.put(candidate, :restarts_left, previous.restarts_left - 1)}
    end
  end

  defp lose_supervisor(route) do
    {pending, worker} = paused_call(route)
    supervisor = route.supervisor
    supervisor_ref = Process.monitor(supervisor)
    worker_ref = Process.monitor(worker)
    Process.exit(supervisor, :kill)
    assert_receive {:DOWN, ^supervisor_ref, :process, ^supervisor, :killed}, 1_000
    assert_receive {:DOWN, ^worker_ref, :process, ^worker, :killed}, 1_000
    assert {:error, %Error{code: :codec_unavailable}} = Task.await(pending)
    # The monitor and supervisor may observe the death in either order.
    # Retire any remaining child entry only after both DOWN messages.
    assert DynamicSupervisor.terminate_child(route.pool, supervisor) in [:ok, {:error, :not_found}]
    assert DynamicSupervisor.which_children(route.pool) == []
    failed = step(route, :owner_lost, :owner_lost, :pending)
    step(failed, :cleanup_confirmed, nil, :confirmed_local)
  end

  defp paused_call(route, id \\ "held") do
    parent = self()
    token = make_ref()

    pending =
      Task.async(fn ->
        caller = self()

        dispatch(route, id, "1.2300", fn ->
          if self() == caller do
            route.host.inputs
          else
            send(parent, {token, self()})

            receive do
              {:current, inputs} -> inputs
            end
          end
        end)
      end)

    assert_receive {^token, worker}, 1_000
    assert [^worker] = Task.Supervisor.children(route.supervisor)
    {pending, worker}
  end

  defp starting(host, generation, pool \\ nil) do
    plan = InstalledRuntime.plan(host, generation)
    {:ok, lifecycle} = Lifecycle.new(plan)
    :ok = Admission.revalidate(plan.admission, host.inputs)
    instance = step(%{host: host, plan: plan, lifecycle: lifecycle}, :start)

    spec =
      Supervisor.child_spec({Task.Supervisor, max_children: 1},
        id: plan.instance_key,
        restart: :temporary
      )

    if pool do
      {:ok, supervisor} = DynamicSupervisor.start_child(pool, spec)
      assert [{:undefined, ^supervisor, :supervisor, _}] = DynamicSupervisor.which_children(pool)
      Map.merge(instance, %{pool: pool, supervisor: supervisor})
    else
      Map.put(instance, :supervisor, start_supervised!(spec))
    end
  end

  defp ready(host, generation, pool \\ nil) do
    instance = starting(host, generation, pool)
    assert {:ok, result} = decode(instance, "probe", "1.2300")
    assert result.value == %{"type" => "decimal", "coefficient" => "123", "exponent" => -2}
    assert {:error, %Error{code: :invalid_input}} = decode(instance, "refusal", "[1,]")
    step(instance, :ready)
  end

  # This test process owns the serialized route. Existing calls keep their snapshot.
  defp switch(old, candidate, current) do
    with {:ok, draining, ready} <-
           Lifecycle.replace(
             {old.lifecycle, old.plan},
             {candidate.lifecycle, candidate.plan},
             current
           ),
         true <- Process.alive?(candidate.supervisor) do
      {:ok, %{old | lifecycle: draining}, %{candidate | lifecycle: ready}}
    else
      {:error, %Error{code: code}} -> {:error, code}
      false -> {:error, :instance_not_ready}
    end
  end

  defp dispatch(instance, id, input, current \\ nil)

  defp dispatch(%{lifecycle: %{state: :ready}} = instance, id, input, current),
    do: decode(instance, id, input, current)

  defp dispatch(%{lifecycle: %{state: :draining}}, _, _, _), do: {:error, :instance_draining}

  defp decode(instance, id, input, current \\ nil) do
    InstalledRuntime.decode(
      instance.host,
      instance.plan,
      instance.supervisor,
      id,
      input,
      current || fn -> instance.host.inputs end
    )
  end

  defp retire(instance) do
    supervisor = instance.supervisor
    assert Task.Supervisor.children(supervisor) == []
    monitor = Process.monitor(supervisor)
    :ok = stop_supervised(instance.plan.instance_key)
    assert_receive {:DOWN, ^monitor, :process, ^supervisor, :shutdown}, 1_000
    step(instance, :cleanup_confirmed, nil, :confirmed_local)
  end

  defp step(instance, type, reason \\ nil, outcome \\ nil) do
    event = %{event(instance, type) | reason: reason, cleanup_outcome: outcome}
    {:ok, lifecycle} = Lifecycle.transition(instance.lifecycle, event)
    %{instance | lifecycle: lifecycle}
  end

  defp event(instance, type) do
    %{instance_key: instance.plan.instance_key, type: type, reason: nil, cleanup_outcome: nil}
  end
end
