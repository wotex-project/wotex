defmodule InstalledStoreTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.{ConsumedThing, Context}
  alias Wotex.Runtime.Implementation.{Admission, Error, Lifecycle, Policy}

  @moduletag :tmp_dir

  setup %{tmp_dir: directory} do
    base = InstalledRuntime.deployment()

    digest =
      :crypto.hash(:sha256, [
        base["identity"],
        File.read!(Path.join(__DIR__, "../support/installed_store.exs"))
      ])

    deployment = %{base | "identity" => Base.encode16(digest, case: :lower)}
    host = InstalledRuntime.store(deployment)
    path = Path.join(directory, "readings")
    File.write!(path, "local.store.1\n23")
    {:ok, host: host, path: path, deployment: deployment}
  end

  test "only an admitted owner of the expected format may serve a Property", %{
    host: host,
    path: path,
    deployment: deployment
  } do
    refused = prepare(host, path, 1)
    {:ok, denied} = Policy.new(Map.put(host.inputs.policy.value, "grants", []))
    check_refusal(refused, %{host.inputs | policy: denied}, :permission_denied)
    refute File.exists?(path <> ".lock")

    old = prepare(host, path, 2)
    assert :ok = open(old, host.inputs)
    ready = step(old, :ready)
    assert {:ok, result} = read(ready, host.inputs)
    assert result.payload == 23 and result.request_id == "read.2"
    refute inspect(result) =~ "consumer-only-canary"
    assert {:error, error} = read(ready, %{host.inputs | policy: denied})
    refute inspect(error) =~ "consumer-only-canary"

    # A separate consumer instance cannot take over the same store.
    conflict = prepare(host, path, 1, "other")
    check_refusal(conflict, host.inputs, :cleanup_unconfirmed)
    assert {:ok, _} = read(ready, host.inputs)
    draining = step(ready, :drain)
    assert {:error, :instance_draining} = read(draining, host.inputs)
    plan = InstalledRuntime.plan(host, 4, "readings")
    {:ok, candidate} = Lifecycle.new(plan)

    assert {:error, %Error{code: :cleanup_unconfirmed}} =
             Lifecycle.replace({draining.lifecycle, old.plan}, {candidate, plan}, host.inputs)

    assert File.exists?(path <> ".lock")
    stopped = retire(draining).lifecycle
    assert stopped.state == :stopped
    refute File.exists?(path <> ".lock")

    incompatible = InstalledRuntime.store(deployment, "local.store.2")
    other = prepare(incompatible, path, 3)
    check_refusal(other, incompatible.inputs, :state_incompatible)
    assert File.read!(path) == "local.store.1\n23"
    refute File.exists?(path <> ".lock")

    assert {:ok, ^stopped, starting} =
             Lifecycle.replace({stopped, old.plan}, {candidate, plan}, host.inputs)

    assert starting.state == :starting
    refute File.exists?(path <> ".lock")
    replacement = start_owner(%{plan: plan, lifecycle: starting}, path)
    assert :ok = open(replacement, host.inputs)
    current = step(replacement, :ready)

    assert {:error, :stale_generation} =
             GenServer.call(current.pid, {:close, old.plan.instance_key})

    assert {:ok, %{payload: 23, request_id: "read.4"}} = read(current, host.inputs)
    assert retire(step(current, :drain)).lifecycle.state == :stopped
    assert File.read!(path) == "local.store.1\n23"
  end

  @tag capture_log: true
  test "losing the reply to a Property write leaves a hold without replay", context do
    assert_interrupted_append(context, :writeproperty, "write.5", fn thing, request ->
      ConsumedThing.write_property(thing, "temperature", 29, request)
    end)
  end

  @tag capture_log: true
  test "losing the reply to an Action invocation leaves a hold without replay", context do
    assert_interrupted_append(context, :invokeaction, "record.5", fn thing, request ->
      ConsumedThing.invoke_action(thing, "record", 29, request)
    end)
  end

  defp assert_interrupted_append(%{host: host, path: path}, operation, id, dispatch) do
    instance = prepare(host, path, 5)
    assert :ok = open(instance, host.inputs)
    ready = step(instance, :ready)
    pid = ready.pid
    monitor = Process.monitor(pid)
    parent = self()

    thing =
      InstalledStore.thing(pid, ready.plan, fn ->
        send(parent, {:dispatch, id})
        host.inputs
      end)

    caller =
      Task.async(fn ->
        context =
          Context.new!(request_id: id, deadline: System.monotonic_time(:millisecond) + 1_000)

        dispatch.(thing, context)
      end)

    assert_receive {:dispatch, ^id}, 1_000
    assert_receive {:appended, ^pid, ^id, ^operation}, 1_000
    Process.exit(pid, :kill)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :killed}, 1_000

    assert {:error,
            %{
              code: :transport_request_failed,
              class: :permanent,
              details: %{cause: %{code: :effect_unknown} = cause}
            } = error} = Task.await(caller)

    refute inspect(error) =~ "consumer-only-canary"

    assert Wotex.Runtime.Retry.decision(operation, error.class,
             idempotent?: true,
             max_attempts: 3
           ) == :stop

    failed = step(ready, :owner_lost, cause.code, :pending)
    held = step(failed, :cleanup_failed, :cleanup_unconfirmed, :unconfirmed)
    assert held.lifecycle.state == :failed
    assert held.lifecycle.reason == :effect_unknown
    plan = InstalledRuntime.plan(host, 6, "readings")
    {:ok, candidate} = Lifecycle.new(plan)

    assert {:error, %Error{code: :cleanup_unconfirmed}} =
             Lifecycle.replace({held.lifecycle, held.plan}, {candidate, plan}, host.inputs)

    assert File.exists?(path <> ".lock")
    check_refusal(prepare(host, path, 1, "other"), host.inputs, :cleanup_unconfirmed)
    assert File.read!(path) == "local.store.1\n23\n29"
    refute_received {:dispatch, _}
    refute_received {:appended, _, _, _}
  end

  defp prepare(host, path, generation, id \\ "readings") do
    plan = InstalledRuntime.plan(host, generation, id)
    {:ok, admitted} = Lifecycle.new(plan)
    :ok = Admission.revalidate(plan.admission, host.inputs)
    starting = step(%{plan: plan, lifecycle: admitted}, :start)
    start_owner(starting, path)
  end

  defp start_owner(%{plan: plan} = starting, path) do
    pid = start_supervised!({InstalledStore, {path, self()}}, id: plan.instance_key)
    Map.put(starting, :pid, pid)
  end

  defp check_refusal(instance, inputs, code) do
    assert {:error, ^code} = open(instance, inputs)
    failed = step(instance, :failure, code, :pending)
    pid = instance.pid
    monitor = Process.monitor(pid)
    :ok = stop_supervised(instance.plan.instance_key)
    assert_receive {:DOWN, ^monitor, :process, ^pid, :shutdown}, 1_000
    # Only the failed contender's process has stopped.
    assert step(failed, :cleanup_confirmed, nil, :confirmed_local).lifecycle.state == :stopped
  end

  defp open(instance, inputs), do: GenServer.call(instance.pid, {:open, instance.plan, inputs})

  defp read(%{lifecycle: %{state: :ready}} = instance, inputs) do
    thing = InstalledStore.thing(instance.pid, instance.plan, fn -> inputs end)
    request_id = "read.#{instance.plan.instance_key.generation}"

    context =
      Context.new!(request_id: request_id, deadline: System.monotonic_time(:millisecond) + 1_000)

    ConsumedThing.read_property(thing, "temperature", context)
  end

  defp read(_, _), do: {:error, :instance_draining}

  defp retire(instance) do
    pid = instance.pid
    monitor = Process.monitor(pid)
    assert :released = GenServer.call(pid, {:close, instance.plan.instance_key})
    assert_receive {:DOWN, ^monitor, :process, ^pid, :normal}, 1_000
    step(instance, :cleanup_confirmed, nil, :confirmed_local)
  end

  defp step(instance, type, reason \\ nil, outcome \\ nil) do
    event = %{
      instance_key: instance.plan.instance_key,
      type: type,
      reason: reason,
      cleanup_outcome: outcome
    }

    {:ok, lifecycle} = Lifecycle.transition(instance.lifecycle, event)
    %{instance | lifecycle: lifecycle}
  end
end
