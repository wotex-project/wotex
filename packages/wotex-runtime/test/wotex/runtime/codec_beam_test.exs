defmodule Wotex.Runtime.CodecBeamTest do
  @moduledoc false

  use ExUnit.Case, async: true
  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.Beam
  alias Wotex.Runtime.Implementation.{Admission, Error, Plan, Policy}
  alias Wotex.Runtime.TestSupport.CodecDecoder, as: Decoder
  alias Wotex.Runtime.TestSupport.ImplementationFactory, as: F

  test "consumer-supervised tasks are deterministic and retain separate instance identities" do
    p1 = F.plan(%{"suffix" => "-config"})
    p2 = next_plan(p1)
    c1 = config(p1)
    c2 = config(p2)
    assert {:ok, r1} = decode(p1, "value", %{"suffix" => "-meta"}, c1)
    assert r1.value == %{"type" => "text", "value" => "value-meta-config"}
    assert {:ok, ^r1} = decode(p1, "value", %{"suffix" => "-meta"}, c1)
    assert {:ok, r2} = decode(p2, "value", %{"suffix" => "-meta"}, c2)
    assert r1.value == r2.value and r1.instance_key != r2.instance_key
    assert Task.Supervisor.children(c1.task_supervisor) == []
    assert Task.Supervisor.children(c2.task_supervisor) == []
  end

  test "direct calls refuse bytes and metadata before current inputs, clocks or tasks" do
    plan = F.plan()
    call = call(plan)
    base = config(plan)
    owner = self()
    record = fn -> send(owner, :polled) end
    changed = %{base | current_inputs: record, now: record}

    for {bytes, metadata, code} <- [
          {false, nil, :invalid_input},
          {:binary.copy(<<0>>, 65_537), %{}, :invalid_input},
          {<<>>, %{"sensitive" => "payload-canary", "nested" => []}, :invalid_metadata},
          {<<>>, %{"sensitive" => String.duplicate("x", 257)}, :invalid_metadata}
        ] do
      assert {:error, %Error{code: ^code, phase: :admission} = error} =
               Codec.validate_request(bytes, metadata, call)

      assert {:error, ^error} = Beam.decode(bytes, metadata, call, changed)
      assert {:error, ^error} = Codec.decode(plan, bytes, metadata, call.context, {Beam, changed})
      refute inspect(error) =~ "payload-canary"
      refute_received :polled
      assert Task.Supervisor.children(base.task_supervisor) == []
    end
  end

  test "admission, contract and clock refusals leave the supervisor empty" do
    plan = F.plan()
    c = config(plan)
    d = plan.admission.descriptor
    inputs = F.inputs(d)
    {:ok, policy} = Policy.new(Map.put(inputs.policy.value, "revision", "policy.2"))

    for changed <- [
          %{c | contract: %{}},
          %{c | current_inputs: fn -> %{inputs | policy: policy} end},
          %{c | now: fn -> :foreign end},
          %{c | decoder: "foreign"},
          %{c | task_supervisor: remote_supervisor()},
          Map.put(c, :extra, "secret-canary")
        ] do
      assert {:error, %Error{} = error} = decode(plan, "value", %{}, changed)
      refute inspect(error) =~ "secret-canary"
      assert Task.Supervisor.children(c.task_supervisor) == []
    end

    now = System.monotonic_time(:millisecond)
    ctx = Context.new!(request_id: "request", deadline: now)

    assert {:error, %Error{code: :deadline_exceeded}} =
             Codec.decode(plan, "value", %{}, ctx, {Beam, %{c | now: fn -> now end}})

    ctx = Context.new!(request_id: "request", deadline: DateTime.utc_now())

    assert {:error, %Error{code: :enforcement_unavailable}} =
             Codec.decode(plan, "value", %{}, ctx, {Beam, c})

    assert {:error, %Error{}} = Beam.decode(<<>>, %{}, nil, c)
    assert {:error, %Error{}} = Beam.decode(<<>>, %{}, call(plan), nil)
  end

  test "deadline kills and reaps a hung task, and rejects output or refusal at equality" do
    plan = bounded_plan(30)
    c = config(plan)
    assert {:error, %Error{code: :deadline_exceeded}} = decode(plan, "hang", %{}, c)
    assert Task.Supervisor.children(c.task_supervisor) == []
    assert {:ok, _} = decode(plan, "value", %{}, c)

    for input <- ["value", "refusal"] do
      counter = :atomics.new(1, [])
      changing = %{c | now: fn -> if :atomics.add_get(counter, 1, 1) == 1, do: 100, else: 130 end}
      ctx = Context.new!(request_id: "request", deadline: 130)

      assert {:error, %Error{code: :deadline_exceeded}} =
               Codec.decode(plan, input, %{}, ctx, {Beam, changing})
    end

    counter = :atomics.new(1, [])
    backwards = %{c | now: fn -> if :atomics.add_get(counter, 1, 1) == 1, do: 100, else: 99 end}
    assert {:error, %Error{code: :deadline_exceeded}} = decode(plan, "value", %{}, backwards)
  end

  test "a reply must not go backwards from the worker clock even within the original budget" do
    plan = bounded_plan(500)
    c = config(plan)
    time = ~U[2026-12-19 00:00:00.500000Z]

    for input <- ["value", "refusal"],
        samples <- [
          [100, 105, 104],
          [time, DateTime.add(time, 2, :microsecond), DateTime.add(time, 1, :microsecond)]
        ] do
      clock = sampled(c, samples)
      assert {:error, %Error{code: :deadline_exceeded}} = decode(plan, input, %{}, clock)
      assert Task.Supervisor.children(c.task_supervisor) == []
    end

    for samples <- [[100, 105, 105], [time, time, time]] do
      assert {:ok, _} = decode(plan, "value", %{}, sampled(c, samples))
    end
  end

  test "a single microsecond of clock reversal prevents decoder entry" do
    plan = bounded_plan(500)
    now = ~U[2026-12-19 00:00:00.500001Z]
    c = sampled(config(plan), [now, DateTime.add(now, -1, :microsecond), now])
    input = "notify:" <> List.to_string(:erlang.pid_to_list(self()))
    assert {:error, %Error{code: :deadline_exceeded}} = decode(plan, input, %{}, c)
    refute_received {:codec_entered, _}
    assert Task.Supervisor.children(c.task_supervisor) == []
  end

  test "a paused caller cannot let an expired worker enter under a stationary clock" do
    plan = bounded_plan(200)
    c = config(plan)
    parent = self()
    input = "notify:" <> List.to_string(:erlang.pid_to_list(parent))
    samples = :atomics.new(1, [])

    now = fn ->
      if :atomics.add_get(samples, 1, 1) == 2 do
        send(parent, {:sampling, self()})

        receive do
          :resume -> :ok
        end
      end

      100
    end

    caller = spawn(fn -> send(parent, {:done, decode(plan, input, %{}, %{c | now: now})}) end)
    assert_receive {:sampling, worker}, 1_000
    ref = Process.monitor(worker)
    true = :erlang.suspend_process(caller)

    try do
      {:links, links} = Process.info(worker, :links)
      [custodian] = Enum.reject(links, &(&1 == c.task_supervisor))
      {:monitors, monitors} = Process.info(caller, :monitors)
      [relay] = for {:process, pid} <- monitors, pid != custodian, do: pid
      expired = Process.monitor(relay)
      assert_receive {:DOWN, ^expired, :process, ^relay, :normal}, 1_000
      send(worker, :resume)
      assert_receive {:DOWN, ^ref, :process, ^worker, _}, 1_000
    after
      :erlang.resume_process(caller)
    end

    assert_receive {:done, {:error, %Error{code: :deadline_exceeded}}}, 1_000
    refute_received {:codec_entered, _}
    assert Task.Supervisor.children(c.task_supervisor) == []
  end

  defp sampled(config, readings) do
    count = :atomics.new(1, [])
    %{config | now: fn -> Enum.fetch!(readings, :atomics.add_get(count, 1, 1) - 1) end}
  end

  test "one active task admits no queue and owner death releases custody" do
    plan = F.plan()
    c = config(plan)
    parent = self()
    caller = spawn(fn -> send(parent, {:first, decode(plan, "hang", %{}, c)}) end)
    worker = await_worker(c.task_supervisor)
    monitor = Process.monitor(worker)
    assert {:error, %Error{code: :overloaded}} = decode(plan, "value", %{}, c)
    Process.exit(caller, :kill)
    assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 1000
    assert Task.Supervisor.children(c.task_supervisor) == []
    refute_receive {:first, _}
    assert {:ok, _} = decode(plan, "value", %{}, c)
  end

  test "stalled supervisor startup reaches bounded unconfirmed cleanup without decoder entry" do
    plan = bounded_plan(20)
    c = config(plan)
    parent = self()
    input = "notify:" <> List.to_string(:erlang.pid_to_list(parent))
    :ok = :sys.suspend(c.task_supervisor)
    caller = spawn(fn -> send(parent, {:stalled, decode(plan, input, %{}, c)}) end)

    try do
      await_start(c.task_supervisor)
      assert_receive {:stalled, {:error, %Error{code: :cleanup_unconfirmed}}}, 2000
      refute_receive {:codec_entered, _}, 0
    after
      :ok = :sys.resume(c.task_supervisor)
      Process.exit(caller, :kill)
    end

    await_empty(c.task_supervisor)
    refute_receive {:codec_entered, _}, 0
    assert {:ok, _} = decode(plan, "value", %{}, c)
  end

  test "startup consumes the original deadline and checks policy before decoder entry" do
    for disposition <- [:expired, :revoked] do
      plan = bounded_plan(500)
      c = config(plan)
      clock = :atomics.new(1, [])
      :atomics.put(clock, 1, 100)
      {:ok, inputs} = Agent.start_link(fn -> F.inputs(plan.admission.descriptor) end)
      on_exit(fn -> if Process.alive?(inputs), do: Agent.stop(inputs) end)

      c = %{
        c
        | now: fn -> :atomics.get(clock, 1) end,
          current_inputs: fn -> Agent.get(inputs, & &1) end
      }

      parent = self()
      input = "notify:" <> List.to_string(:erlang.pid_to_list(parent))
      :ok = :sys.suspend(c.task_supervisor)
      caller = spawn(fn -> send(parent, {:gated, decode(plan, input, %{}, c)}) end)

      try do
        await_start(c.task_supervisor)

        if disposition == :expired do
          :atomics.put(clock, 1, 600)
        else
          Agent.update(inputs, fn current ->
            {:ok, policy} = Policy.new(Map.put(current.policy.value, "revision", "policy.2"))
            %{current | policy: policy}
          end)
        end

        :ok = :sys.resume(c.task_supervisor)
        expected = if disposition == :expired, do: :deadline_exceeded, else: :stale_admission
        assert_receive {:gated, {:error, %Error{code: ^expected}}}, 1000
        refute_receive {:codec_entered, _}, 0
        assert Task.Supervisor.children(c.task_supervisor) == []
      after
        :ok = :sys.resume(c.task_supervisor)
        Process.exit(caller, :kill)
      end
    end
  end

  test "owner loss during supervisor startup prevents later decoder entry" do
    plan = F.plan()
    c = config(plan)
    parent = self()
    input = "notify:" <> List.to_string(:erlang.pid_to_list(parent))
    :ok = :sys.suspend(c.task_supervisor)
    caller = spawn(fn -> decode(plan, input, %{}, c) end)

    try do
      await_start(c.task_supervisor)
      monitor = Process.monitor(caller)
      Process.exit(caller, :kill)
      assert_receive {:DOWN, ^monitor, :process, ^caller, _}, 1000
      :ok = :sys.resume(c.task_supervisor)
      await_empty(c.task_supervisor)
      refute_receive {:codec_entered, _}, 0
    after
      :ok = :sys.resume(c.task_supervisor)
      Process.exit(caller, :kill)
    end
  end

  test "expired startup can confirm cleanup when its supervisor resumes within the cleanup budget" do
    plan = bounded_plan(20)
    c = config(plan)
    parent = self()
    input = "notify:" <> List.to_string(:erlang.pid_to_list(parent))
    :ok = :sys.suspend(c.task_supervisor)
    caller = spawn(fn -> send(parent, {:resumed, decode(plan, input, %{}, c)}) end)

    try do
      await_start(c.task_supervisor)
      Process.sleep(50)
      :ok = :sys.resume(c.task_supervisor)
      assert_receive {:resumed, {:error, %Error{code: :deadline_exceeded}}}, 1000
      assert Task.Supervisor.children(c.task_supervisor) == []
      refute_receive {:codec_entered, _}, 0
    after
      :ok = :sys.resume(c.task_supervisor)
      Process.exit(caller, :kill)
    end
  end

  test "cleanup respects the admitted lower ceiling including zero" do
    for cleanup <- [0, 30] do
      plan = bounded_plan(20, cleanup)
      c = config(plan)
      expected = if cleanup == 0, do: :cleanup_unconfirmed, else: :deadline_exceeded
      assert {:error, %Error{code: ^expected}} = decode(plan, "hang", %{}, c)
      await_empty(c.task_supervisor)
    end
  end

  test "the first clock callback consumes the admitted request ceiling" do
    plan = bounded_plan(40)
    delayed = delay_first(config(plan), :now)
    assert_no_entry(plan, delayed, nil)
  end

  test "current inputs consume a shorter Context even when the clock stands still" do
    plan = bounded_plan(500)
    delayed = delay_first(config(plan), :current_inputs)
    assert_no_entry(plan, delayed, 140)
  end

  defp delay_first(config, field) do
    samples = :atomics.new(1, [])
    stationary = %{config | now: fn -> 100 end}
    original = Map.fetch!(stationary, field)

    Map.put(stationary, field, fn ->
      if :atomics.add_get(samples, 1, 1) == 1, do: Process.sleep(70)
      original.()
    end)
  end

  defp assert_no_entry(plan, config, deadline) do
    input = "notify:" <> List.to_string(:erlang.pid_to_list(self()))
    context = Context.new!(request_id: "request", deadline: deadline)

    assert {:error, %Error{code: :deadline_exceeded}} =
             Codec.decode(plan, input, %{}, context, {Beam, config})

    refute_received {:codec_entered, _}
    assert Task.Supervisor.children(config.task_supervisor) == []
    refute_received {_, :expired}
  end

  test "the VM budget also covers output admission when the supplied clock has not advanced" do
    plan = bounded_plan(200)
    c = config(plan)
    counter = :atomics.new(1, [])
    parent = self()

    c = %{
      c
      | now: fn -> 100 end,
        current_inputs: fn ->
          if :atomics.add_get(counter, 1, 1) == 3 do
            send(parent, :checking_output)
            Process.sleep(250)
          end

          F.inputs(plan.admission.descriptor)
        end
    }

    assert {:error, %Error{code: :deadline_exceeded}} = decode(plan, "value", %{}, c)
    assert_receive :checking_output, 0
    assert Task.Supervisor.children(c.task_supervisor) == []
    refute_receive {_, :expired}, 0
  end

  test "current policy is checked again at reply admission and decoder failures redact diagnostics" do
    plan = F.plan()
    c = config(plan)
    inputs = F.inputs(plan.admission.descriptor)
    {:ok, policy} = Policy.new(Map.put(inputs.policy.value, "revision", "policy.2"))
    counter = :atomics.new(1, [])

    changed = %{
      c
      | current_inputs: fn ->
          if :atomics.add_get(counter, 1, 1) == 1, do: inputs, else: %{inputs | policy: policy}
        end
    }

    assert {:error, %Error{code: :stale_admission}} = decode(plan, "value", %{}, changed)

    for input <- ["raise", "exit", "throw"] do
      assert {:error, %Error{code: :codec_unavailable} = error} = decode(plan, input, %{}, c)
      refute inspect(error) =~ "secret-canary"
    end

    for input <- ["malformed", "bad-return", "unknown-refusal"] do
      assert {:error, %Error{code: :protocol_fault}} = decode(plan, input, %{}, c)
    end

    assert {:error, %Error{code: :unsupported_format}} = decode(plan, "refusal", %{}, c)
    assert Task.Supervisor.children(c.task_supervisor) == []

    assert {:error, %Error{code: :codec_unavailable}} =
             decode(plan, "value", %{}, %{c | current_inputs: fn -> raise "secret-canary" end})
  end

  test "live worker results keep their identity without disclosing decoder data to telemetry" do
    plan = F.plan(%{"suffix" => "-configuration-canary"})
    config = config(plan)
    session = :trace.session_create(__MODULE__, self(), [])
    supervisor = config.task_supervisor

    try do
      for {module, _, _} = mfa <- [{:telemetry, :execute, 3}, {Decoder, :decode, 3}] do
        Code.ensure_loaded!(module)
        1 = :trace.function(session, mfa, true, [:local])
      end

      1 = :trace.process(session, supervisor, true, [:call, :set_on_spawn])
      caller = Task.async(fn -> observed_decodes(plan, config) end)
      1 = :trace.process(session, caller.pid, true, [:call, :set_on_spawn])
      send(caller.pid, :decode)
      [success, fault, raised] = Task.await(caller)
      assert {:ok, result} = success
      assert result.value["value"] == "input-canary-metadata-canary-configuration-canary"
      assert result.request_id == "request"
      assert result.instance_key == plan.instance_key
      assert result.descriptor_sha256 == plan.admission.descriptor.sha256
      assert result.configuration_sha256 == plan.configuration_sha256
      assert result.contract_sha256 == config.contract["sha256"]
      assert {:error, %Error{code: :protocol_fault}} = fault
      assert {:error, %Error{code: :codec_unavailable}} = raised
      refute inspect([plan, success, fault, raised], limit: :infinity) =~ "canary"
      refute :erlang.term_to_binary([fault, raised]) =~ "canary"
      assert Task.Supervisor.children(supervisor) == []
      check_observed_calls(session, caller.pid)
    after
      :trace.session_destroy(session)
    end
  end

  defp observed_decodes(plan, config) do
    receive do
      :decode -> :ok
    end

    # A positive control proves that the trace is active on the facade caller.
    :telemetry.execute([:codec_observation], %{}, %{})

    for input <- ["input-canary", "malformed", "raise"] do
      decode(plan, input, %{"suffix" => "-metadata-canary"}, config)
    end
  end

  defp check_observed_calls(session, caller) do
    ref = :trace.delivered(session, :all)
    assert_receive {:trace_delivered, :all, ^ref}, 5_000

    assert_received {:trace, ^caller, :call,
                     {:telemetry, :execute, [[:codec_observation], %{}, %{}]}}

    for input <- ["input-canary", "malformed", "raise"] do
      # Trace the actual calls in supervised children as well as the caller.
      assert_received {:trace, worker, :call, {Decoder, :decode, [^input, _, _]}}
      assert worker != caller
      refute Process.alive?(worker)
    end

    refute_received {:trace, _, :call, {:telemetry, :execute, _}}
    refute_received {:trace, _, :call, {Decoder, :decode, _}}
  end

  test "custodian loss terminates a blocked worker without exposing input in logs" do
    plan = F.plan(%{"suffix" => "configuration-canary"})
    c = config(plan)
    caller = spawn(fn -> decode(plan, "hang", %{"suffix" => "metadata-canary"}, c) end)
    worker = await_worker(c.task_supervisor)
    {:links, links} = Process.info(worker, :links)
    [custodian] = Enum.reject(links, &(&1 == c.task_supervisor))
    monitor = Process.monitor(worker)

    log =
      ExUnit.CaptureLog.capture_log(fn ->
        Process.exit(custodian, :kill)
        assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 1000
      end)

    refute log =~ "canary"
    assert Task.Supervisor.children(c.task_supervisor) == []
    Process.exit(caller, :kill)
  end

  test "deadline relay loss cancels and reaps the worker instead of waiting indefinitely" do
    plan = F.plan()
    c = config(plan)
    parent = self()
    caller = spawn(fn -> send(parent, {:relay_lost, decode(plan, "hang", %{}, c)}) end)
    worker = await_worker(c.task_supervisor)
    monitor = Process.monitor(worker)
    {:links, links} = Process.info(worker, :links)
    [custodian] = Enum.reject(links, &(&1 == c.task_supervisor))
    {:monitors, monitors} = Process.info(caller, :monitors)
    [relay] = for {:process, pid} <- monitors, pid != custodian, do: pid
    Process.exit(relay, :kill)
    assert_receive {:relay_lost, {:error, %Error{code: :enforcement_unavailable}}}, 1000
    assert_receive {:DOWN, ^monitor, :process, ^worker, _}, 1000
    assert Task.Supervisor.children(c.task_supervisor) == []
    assert {:ok, _} = decode(plan, "value", %{}, c)
  end

  defp config(plan) do
    sup = start_supervised!({Task.Supervisor, max_children: 1}, id: make_ref())

    %{
      decoder: Decoder,
      contract: plan.admission.registration.value["codec_contract"],
      task_supervisor: sup,
      current_inputs: fn -> F.inputs(plan.admission.descriptor) end,
      now: fn -> System.monotonic_time(:millisecond) end
    }
  end

  defp decode(plan, input, metadata, config) do
    Codec.decode(plan, input, metadata, Context.new!(request_id: "request"), {Beam, config})
  end

  defp call(plan) do
    {:ok, call} = Wotex.Runtime.Codec.Call.new(plan, Context.new!(request_id: "request"))
    call
  end

  defp next_plan(plan) do
    {:ok, next} = Plan.new(plan.admission, plan.configuration, F.key(2), fn _, _ -> :ok end)
    next
  end

  defp bounded_plan(milliseconds, cleanup \\ 1000) do
    d =
      F.descriptor(
        F.descriptor_map()
        |> put_in(["limits", "request_ms"], milliseconds)
        |> put_in(["limits", "shutdown_ms"], cleanup)
      )

    {:ok, admission} = Admission.new(d, F.inputs(d))
    {:ok, plan} = Plan.new(admission, %{}, F.key(), fn _, _ -> :ok end)
    plan
  end

  defp await_worker(sup, attempts \\ 100)
  defp await_worker(_, 0), do: flunk("decoder task did not start")

  defp await_worker(sup, attempts) do
    case Task.Supervisor.children(sup) do
      [pid] ->
        pid

      [] ->
        Process.sleep(5)
        await_worker(sup, attempts - 1)
    end
  end

  defp await_start(sup, attempts \\ 100)
  defp await_start(_, 0), do: flunk("supervised startup was not submitted")

  defp await_start(sup, attempts) do
    if Process.info(sup, :message_queue_len) == {:message_queue_len, 0} do
      Process.sleep(5)
      await_start(sup, attempts - 1)
    else
      :ok
    end
  end

  defp await_empty(sup, attempts \\ 100)
  defp await_empty(_, 0), do: flunk("supervised startup did not retire")

  defp await_empty(sup, attempts) do
    case Task.Supervisor.children(sup) do
      [] ->
        :ok

      _ ->
        Process.sleep(5)
        await_empty(sup, attempts - 1)
    end
  end

  defp remote_supervisor do
    name = Atom.to_string(:codec_supervisor@unavailable)
    # A literal NEW_PID_EXT with an already compiled node atom; no node is started.
    :erlang.binary_to_term(<<131, 88, 119, byte_size(name), name::binary, 1::32, 0::32, 0::32>>, [
      :safe
    ])
  end
end
