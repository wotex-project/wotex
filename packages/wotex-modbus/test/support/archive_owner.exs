# The archive consumer supplies synthetic receipts and a scripted driver.
# Nothing here opens a native executable or attests to OS enforcement.
for source <- ~w(register_codec_fixture.ex register_process_fixture.ex register_process_driver.ex) do
  Code.require_file(source, __DIR__)
end

defmodule Wotex.Modbus.ArchiveOwner do
  @moduledoc false

  alias Wotex.Modbus.{RegisterCodec, RegisterProcessDriver, RegisterProcessFixture}
  alias Wotex.Modbus.RegisterCodec.Host
  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.Wire
  alias Wotex.Runtime.Implementation.{Admission, Error, Policy}

  @configuration %{
    "registers" => 1,
    "byte_order" => "big",
    "word_order" => "big",
    "scale" => -2,
    "signed" => false
  }
  @expected %{"type" => "decimal", "coefficient" => "1234", "exponent" => -2}

  @spec run() :: :ok
  def run do
    {:ok, supervisor} = DynamicSupervisor.start_link(strategy: :one_for_one)

    try do
      original = RegisterProcessFixture.plan(@configuration)
      inputs = RegisterProcessFixture.inputs(original.admission.descriptor)
      {:ok, denied} = Policy.new(Map.put(inputs.policy.value, "security_status", "denied"))
      revoked = %{inputs | policy: denied}
      {:error, %Error{code: :security_denied}} = Admission.revalidate(original.admission, revoked)

      refuse_open(supervisor, original, revoked, 100)
      refuse_open(supervisor, original, inputs, 5_100)
      refuse_pending(supervisor, original, inputs, revoked)
      recover(supervisor)
      reject_substitution(supervisor)
    after
      Supervisor.stop(supervisor)
    end
  end

  defp refuse_open(supervisor, plan, inputs, after_admission) do
    owner = self()
    {:ok, clock} = Agent.start_link(fn -> 100 end)
    now = fn -> Agent.get(clock, & &1) end

    current = fn ->
      send(owner, {:checking, self()})

      receive do
        :continue -> inputs
      after
        2000 -> raise "admission barrier timed out"
      end
    end

    try do
      %{host: host, driver: driver} = start(supervisor, plan, current, :normal, now)
      expect({:checking, host})
      ref = Process.monitor(host)
      Agent.update(clock, fn _ -> after_admission end)
      send(host, :continue)
      expect({:DOWN, ref, :process, host, :normal})
      %{host: nil, resources: false} = GenServer.call(driver, :snapshot)
    after
      Agent.stop(clock)
    end
  end

  defp refuse_pending(supervisor, plan, inputs, revoked) do
    {:ok, current} = Agent.start_link(fn -> inputs end)

    try do
      instance = start(supervisor, plan, fn -> Agent.get(current, & &1) end, :manual_decode)
      :ok = Host.await_ready(instance.host)
      ref = Process.monitor(instance.host)
      task = Task.async(fn -> decode(instance) end)
      expect({:write, instance.driver, "decode", 1})
      :ok = Agent.update(current, fn _ -> revoked end)

      {:ok, reply} =
        Wire.encode(%{
          "v" => 1,
          "type" => "result",
          "seq" => 1,
          "request_id" => "installed",
          "value" => @expected
        })

      :ok = :sys.suspend(instance.host)

      try do
        :ok = GenServer.call(instance.driver, {:emit, {:stdout, reply}})
        peer = Task.async(fn -> decode(instance) end)
        {:error, %Error{code: :overloaded}} = Task.await(peer, 500)
        {:message_queue_len, 1} = Process.info(instance.host, :message_queue_len)
      after
        :ok = :sys.resume(instance.host)
      end

      {:error, %Error{code: :security_denied}} = Task.await(task)
      expect({:DOWN, ref, :process, instance.host, :normal})
      %{resources: false} = GenServer.call(instance.driver, :snapshot)
      reject_extra_decode(instance.driver)
    after
      Agent.stop(current)
    end
  end

  defp recover(supervisor) do
    plan = RegisterProcessFixture.plan(@configuration, generation: 2)
    approved = RegisterProcessFixture.inputs(plan.admission.descriptor)
    instance = start(supervisor, plan, fn -> approved end, :fragment)
    :ok = Host.await_ready(instance.host)
    {:ok, %{value: @expected, instance_key: %{generation: 2}}} = decode(instance)
    expect({:write, instance.driver, "decode", 1})
    verify_controls(instance)
    %{resources: false} = GenServer.call(instance.driver, :snapshot)
    reject_extra_decode(instance.driver)
  end

  defp reject_substitution(supervisor) do
    plan =
      RegisterProcessFixture.plan(@configuration, generation: 3, limits: %{"frame_bytes" => 700})

    current = RegisterProcessFixture.inputs(plan.admission.descriptor)
    i = start(supervisor, plan, fn -> current end, :manual_decode)
    :ok = Host.await_ready(i.host)
    ref = Process.monitor(i.host)

    {:error, %Error{code: :invalid_input, phase: :admission}} =
      Codec.decode(plan, :binary.copy(<<0>>, 65_536), %{}, i.context, {Host, i.host})

    reject_extra_decode(i.driver)
    task = Task.async(fn -> decode(i) end)
    expect({:write, i.driver, "decode", 1})

    {:ok, wrong} =
      Wire.encode(%{
        "v" => 1,
        "type" => "result",
        "seq" => 1,
        "request_id" => "installed",
        "value" => %{@expected | "coefficient" => "1235"}
      })

    :ok = GenServer.call(i.driver, {:emit, {:stdout, wrong}})
    {:error, %Error{code: :protocol_fault}} = Task.await(task)
    expect({:DOWN, ref, :process, i.host, :normal})
    %{resources: false} = GenServer.call(i.driver, :snapshot)
    reject_extra_decode(i.driver)
  end

  defp verify_controls(%{host: host, driver: driver}) do
    :ok = :sys.suspend(host)

    {ready, stop} =
      try do
        ready = Task.async(fn -> Host.await_ready(host) end)
        await_queue(host, 1, 500)
        stop = Task.async(fn -> Host.stop(host) end)
        await_queue(host, 2, 500)

        contenders =
          for control <- [&Host.await_ready/1, &Host.stop/1],
              _ <- 1..63,
              do: Task.async(fn -> control.(host) end)

        for result <- Task.await_many(contenders, 2000) do
          {:error, %Error{code: :overloaded}} = result
        end

        {:message_queue_len, 2} = Process.info(host, :message_queue_len)
        {ready, stop}
      after
        :ok = :sys.resume(host)
      end

    :ok = Task.await(ready)
    :ok = Task.await(stop)
    expect({:write, driver, "stop", nil})

    receive do
      {:close, ^driver, _, ms} when ms > 0 -> :ok
    after
      2000 -> raise "missing installed codec cleanup"
    end

    receive do
      {:write, ^driver, "stop", _} -> raise "repeated installed stop"
      {:close, ^driver, _, _} -> raise "repeated installed cleanup"
    after
      0 -> :ok
    end
  end

  defp await_queue(_, _, 0), do: raise("missing reserved control")

  defp await_queue(host, expected, attempts) do
    case Process.info(host, :message_queue_len) do
      {:message_queue_len, ^expected} ->
        :ok

      _ ->
        Process.sleep(1)
        await_queue(host, expected, attempts - 1)
    end
  end

  defp start(supervisor, plan, current, mode, now \\ fn -> 100 end) do
    {:ok, driver} =
      DynamicSupervisor.start_child(
        supervisor,
        {RegisterProcessDriver, %{mode: mode, observer: self()}}
      )

    profile = %{
      pid: driver,
      artifact: plan.admission.descriptor.value["artifact"],
      enforcement: plan.admission.registration.value["enforcement"],
      codec_contract: RegisterCodec.contract()
    }

    context = Context.new!(request_id: "installed")

    config = %{
      plan: plan,
      owner: self(),
      context: context,
      driver: {RegisterProcessDriver, %{profile: profile}},
      current_inputs: current,
      now: now
    }

    {:ok, host} = DynamicSupervisor.start_child(supervisor, Host.child_spec(config))
    %{host: host, driver: driver, plan: plan, context: context}
  end

  defp decode(i) do
    Codec.decode(i.plan, <<0x12, 0x34>>, %{"format" => "packed-bcd-v1"}, i.context, {Host, i.host})
  end

  defp expect(event) do
    receive do
      ^event -> :ok
    after
      2000 -> raise "missing installed codec transition"
    end
  end

  defp reject_extra_decode(driver) do
    receive do
      {:write, ^driver, "decode", _} -> raise "unexpected decoder retry"
    after
      0 -> :ok
    end
  end
end

Wotex.Modbus.ArchiveOwner.run()
