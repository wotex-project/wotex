for file <- ~w(isolation deployment processes),
    do: Code.require_file("../" <> file <> ".exs", __DIR__)

for file <- ~w(approval identity access witness owner),
    do: Code.require_file(file <> ".exs", __DIR__)

defmodule Wotex.BLE.Check.Provisioned.Comparison do
  @moduledoc false

  alias Wotex.BLE
  alias Wotex.BLE.Check.Provisioned.{Access, Approval, Identity, Owner, Processes, Witness}
  alias Wotex.BLE.Error
  alias Wotex.Runtime.Implementation.Lifecycle

  @spec run([String.t()]) :: :ok
  def run(["--expect-refusal", pin]) do
    observer = Identity.begin!()
    before = Witness.idle!()
    [] = before.events
    0 = map_size(Processes.running())

    try do
      Approval.load!(pin)
      raise "unexpected approval"
    rescue
      error in RuntimeError -> "invalid or expired isolated BLE decision" = error.message
    end

    :ok = Identity.openings!(observer, 0)
    0 = map_size(Processes.running())
    ^before = Witness.idle!()
    :ok = Identity.finish!(observer)
    IO.write("refused before startup with no service activity\n")
  end

  def run([pin]) do
    observer = Identity.begin!()
    before = Identity.installed!()
    initial = Witness.idle!()
    [] = initial.events
    42 = initial.value
    approval = Map.put(Approval.load!(pin), :observer, observer)
    true = approval.lock == before.lock_sha256

    cases = [
      {"passive", 0, &passive!/1},
      {"refusal", 1, &refusal!/1},
      {"single", 1, &single!/1},
      {"multi", 2, &multi!/1},
      {"uncertain", 2, &uncertain!/1},
      {"replacement", 3, &replacement!/1},
      {"retirement", 0, &retirement!/1}
    ]

    true = Enum.map(cases, &elem(&1, 0)) == approval.workload["cases"]
    outcomes = Enum.map(cases, &execute!(&1, approval))
    ^before = Identity.installed!()
    final = Witness.idle!()
    ^final = Witness.sample(:finish)
    :ok = Identity.finish!(observer)

    IO.write([
      "BLE_COMPARISON=",
      JSON.encode!(%{
        status: "passed",
        assembly: approval.deployment.pin,
        descriptor: approval.descriptor,
        archives: approval.archives,
        decision: approval.approved,
        expires: approval.expiry,
        trust: "local.1",
        policy: "isolated.1",
        workload: approval.workload_sha256,
        installed: before,
        events: length(final.events),
        outcomes: outcomes
      }),
      "\n"
    ])

    :ok
  end

  defp execute!({name, expected, perform}, approval) do
    start = Witness.now()
    before = Witness.idle!()
    routes = perform.(approval)
    :ok = Identity.openings!(approval.observer, expected)
    0 = map_size(Processes.running())
    events = Witness.since!(before, Witness.idle!())
    methods = Enum.frequencies_by(events, &Map.fetch!(&1, "method"))

    true =
      Map.keys(methods) --
        ~w(GetManagedObjects GetAll ReadValue request command StartNotify StopNotify Gone) == []

    true = Map.get(methods, "Gone", 0) == length(routes)

    for route <- routes do
      :stopped = route.state.state
      :confirmed_local = route.state.cleanup_outcome
      true = Processes.retired?(route.proof)
    end

    sources = MapSet.new(routes, & &1.sender)
    true = MapSet.size(sources) == length(routes)
    true = sources == MapSet.new(events, &Map.fetch!(&1, "sender"))
    stats = Enum.map(routes, &observation/1)

    %{
      case: name,
      elapsed_ms: Witness.now() - start,
      starts: expected,
      methods: methods,
      instances: stats,
      processes: 0,
      senders: 0,
      subscriptions: 0
    }
  end

  defp observation(route) do
    %{
      instance: route.key.instance_id,
      generation: route.key.generation,
      plan: route.identity,
      configuration: route.plan.configuration_sha256,
      opening_ms: route.opening_ms,
      cleanup: Atom.to_string(route.state.cleanup_outcome),
      reason: route.state.reason && Atom.to_string(route.state.reason),
      host: route.proof.host,
      guardian: route.proof.guardian
    }
  end

  defp passive!(approval) do
    context = Access.new!(approval, "passive", 1)
    :admitted = context.state.state
    :ok = Access.refuse(context, :missing)
    {:error, :permission_denied, %{state: %{state: :rejected}}} = Owner.open(context)
    0 = map_size(Processes.running())
    [] = Witness.idle!().events
    []
  end

  defp refusal!(approval) do
    before = Witness.idle!()
    revoked = Access.new!(approval, "refusal", 1)
    :ok = Access.refuse(revoked, :revoked)
    {:error, :security_denied, %{state: %{state: :rejected}}} = Owner.open(revoked)

    candidate = Access.new!(approval, "refusal", 2)
    wrong = %{approval.deployment | evidence: String.duplicate("0", 64)}
    {:error, %{code: :deployment_mutable}} = Access.check(candidate, wrong)
    altered = Map.put(wrong.assembly, "closure_sha256", String.duplicate("0", 64))
    {:error, %{code: :artifact_unverified}} = Access.check(candidate, %{wrong | assembly: altered})
    {:error, :invalid_owner} = Task.await(Task.async(fn -> Access.reobserve(candidate) end))
    :ok = Identity.openings!(approval.observer, 0)
    ^before = Witness.idle!()

    denied = Access.new!(approval, "denied", 1, :denied)

    {:error, %Error{code: :not_authorized, effect: :none, details: details}, failed} =
      Owner.open(denied)

    0 = map_size(details)
    :stopped = failed.state.state
    :confirmed_local = failed.state.cleanup_outcome
    ^before = Witness.idle!()
    []
  end

  defp single!(approval) do
    before = Witness.idle!()
    route = live!(approval, "single")
    {:ok, <<42>>} = Owner.read(route)
    {:ok, %{connected: true, services_resolved: true}} = Owner.health(route)
    invalid = %{route | address: %{route.address | handle: 18}}
    {:error, :unavailable} = Owner.read(invalid)
    expiring = %{route | approval: %{approval | expiry: System.system_time(:millisecond) + 1}}
    {:error, :unavailable} = Owner.read(expiring)
    stale = %{route | address: %{route.address | generation: nil}}
    {:error, :unavailable} = Owner.read(stale)
    {:ok, :written} = Owner.write(route, 7, :request)

    {:ok, %{write_mode: :without_response, evidence: :native_queue_accepted}} =
      Owner.write(route, 8, :command)

    current = Witness.await!(&(&1.value == 8), Witness.now() + 2000)
    :ok = Access.refuse(route, :revoked)
    {:error, %{code: :security_denied}} = Owner.write(route, 9, :request)
    {:error, %{code: :security_denied}} = Owner.read(route)
    ^current = Witness.sample()
    closed = Owner.close!(route, :revoke)
    {:error, :unavailable} = Owner.read(route)
    [{"request", 7}, {"command", 8}] = mutations(before)
    [closed]
  end

  defp live!(approval, id) do
    {:ok, route} = Owner.open(Access.new!(approval, id, 1))
    Owner.discover!(route)
  end

  defp mutations(previous) do
    for %{"method" => method, "value" => value} <- Witness.since!(previous, Witness.idle!()),
        method in ["request", "command"],
        do: {method, value}
  end

  defp multi!(approval) do
    first = live!(approval, "first") |> Owner.subscribe!()
    parent = self()

    {pid, monitor} =
      spawn_monitor(fn ->
        second = live!(approval, "second") |> Owner.subscribe!()
        send(parent, {:subscribed, self(), second})
        message = receive_report!(second, 8)
        send(parent, {:received, self(), message})

        receive do
          :unexpected -> raise "owner must be lost without voluntary shutdown"
        after
          8000 -> raise "owner loss did not occur"
        end
      end)

    second =
      receive do
        {:subscribed, ^pid, second} -> second
      after
        8000 -> raise "second subscription deadline"
      end

    true = first.stream != second.stream and first.sender != second.sender
    true = first.proof.host.pid != second.proof.host.pid
    true = first.proof.guardian.pid != second.proof.guardian.pid
    {:error, %Error{code: :invalid_subscription}} = BLE.unsubscribe(first.session, second.stream)
    both = Witness.sample(:notify)
    true = Enum.sort([first.sender, second.sender]) == both.subscriptions
    receive_report!(first, 8)

    receive do
      {:received, ^pid, other} ->
        {:error, :stale_generation} = Owner.deliver(first, receipt(first), other)
    after
      3000 -> raise "missing notification on second sender"
    end

    Process.exit(pid, :kill)

    receive do
      {:DOWN, ^monitor, :process, ^pid, :killed} -> :ok
    after
      1000 -> raise "owner survived"
    end

    lost = Owner.close!(second, :owner_lost)
    :owner_lost = lost.state.reason
    remaining = Witness.sample(:notify)
    true = remaining.subscriptions == [first.sender]
    receive_report!(first, 8)
    {:ok, <<8>>} = Owner.read(first)
    [Owner.close!(Owner.unsubscribe!(first)), lost]
  end

  defp uncertain!(approval) do
    baseline = Witness.idle!()
    original = live!(approval, "uncertain")
    Witness.sample(:hold)

    {:error, %Error{effect: :unknown, retryable: false, code: :timeout, class: :permanent}} =
      Owner.write(original, 91, :request)

    %{pending: true, value: 91} = Witness.sample()
    prior = Owner.close!(original, :effect_unknown)
    :effect_unknown = prior.state.reason
    {:ok, active} = Owner.replace(prior, Access.new!(approval, "uncertain", 2))
    next = Owner.discover!(active)
    true = next.sender != original.sender
    Witness.sample(:pause_read)
    delayed = Task.async(&late_reply!/0)
    result = Owner.read(next)
    send(delayed.pid, :settled)
    :ok = Task.await(delayed, 5000)
    {:ok, <<91>>} = result
    current = Owner.close!(next)
    [{"request", 91}] = mutations(baseline)
    [prior, current]
  end

  defp late_reply! do
    Witness.await!(&(&1.pending and &1.reading), Witness.now() + 2000)
    %{pending: false, reading: true} = Witness.sample(:release)

    receive do
      :settled -> raise "a late write reply settled the new read"
    after
      100 -> :ok
    end

    %{reading: false} = Witness.sample(:complete)
    :ok
  end

  defp replacement!(approval) do
    installed = Identity.installed!()
    first = live!(approval, "switch") |> Owner.subscribe!()
    Witness.sample(:notify)
    old_message = receive_report!(first, 91)
    original_receipt = receipt(first)
    candidate = Access.new!(approval, "switch", 2)
    :ok = Access.refuse(candidate, :missing)
    before = Witness.sample()
    {:error, %{code: :permission_denied}} = Owner.replace(first, candidate)
    pending = Access.new!(approval, "switch", 3)
    {:error, :stale_generation} = Owner.open(pending)
    {:error, %{code: :cleanup_unconfirmed}} = Owner.replace(first, pending)
    ^before = Witness.sample()
    {:ok, <<91>>} = Owner.read(first)

    stopped = Owner.close!(first)
    gap = Witness.idle!()
    0 = map_size(Processes.running())

    {:error, %{code: :stale_generation}} =
      Owner.replace(stopped, Access.new!(approval, "switch", 1))

    failed_candidate = Access.new!(approval, "switch", 4, :denied)
    {:error, %Error{code: :not_authorized}, failed} = Owner.replace(stopped, failed_candidate)
    :stopped = failed.state.state
    :confirmed_local = failed.state.cleanup_outcome
    {:error, :stale_generation} = Owner.replace(stopped, pending)
    ^gap = Witness.idle!()
    0 = map_size(Processes.running())

    {:ok, opened} = Owner.replace(failed, Access.new!(approval, "switch", 5))
    {:error, :stale_generation} = Owner.replace(failed, Access.new!(approval, "switch", 6))
    next = Owner.discover!(opened)
    [] = Witness.sample().subscriptions
    true = first.sender != next.sender
    {:error, %Error{}} = BLE.read(first.session, first.address)
    {:error, %Error{code: :invalid_subscription}} = BLE.unsubscribe(next.session, first.stream)
    {:error, :unavailable} = Owner.read(first)
    fresh = Owner.subscribe!(next)
    {:error, :stale_generation} = Owner.subscribe(next)
    true = fresh.stream != first.stream
    {:error, :stale_generation} = Owner.deliver(fresh, original_receipt, old_message)
    {:error, :stale_generation} = Owner.deliver(fresh, receipt(fresh), old_message)
    Witness.sample(:notify)
    current_message = receive_report!(fresh, 91)
    {:error, :stale_generation} = Owner.deliver(fresh, original_receipt, current_message)
    :stopped = stopped.state.state
    event = %{type: :drain, instance_key: first.key, reason: nil, cleanup_outcome: nil}
    {:error, %{code: :stale_generation}} = Lifecycle.transition(fresh.state, event)
    off = Owner.unsubscribe!(fresh)
    {:error, :stale_generation} = Owner.deliver(fresh, receipt(fresh), current_message)
    {:error, :stale_generation} = Owner.subscribe(next)
    last = Owner.close!(off)
    ^installed = Identity.installed!()
    [stopped, last]
  end

  defp retirement!(_) do
    final = Witness.idle!()
    true = Enum.all?(final.events, &(&1["method"] not in ["Pair", "Connect", "Disconnect"]))
    0 = map_size(Processes.running())
    []
  end

  defp receipt(route), do: {route.key, route.stream.reference}

  defp receive_report!(route, value) do
    ref = route.stream.reference

    receive do
      {:wotex_ble, ^ref, _} = message ->
        {:ok, ^value} = Owner.deliver(route, receipt(route), message)
        message
    after
      2000 -> raise "notification deadline"
    end
  end
end

Wotex.BLE.Check.Provisioned.Comparison.run(System.argv())
