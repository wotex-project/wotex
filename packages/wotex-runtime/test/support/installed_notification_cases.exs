defmodule InstalledNotificationsTest do
  @moduledoc false

  use ExUnit.Case, async: true

  alias Wotex.Runtime.{ConsumedThing, Context, Subscription}
  alias Wotex.Runtime.Implementation.{Lifecycle, Policy}

  setup do
    base = InstalledRuntime.deployment()
    source = File.read!(Path.join(__DIR__, "../support/installed_notifications.exs"))
    digest = :crypto.hash(:sha256, [base["identity"], source]) |> Base.encode16(case: :lower)
    host = InstalledRuntime.notifications(%{base | "identity" => digest})

    manager =
      start_supervised!(%{
        id: :readings,
        start: {:gen_event, :start_link, []},
        restart: :temporary
      })

    %{manager: manager, host: host}
  end

  test "a full lane drains once while another owner continues through a generation change", ctx do
    left = open(ctx, "left", 1)
    right = open(ctx, "right", 1)
    assert handlers(ctx) == Enum.sort([left.handle, right.handle])
    deliver(left, 1, -32_768)
    deliver(right, 1, 32_767)
    assert :duplicate = report(left, 1, 17)
    assert :ignored = send_call(left, {:report, left.key, 2, <<0, 1, 2>>})
    assert :ignored = send_call(left, {:report, left.key, 2.0, <<1, 2>>})
    assert :ignored = send_call(left, {:release, right.key, right.owner})
    assert :ignored = send_call(left, {:release, left.key, right.owner})

    :ok = :sys.suspend(left.owner)

    try do
      assert :accepted = report(left, 2, 30)
      assert :overloaded = report(left, 3, 31)
      deliver(right, 2, 15)
      assert :session_lost = send_call(left, {:drain, left.key})
      assert :ignored = report(left, 3, 32)
      assert :ignored = send_call(left, {:drain, left.key})
    after
      :ok = :sys.resume(left.owner)
    end

    lost(left)
    assert handlers(ctx) == [right.handle]
    replacement = open(ctx, "left", 2)
    refute replacement.credential == left.credential
    refute replacement.handle == left.handle
    assert :ignored = send_call(replacement, {:report, left.key, 1, <<0, 0>>})
    assert {:error, :bad_module} = report(left, 3, 33)
    deliver(replacement, 1, 91)
    assert :ok = Subscription.stop(replacement.owner)
    released(replacement)
    deliver(right, 3, 16)
    assert :ok = Subscription.stop(right.owner)
    released(right)
    empty(ctx)
  end

  @tag :capture_log
  test "owner loss between opening a handler and returning it retires the partial session", ctx do
    right = open(ctx, "right", 1)
    deliver(right, 1, 21)
    parent = self()

    handoff = fn ->
      send(parent, {:handoff, self()})

      receive do
        :finish -> :ok
      after
        5000 -> exit(:handoff_timeout)
      end
    end

    left = open(Map.put(ctx, :handoff, handoff), "left", 1)
    assert_receive {:handoff, worker}, 2000
    worker_ref = Process.monitor(worker)
    assert :accepted = report(left, 1, 10)
    deliver(right, 2, 22)
    owner = left.owner
    ref = left.monitor
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^ref, :process, ^owner, :killed}, 2000
    assert_receive {:DOWN, ^worker_ref, :process, ^worker, :killed}, 2000
    released(left, :owner_lost)
    assert handlers(ctx) == [right.handle]
    deliver(right, 3, 23)
    assert :ok = Subscription.stop(right.owner)
    released(right)
    empty(ctx)
  end

  @tag :capture_log
  test "forced owner death releases one pending handle and a sequence gap ends the survivor", ctx do
    left = open(ctx, "left", 1)
    right = open(ctx, "right", 1)
    deliver(left, 1, 19)
    deliver(right, 1, 12)
    :ok = :sys.suspend(left.owner)
    assert :accepted = report(left, 2, 31)
    Process.exit(left.owner, :kill)
    assert_receive {:DOWN, ref, :process, pid, :killed}, 2000
    assert {ref, pid} == {left.monitor, left.owner}
    released(left, :owner_lost)
    assert handlers(ctx) == [right.handle]
    deliver(right, 2, 14)
    assert :session_lost = report(right, 4, 17)
    lost(right)
    empty(ctx)
  end

  test "a revoked observer cannot take a queued value or acquire a replacement", ctx do
    policy = start_supervised!({Agent, fn -> ctx.host.inputs end})
    current = fn -> Agent.get(policy, & &1) end
    left = open(ctx, "left", 1, current)
    right = open(ctx, "right", 1)
    deliver(left, 1, 17)
    deliver(right, 1, 21)
    {:ok, denied} = Policy.new(Map.put(ctx.host.inputs.policy.value, "grants", []))

    :ok = :sys.suspend(left.owner)

    try do
      assert :accepted = report(left, 2, 18)
      Agent.update(policy, &%{&1 | policy: denied})
    after
      :ok = :sys.resume(left.owner)
    end

    lost(left)
    {owner, _} = start(ctx, "left", 2, current)
    ref = Process.monitor(owner)
    assert_receive {:wotex_runtime, {"left", 2}, {:error, _}}, 2000
    assert_receive {:DOWN, ^ref, :process, ^owner, _}, 2000
    assert handlers(ctx) == [right.handle]
    deliver(right, 2, 22)
    assert :ok = Subscription.stop(right.owner)
    released(right)
    empty(ctx)
  end

  defp start(ctx, id, generation, current) do
    plan = InstalledRuntime.plan(ctx.host, generation, id)
    handoff = Map.get(ctx, :handoff, fn -> :ok end)
    thing = InstalledNotifications.thing(ctx.manager, plan, current, handoff)

    context =
      Context.new!(
        request_id: "#{id}.#{generation}",
        deadline: System.monotonic_time(:millisecond) + 10_000
      )

    {:ok, spec} =
      ConsumedThing.observation_child_spec(thing, "temperature", context,
        id: {id, generation},
        receiver: self(),
        restart: :temporary
      )

    {start_supervised!(spec), plan.instance_key}
  end

  defp open(ctx, id, generation, current \\ nil) do
    {owner, key} = start(ctx, id, generation, current || fn -> ctx.host.inputs end)
    request_id = "#{id}.#{generation}"
    assert_receive {:resolved, ^request_id, credential}, 2000
    assert_receive {:opened, ^owner, ^key, handle}, 2000

    %{
      key: key,
      id: {id, generation},
      owner: owner,
      handle: handle,
      manager: ctx.manager,
      monitor: Process.monitor(owner),
      credential: credential
    }
  end

  defp handlers(ctx), do: Enum.sort(:gen_event.which_handlers(ctx.manager))

  defp send_call(slot, message), do: :gen_event.call(slot.manager, slot.handle, message, 2000)

  defp report(slot, seq, value), do: send_call(slot, {:report, slot.key, seq, <<value::signed-16>>})

  defp deliver(%{key: key, id: id} = slot, seq, value) do
    assert :accepted = report(slot, seq, value)
    assert_receive {:decoded, ^key, ^seq}, 2000

    assert_receive {:wotex_runtime, ^id, {:ok, ^value, %{generation: generation, sequence: ^seq}}},
                   2000

    assert generation == key.generation
  end

  defp lost(%{id: id, monitor: ref, owner: owner} = slot) do
    assert_receive {:wotex_runtime, ^id, {:status, :session_lost}}, 2000
    assert_receive {:DOWN, ^ref, :process, ^owner, {:shutdown, :session_lost}}, 2000
    released(slot, :session_lost)
  end

  defp released(%{owner: owner, handle: handle} = slot, reason \\ nil) do
    assert_receive {:released, ^owner, ^handle, lifecycle}, 2000
    assert lifecycle.instance_key == slot.key
    assert lifecycle.reason == reason

    if reason == :owner_lost do
      assert lifecycle.state == :failed and lifecycle.cleanup_outcome == :pending
    else
      assert lifecycle.state == :draining
    end

    refute handle in handlers(slot)

    event = %{
      type: :cleanup_confirmed,
      instance_key: slot.key,
      reason: nil,
      cleanup_outcome: :confirmed_local
    }

    assert {:ok, %{state: :stopped, cleanup_outcome: :confirmed_local}} =
             Lifecycle.transition(lifecycle, event)

    refute_receive {:released, ^owner, ^handle, _}, 0
  end

  defp empty(ctx) do
    assert handlers(ctx) == []
    assert Process.alive?(ctx.manager)
    refute_receive {:wotex_runtime, _, _}, 0
    refute_receive {:decoded, _, _}, 0
    refute_receive {:opened, _, _, _}, 0
    refute_receive {:released, _, _, _}, 0
  end
end
