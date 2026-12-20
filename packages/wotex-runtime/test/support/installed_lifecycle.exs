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
    parent = self()
    token = make_ref()

    pending =
      Task.async(fn ->
        caller = self()

        inputs = fn ->
          if self() != caller do
            send(parent, {token, self()})

            receive do
              {^token, :continue} -> :ok
            end
          end

          old.host.inputs
        end

        dispatch(old, "old", "1.2300", inputs)
      end)

    assert_receive {^token, worker}, 1_000
    assert [^worker] = Task.Supervisor.children(old.supervisor)

    {:ok, denied} = Policy.new(Map.put(next.inputs.policy.value, "security_status", "denied"))

    assert {:error, %Error{code: :security_denied}} =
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

    send(worker, {token, :continue})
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

  defp starting(host, generation) do
    plan = InstalledRuntime.plan(host, generation)
    {:ok, lifecycle} = Lifecycle.new(plan)
    :ok = Admission.revalidate(plan.admission, host.inputs)
    instance = step(%{host: host, plan: plan, lifecycle: lifecycle}, :start)

    spec =
      Supervisor.child_spec({Task.Supervisor, max_children: 1},
        id: plan.instance_key,
        restart: :temporary
      )

    Map.put(instance, :supervisor, start_supervised!(spec))
  end

  defp ready(host, generation) do
    instance = starting(host, generation)
    assert {:ok, result} = decode(instance, "probe", "1.2300")
    assert result.value == %{"type" => "decimal", "coefficient" => "123", "exponent" => -2}
    assert {:error, %Error{code: :invalid_input}} = decode(instance, "refusal", "[1,]")
    step(instance, :ready)
  end

  # This test process owns the serialized route. Existing calls keep their snapshot.
  defp switch(
         %{lifecycle: %{state: :ready}} = old,
         %{lifecycle: %{state: :ready}} = candidate,
         current
       ) do
    previous = old.plan.instance_key
    proposed = candidate.plan.instance_key

    cond do
      proposed.generation <= previous.generation ->
        {:error, :stale_generation}

      %{proposed | generation: previous.generation} != previous ->
        {:error, :invalid_instance}

      not Process.alive?(candidate.supervisor) ->
        {:error, :instance_not_ready}

      true ->
        with :ok <- Admission.revalidate(candidate.plan.admission, current) do
          {:ok, step(old, :drain), candidate}
        end
    end
  end

  defp switch(_, _, _), do: {:error, :instance_not_ready}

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
