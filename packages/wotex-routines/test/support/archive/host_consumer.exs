defmodule ArchiveHost.ConsumerTest do
  @moduledoc false

  use ExUnit.Case, async: false
  alias ArchiveHost.{Inputs, Store, Transaction}
  alias DecisionArchiveInputs, as: Input
  alias Wotex.Routines.{Decision, Driver, Error}

  setup_all do
    for module <- [
          Wotex.Routines.Driver,
          Wotex.Routines.DriverHandle,
          Wotex.Routines.DriverHost,
          Wotex.Routines.Schedule,
          Wotex.Routines.Temporal
        ] do
      Code.ensure_loaded!(module)

      assert String.starts_with?(
               to_string(:code.which(module)),
               Path.join(File.cwd!(), "_build") <> "/"
             )
    end

    assert :no = :mnesia.system_info(:is_running)
    :ok = Store.start!()
    on_exit(fn -> :stopped = Store.stop!() end)
    :ok
  end

  test "a committed original survives reopening the consumer store" do
    owner = Inputs.owner(1)
    id = Store.initialize!(owner)
    assert %{owner: ^owner, work: nil, charges: %{}, receipts: []} = Store.read(id)
    assert :ok = Store.reopen!()
    assert Store.read(id).owner === owner
  end

  test "reserve, claim, handoff and a supplied matching receipt keep a single charge" do
    id = fresh()
    assert :held = advance(id, :reserve)
    held = Store.read(id)
    assert %{status: :held, step: step} = held.work
    assert held.charges == %{step => "charge:one"}
    assert [%{"original" => ^step, "ref" => "charge:one"}] = Transaction.run(held)["spent"]
    assert :recovered = advance(id, :reserve)
    assert :out_of_order = advance(id, :handoff)
    assert :claimed = advance(id, :claim)
    assert :out_of_order = Transaction.advance(id, :handoff, "other", self())
    refute_received {:simulated_send, ^id, _, _}
    assert :marked = advance(id, :handoff)
    assert_receive {:simulated_send, ^id, "worker:one", ^step}
    assert Store.read(id).work.status == :marked
    assert :out_of_order = advance(id, :handoff)
    assert :settled = advance(id, :settle)
    assert :out_of_order = advance(id, :settle)
    assert :recovered = advance(id, :reserve)
    state = Store.read(id)
    assert state.charges === held.charges
    assert Transaction.run(state)["status"] == "completed"
    assert Enum.map(state.receipts, & &1["kind"]) == ~w(result handoff admission)
    refute_received {:simulated_send, ^id, _, _}
  end

  test "an expired short delay retains only its inert start until fresh calculation" do
    id = fresh(Input.delay(2))
    cut = Store.read(id)
    owner = cut.owner
    point = Input.collection(owner, owner.input)
    decision = Input.decision(owner, point)
    assert [] == point.data["proposals"]
    assert :ok = Store.change!(id, &put_in(&1.input["time"]["elapsed_ms"], 24))
    context = %{Input.current(owner, point) | "input" => Store.read(id).owner.input}
    assert {:error, _} = Decision.check(decision, context, owner.profile, owner.limits)
    assert :ok = Transaction.retain_delay(id, cut, point)
    assert :refused = Transaction.retain_delay(id, cut, point)
    stored = Store.read(id)
    assert stored.charges == %{}
    assert stored.work.status == :waiting
    assert Transaction.run(stored)["start_ms"] == 20
    assert [] == Transaction.run(stored)["spent"]
    assert :out_of_order = advance(id, :handoff)
    assert :ok = Store.reopen!()
    assert :held = advance(id, :reserve)
    assert Transaction.run(Store.read(id))["start_ms"] == 20
    assert :claimed = advance(id, :claim)
    assert :marked = advance(id, :handoff)
    assert_receive {:simulated_send, ^id, _, _}
    assert :unknown = advance(id, :unknown)
    assert Transaction.run(Store.read(id))["status"] == "unknown"
    assert :recovered = advance(id, :reserve)
    assert map_size(Store.read(id).charges) == 1
    refute_received {:simulated_send, ^id, _, _}
  end

  test "each mutable guard races reserve, claim and final handoff under the store lock" do
    guards = [
      :owner,
      :author,
      :input_grant,
      :target_grant,
      :generation,
      :program,
      :profile,
      :behaviour,
      :proof,
      :fact_revision,
      :continuity,
      :members,
      :resources,
      :facts,
      :bindings,
      :active,
      :cancelled,
      :constraint,
      :override,
      :capacity,
      :root_limit,
      :utc_generation,
      :utc_low,
      :utc_high,
      :epoch,
      :elapsed_generation
    ]

    assert length(guards) == 26

    for stage <- [:reserve, :claim, :handoff], guard <- guards do
      id = ready(stage)
      before = Store.read(id)
      task = pause(id, stage, "worker:one")
      assert :ok = Store.change!(id, &change(&1, guard))
      assert :stale = resume(task)
      now = Store.read(id)
      assert Map.drop(now, [:owner]) === Map.drop(before, [:owner])
      assert advance(id, stage) in [:blocked, :missed, :cancelled]
      assert :recovered = advance(id, :reserve)
      assert Store.read(id).charges === before.charges
      refute_received {:simulated_send, ^id, _, _}
    end
  end

  test "restoring grant bytes does not revive an in-flight cut or an expired delay" do
    id = ready(:handoff)
    task = pause(id, :handoff, "worker:one")
    revoke_and_restore(id)
    assert :stale = resume(task)
    assert :cancelled = advance(id, :handoff)
    refute_received {:simulated_send, ^id, _, _}

    waiting = fresh(Input.delay(2))
    cut = Store.read(waiting)
    point = Input.collection(cut.owner, cut.owner.input)
    revoke_and_restore(waiting)
    assert :ok = Store.change!(waiting, &put_in(&1.input["time"]["elapsed_ms"], 24))
    assert :refused = Transaction.retain_delay(waiting, cut, point)
    assert Store.read(waiting).work == nil
  end

  test "parallel calculations can commit just one reservation, claim and handoff" do
    id = fresh()

    for {stage, result} <- [reserve: :held, claim: :claimed, handoff: :marked] do
      one = pause(id, stage, "worker:one")
      actor = if stage == :claim, do: "worker:two", else: "worker:one"
      two = pause(id, stage, actor)
      assert ^result = resume(one)
      assert :stale = resume(two)
      assert map_size(Store.read(id).charges) == 1
    end

    assert_receive {:simulated_send, ^id, "worker:one", _}
    refute_received {:simulated_send, ^id, _, _}
    assert :out_of_order = Transaction.advance(id, :handoff, "worker:two", self())
  end

  test "aborts after writing charges, work or receipts roll back every row on disk" do
    for {stage, success} <- [reserve: :held, claim: :claimed, handoff: :marked, settle: :settled] do
      id = ready(stage)
      before = Store.read(id)

      for fault <- [:after_charge, :after_work, :after_receipt] do
        assert :rolled_back = advance(id, stage, abort: fault)
        assert before === Store.read(id)
        refute_received {:simulated_send, ^id, _, _}
      end

      assert :ok = Store.reopen!()
      assert before === Store.read(id)
      assert ^success = advance(id, stage)
      if stage == :handoff, do: assert_receive({:simulated_send, ^id, _, _})
      assert map_size(Store.read(id).charges) == 1
    end
  end

  test "driver loss on both sides of handoff never repeats an uncertain send" do
    for {stage, point, status} <- [
          {:reserve, :committed, :held},
          {:claim, :committed, :claimed},
          {:handoff, :committed, :marked},
          {:handoff, :sent, :marked}
        ] do
      id = fresh()
      handle = paused_driver(id, stage, point)
      assert :ok = Driver.notify(handle, :manual)
      assert_receive {:wakeup, ^id, :manual, 10_000}, 5000
      assert_receive {:paused, ^id, worker}, 5000
      committed = Store.read(id)
      assert committed.work.status == status
      assert map_size(committed.charges) == 1

      if point == :sent do
        assert_received {:simulated_send, ^id, "worker:one", _}
      else
        refute_received {:simulated_send, ^id, _, _}
      end

      monitor = Process.monitor(worker)
      Process.exit(worker, :kill)
      assert_receive {:DOWN, ^monitor, :process, ^worker, :killed}, 5000
      assert :ok = Driver.retire(handle, 5000)
      assert :ok = Store.reopen!()
      assert Store.read(id) === committed
      assert :recovered = advance(id, :reserve)

      if status == :marked do
        assert :out_of_order = advance(id, :handoff)
        assert :unknown = advance(id, :unknown)
        assert Transaction.run(Store.read(id))["status"] == "unknown"
        assert :ok = Store.reopen!()
        assert :recovered = advance(id, :reserve)
        assert :out_of_order = advance(id, :handoff)
      else
        Store.change!(id, &change(&1, :cancelled))
        assert :cancelled = advance(id, if(status == :held, do: :claim, else: :handoff))
        assert :recovered = advance(id, :reserve)
      end

      assert Store.read(id).charges === committed.charges
      refute_received {:simulated_send, ^id, _, _}
    end
  end

  test "a sleeping saturated driver skips the expired window and a backward correction cannot replay it" do
    id = fresh()
    handle = paused_driver(id, :reserve, :prepared)
    assert :ok = Driver.notify(handle, :manual)
    assert_receive {:paused, ^id, worker}, 5000
    assert :ok = Driver.notify(handle, :poll)
    assert {:error, %Error{code: :wakeup_saturated}} = Driver.notify(handle, :basis_changed)
    original = Store.read(id).owner
    assert :ok = Store.change!(id, &shift(&1, 200_000_000))
    send(worker, :continue)
    assert_receive {:processed, ^id, :stale}, 5000
    assert %{failed: 1, dropped: 1, pending: 0} = idle(handle)
    assert Store.read(id).work == nil
    assert :ok = Driver.notify(handle, :basis_changed)
    assert_receive {:paused, ^id, fresh}, 5000
    send(fresh, :continue)
    assert_receive {:processed, ^id, :missed}, 5000
    assert %{completed: 1} = idle(handle)
    assert :ok = Store.reopen!()
    assert :ok = Store.change!(id, &%{&1 | input: original.input})
    assert :ok = Driver.notify(handle, :manual)
    assert_receive {:processed, ^id, :recovered}, 5000
    assert :ok = Driver.retire(handle, 5000)
    assert Store.read(id).work.status == :missed
    assert Store.read(id).charges == %{}
    assert Store.read(id).owner.higher_risk_capacity == 1
    refute_received {:simulated_send, ^id, _, _}
  end

  test "restored definitions and a changed boot grant no new right to continue" do
    id = fresh()
    Store.change!(id, &change(&1, :owner))
    assert :blocked = advance(id, :reserve)
    assert Store.read(id).charges == %{}
    refute_received {:simulated_send, ^id, _, _}

    waiting = fresh(Input.delay(2))
    assert :waiting = advance(waiting, :reserve)
    Store.change!(waiting, &change(&1, :epoch))
    assert :ok = Store.reopen!()
    assert :cancelled = advance(waiting, :reserve)
    assert :out_of_order = advance(waiting, :claim)
    assert :out_of_order = advance(waiting, :handoff)
    assert Store.read(waiting).charges == %{}
    refute_received {:simulated_send, ^waiting, _, _}
  end

  test "the complete confidence interval is checked even after a durable claim" do
    for offset <- [0, 99, 100] do
      id = ready(:handoff)
      Store.change!(id, &put_in(&1.input["time"]["utc_high_ms"], &1.due + offset))

      if offset < 100 do
        assert :marked = advance(id, :handoff)
        assert_receive {:simulated_send, ^id, _, _}
      else
        assert :cancelled = advance(id, :handoff)
        refute_received {:simulated_send, ^id, _, _}
      end

      assert :recovered = advance(id, :reserve)
      assert map_size(Store.read(id).charges) == 1
    end
  end

  test "only an issued waiting point may be retained after publication delay" do
    id = fresh(Input.delay(2))
    cut = Store.read(id)
    other = put_in(cut.owner.input["time"]["elapsed_ms"], 19)
    wrong = Input.collection(other.owner, other.owner.input)
    actual = Input.collection(cut.owner, cut.owner.input)
    assert :ok = Store.change!(id, &shift(&1, 4))
    assert :refused = Transaction.retain_delay(id, other, wrong)
    assert :refused = Transaction.retain_delay(id, cut, wrong)
    assert :ok = Transaction.retain_delay(id, cut, actual)
    assert Transaction.run(Store.read(id))["start_ms"] == 20
    assert :refused = Transaction.compact_missed(id)

    effect = fresh()
    captured = Store.read(effect)
    point = Input.collection(captured.owner, captured.owner.input)
    assert :refused = Transaction.retain_delay(effect, captured, point)
    assert Store.read(effect) == captured
  end

  test "a million expired periods compact monotonically without swallowing a live tick" do
    id = fresh()
    assert :ok = Store.change!(id, &shift(&1, 200_000_000))
    assert :missed = advance(id, :reserve)
    state = Store.read(id)
    assert %{status: :missed, through: 1_000_000} = state.work
    assert map_size(state.work) == 3
    assert state.charges == %{}
    due = state.owner.due
    schedule = Inputs.schedule(state.owner, due)
    query = %{"from_ms" => due + 200_000_000, "until_ms" => due + 200_000_001, "limit" => 1}

    assert {:ok, %{"occurrences" => [%{"ordinal" => 1_000_001}]}} =
             Wotex.Routines.Temporal.page(
               schedule,
               query,
               state.owner.input["time"],
               nil,
               state.owner.limits
             )

    assert :ok = Store.change!(id, &shift(&1, 200_000_100))
    assert :ok = Transaction.compact_missed(id)
    assert :ok = Store.reopen!()
    assert :ok = Store.change!(id, &shift(&1, 0))
    assert :ok = Transaction.compact_missed(id)
    assert Store.read(id).work.through == 1_000_001
    assert :recovered = advance(id, :reserve)
    refute_received {:simulated_send, ^id, _, _}
  end

  test "same-owner recovery requires an explicit current claim before the first send" do
    id = ready(:claim)
    held = Store.read(id)
    assert :ok = Store.reopen!()
    assert :recovered = advance(id, :reserve)
    assert :out_of_order = advance(id, :handoff)
    assert :ok = Store.change!(id, &shift(&1, 1))
    assert :claimed = advance(id, :claim)
    assert :ok = Store.reopen!()
    assert :marked = advance(id, :handoff)
    assert_receive {:simulated_send, ^id, _, _}
    assert :settled = advance(id, :settle)
    assert :ok = Store.reopen!()
    assert :recovered = advance(id, :reserve)
    assert Store.read(id).charges === held.charges
    refute_received {:simulated_send, ^id, _, _}
  end

  defp fresh(steps \\ Input.effect()) do
    System.unique_integer([:positive, :monotonic])
    |> Kernel.+(100)
    |> Inputs.owner(steps)
    |> Store.initialize!()
  end

  defp advance(id, stage, opts \\ []),
    do: Transaction.advance(id, stage, "worker:one", self(), opts)

  defp ready(stage) do
    id = fresh()
    if stage in [:claim, :handoff, :settle], do: assert(:held == advance(id, :reserve))
    if stage in [:handoff, :settle], do: assert(:claimed == advance(id, :claim))

    if stage == :settle do
      assert :marked = advance(id, :handoff)
      assert_receive {:simulated_send, ^id, _, _}
    end

    id
  end

  defp revoke_and_restore(id) do
    original = Store.read(id).owner.installed.target_grant
    Store.change!(id, &put_in(&1.installed.target_grant, nil))
    Store.change!(id, &put_in(&1.installed.target_grant, original))
  end

  defp change(owner, :members), do: put_in(owner.input["membership"]["programs"], [])
  defp change(owner, :resources), do: replace_snapshot(owner, "resource_revisions")
  defp change(owner, :facts), do: replace_snapshot(owner, "facts")
  defp change(owner, :bindings), do: replace_snapshot(owner, "binding_bases")
  defp change(owner, :active), do: %{owner | active: false}
  defp change(owner, :cancelled), do: %{owner | cancelled: true}
  defp change(owner, :constraint), do: %{owner | constraint: "unknown"}
  defp change(owner, :override), do: %{owner | override: "suppressed"}
  defp change(owner, :capacity), do: %{owner | capacity: 0}
  defp change(owner, :root_limit), do: %{owner | root_limit: 0}
  defp change(owner, :utc_low), do: put_in(owner.input["time"]["utc_low_ms"], owner.due - 1)
  defp change(owner, :utc_high), do: put_in(owner.input["time"]["utc_high_ms"], owner.until)
  defp change(owner, :utc_generation), do: put_in(owner.input["time"]["utc_generation"], "utc:two")
  defp change(owner, :epoch), do: put_in(owner.input["time"]["epoch"], "boot:two")

  defp change(owner, :elapsed_generation),
    do: put_in(owner.input["time"]["clock_generation"], "clock:two")

  defp change(owner, key), do: put_in(owner, [:installed, key], "replacement")

  defp replace_snapshot(owner, key) do
    put_in(owner, [:input, "entries", Access.at(0), "snapshot", key], %{})
  end

  defp pause(id, stage, actor) do
    receiver = self()

    hook = fn
      ^stage, :prepared ->
        send(receiver, {:prepared, self()})

        receive do
          :continue -> :ok
        after
          5000 -> raise "missing release"
        end

      _, _ ->
        :ok
    end

    task = Task.async(fn -> Transaction.advance(id, stage, actor, receiver, hook: hook) end)
    pid = task.pid
    assert_receive {:prepared, ^pid}, 5000
    task
  end

  defp resume(task) do
    send(task.pid, :continue)
    Task.await(task, 5000)
  end

  defp paused_driver(id, stage, point) do
    owner = self()

    hook = fn
      ^stage, ^point ->
        send(owner, {:paused, id, self()})

        receive do
          :continue -> :ok
        after
          5000 -> raise "missing driver release"
        end

      _, _ ->
        :ok
    end

    opts = %{
      id: "host:driver:" <> Integer.to_string(elem(id, 0)),
      host: Transaction,
      context: {id, "worker:one", owner, [hook: hook]},
      capacity: 2,
      poll_ms: nil,
      work_timeout_ms: 10_000
    }

    assert {:ok, spec} = Driver.specification(opts)
    pid = start_supervised!(spec)
    assert {:ok, handle} = Driver.handle(pid, 5000)
    handle
  end

  defp idle(handle, attempts \\ 100)
  defp idle(_, 0), do: flunk("driver did not become idle")

  defp idle(handle, attempts) do
    assert {:ok, status} = Driver.status(handle, 1000)

    if status.active do
      Process.sleep(5)
      idle(handle, attempts - 1)
    else
      status
    end
  end

  defp shift(owner, delta) do
    update_in(owner.input["time"], fn time ->
      %{
        time
        | "utc_low_ms" => owner.due + delta,
          "utc_high_ms" => owner.due + delta,
          "elapsed_ms" => time["elapsed_ms"] + delta
      }
    end)
  end
end
