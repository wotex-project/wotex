defmodule Wotex.Modbus.RegisterProcessHostTest do
  @moduledoc false

  use ExUnit.Case, async: true
  import ExUnit.CaptureLog

  alias Wotex.Modbus.{
    RegisterCodec,
    RegisterCodecFixture,
    RegisterProcessDriver,
    RegisterProcessFixture
  }

  alias Wotex.Modbus.RegisterCodec.Host
  alias Wotex.Runtime.{Codec, Context}
  alias Wotex.Runtime.Codec.{Call, Wire}
  alias Wotex.Runtime.Implementation.{Error, Plan}

  @configuration %{
    "registers" => 1,
    "byte_order" => "big",
    "word_order" => "big",
    "scale" => -2,
    "signed" => false
  }
  @metadata %{"format" => "packed-bcd-v1"}
  @decimal %{"type" => "decimal", "coefficient" => "1234", "exponent" => -2}

  test "inadequate hello and ready budgets fail before driver acquisition" do
    for limits <- [%{"frame_bytes" => 1}, %{"queue_bytes" => 32}] do
      f = fixture(start: false, plan_options: [limits: limits])

      assert {:error, %Error{code: :enforcement_unavailable, phase: :admission}} =
               Host.start_link(f.config)

      refute_received {:claimed, _, _, _}
      refute_received {:write, _, _, _}
      refute_received {:close, _, _, _}
      refute GenServer.call(f.driver, :snapshot).resources
    end
  end

  test "the remaining supplied budget limits the wait for opened and ready" do
    for phase <- [:claim, :hello] do
      f = fixture(start: false, mode: :hold_open)

      advance = fn ->
        if phase == :claim, do: Agent.update(f.current, &%{&1 | now: 5020})
        f.config.current_inputs.()
      end

      host = start_supervised!({Host, %{f.config | current_inputs: advance}}, id: make_ref())
      waiter = Task.async(fn -> Host.await_ready(host) end)
      sync(host)
      f = %{f | host: host}

      if phase == :claim do
        delay_acceptance(f, :opened)
        refute_received {:write, _, "hello", _}
      else
        Agent.update(f.current, &%{&1 | now: 5020})
        :ok = GenServer.call(f.driver, {:mode, :manual_ready})
        emit(f, :opened)
        delay_acceptance(f, {:stdout, encoded(ready(f))})
      end

      assert {:error, %Error{code: :deadline_exceeded}} = Task.await(waiter)
      assert_received {:close, _, _, _}
      refute_received {:close, _, _, _}
      refute GenServer.call(f.driver, :snapshot).resources
    end
  end

  test "the narrowed timer expires even if the driver sends nothing" do
    f = fixture(mode: :hold_open)
    waiter = Task.async(fn -> Host.await_ready(f.host) end)
    sync(f.host)
    Agent.update(f.current, &%{&1 | now: 5020})
    GenServer.call(f.driver, {:mode, :manual_ready})
    emit(f, :opened)
    assert_receive {:write, _, "hello", _}
    assert {:ok, {:error, %Error{code: :deadline_exceeded}}} = Task.yield(waiter, 700)
    assert_received {:close, _, _, _}
    refute GenServer.call(f.driver, :snapshot).resources
  end

  test "a well-formed result must represent this exact register input" do
    for {bytes, metadata, value} <- [
          {<<0x12, 0x34>>, @metadata, %{"type" => "null"}},
          {<<0x12, 0x34>>, @metadata, %{"type" => "uint", "value" => "1234"}},
          {<<0x12, 0x34>>, @metadata, %{@decimal | "coefficient" => "-1234"}},
          {<<0x12, 0x34>>, @metadata, %{@decimal | "coefficient" => "1235"}},
          {<<0x12, 0x34>>, @metadata, %{@decimal | "exponent" => -3}},
          {<<0x12, 0x34>>, @metadata, %{@decimal | "exponent" => 32_767}},
          {<<0x12, 0x34>>, %{"format" => "other"}, @decimal},
          {<<0x12, 0x34>>, Map.put(@metadata, "x", nil), @decimal},
          {<<0x12>>, @metadata, @decimal},
          {<<0x12, 0x3A>>, @metadata, @decimal}
        ] do
      f = fixture(mode: :manual_decode)
      assert :ok == Host.await_ready(f.host)
      waiter = Task.async(fn -> decode(f, bytes, metadata) end)
      assert_receive {:write, _, "decode", 1}
      emit(f, {:stdout, encoded(reply_frame("result", 1, %{"value" => value}))})
      assert {:error, %Error{code: :protocol_fault}} = Task.await(waiter)
      assert_received {:write, _, "stop", nil}
      assert_received {:close, _, _, _}
      refute GenServer.call(f.driver, :snapshot).resources
    end
  end

  test "result checking admits leading zeros, normalization, exact sign and mixed orders" do
    for {configuration, bytes, coefficient, exponent} <- [
          {%{}, <<0, 0>>, "0", 0},
          {%{"signed" => true}, <<0, 0x0C>>, "0", 0},
          {%{}, <<0, 0x90>>, "9", -1},
          {%{"signed" => true}, <<0x10, 0x0D>>, "-1", 0},
          {%{"signed" => true}, <<0x10, 0x0C>>, "1", 0},
          {%{"registers" => 2, "byte_order" => "little"}, <<0x12, 0, 0x50, 0x34>>, "12345", -1},
          {%{"registers" => 2, "word_order" => "little"}, <<0x34, 0x50, 0, 0x12>>, "12345", -1},
          {%{"registers" => 4, "word_order" => "little", "byte_order" => "little"},
           <<0x56, 0x34, 0x12, 0x90, 0x78, 0x56, 0x34, 0x12>>, "1234567890123456", -2}
        ] do
      f = fixture(configuration: Map.merge(@configuration, configuration))
      assert :ok == Host.await_ready(f.host)
      assert {:ok, result} = decode(f, bytes)

      assert result.value == %{
               "type" => "decimal",
               "coefficient" => coefficient,
               "exponent" => exponent
             }

      assert :ok == Host.stop(f.host)
    end
  end

  test "a local frame refusal still preserves the latest accepted clock sample" do
    f = fixture(plan_options: [limits: %{"frame_bytes" => 700}])
    assert :ok == Host.await_ready(f.host)
    Agent.update(f.current, &%{&1 | now: 300})
    assert {:error, %Error{code: :invalid_input}} = decode(f, :binary.copy(<<0>>, 1000))
    Agent.update(f.current, &%{&1 | now: 200})
    assert {:error, %Error{code: :enforcement_unavailable}} = decode(f, <<0x12, 0x34>>)
    refute_received {:write, _, "decode", _}
    assert_received {:close, _, _, _}
  end

  test "a tighter frame limit rejects before expansion and leaves sequence one available" do
    f = fixture(plan_options: [limits: %{"frame_bytes" => 700}])
    assert :ok == Host.await_ready(f.host)
    trace = :trace.session_create(__MODULE__, self(), [])
    host = f.host

    try do
      1 = :trace.process(trace, host, true, [:call])
      1 = :trace.function(trace, {Base, :encode64, 1}, true, [])

      assert {:error, %Error{code: :invalid_input, phase: :admission}} =
               decode(f, :binary.copy(<<0>>, 65_536))

      ref = :trace.delivered(trace, host)
      assert_receive {:trace_delivered, ^host, ^ref}
      refute_received {:trace, ^host, :call, {Base, :encode64, _}}
      refute_received {:write, _, "decode", _}
      assert {:ok, %{value: @decimal}} = decode(f, <<0x12, 0x34>>)
      assert_receive {:trace, ^host, :call, {Base, :encode64, [<<0x12, 0x34>>]}}
      assert_received {:write, _, "decode", 1}
      assert :ok == Host.stop(host)
    after
      :trace.session_destroy(trace)
    end
  end

  test "explicit supervision, exact handshake, fragmented output and independent generations" do
    a = fixture(mode: :fragment)
    b = fixture(configuration: Map.put(@configuration, "byte_order", "little"), generation: 2)
    assert :temporary == Host.child_spec(a.config).restart
    assert :ok == Host.await_ready(a.host)
    assert :ok == Host.await_ready(b.host)
    assert {:ok, result} = decode(a, <<0x12, 0x34>>)
    assert result.value == %{"type" => "decimal", "coefficient" => "1234", "exponent" => -2}
    assert {:ok, result} = decode(b, <<0x34, 0x12>>)
    assert result.instance_key.generation == 2
    assert result.value["coefficient"] == "1234"
    assert :ok == Host.stop(a.host)
    refute GenServer.call(a.driver, :snapshot).resources
    assert {:ok, _} = decode(b, <<0x34, 0x12>>)
    assert :ok == Host.stop(b.host)
    assert_receive {:close, _, _, ms}
    assert ms in 1..1000
  end

  test "static inputs are closed and deployment profiles never choose an implicit driver" do
    f = fixture(start: false)

    for config <- [
          nil,
          %{},
          Map.put(f.config, :extra, true),
          %{f.config | owner: nil},
          %{f.config | now: 0},
          %{f.config | current_inputs: nil},
          %{f.config | driver: {String, %{}}}
        ] do
      assert {:error, %Error{code: :invalid_configuration}} = Host.start_link(config)
    end

    assert {:error, %Error{code: :incompatible_binding}} =
             Host.start_link(%{f.config | plan: RegisterCodecFixture.plan(@configuration)})

    {module, driver_config} = f.config.driver

    for profile <- [
          Map.put(driver_config.profile, :extra, true),
          Map.put(driver_config.profile, :pid, nil),
          Map.put(driver_config.profile, :artifact, %{}),
          Map.put(driver_config.profile, :codec_contract, %{})
        ] do
      assert {:error, %Error{code: :invalid_configuration}} =
               Host.start_link(%{f.config | driver: {module, %{driver_config | profile: profile}}})
    end

    for result <- [
          :raise,
          :throw,
          :exit,
          {:error, :enforcement_unavailable},
          {:error, "secret"},
          :bad
        ] do
      assert {:error, %Error{}} =
               Host.start_link(%{
                 f.config
                 | driver: {module, Map.put(driver_config, :returns, %{profile: result})}
               })
    end

    refute_receive {:claimed, _, _, _}
    assert {:error, %Error{code: :invalid_configuration}} = Host.await_ready(nil)
    assert {:error, %Error{code: :invalid_configuration}} = Host.decode(<<>>, %{}, nil, nil)
    assert {:error, %Error{code: :codec_unavailable}} = Host.stop(spawn(fn -> :ok end))
  end

  test "current admission and every enforcement guarantee are required before open" do
    for opts <- [[guarantees: ~w(immutable_deployment)], []] do
      f = fixture(start: false, plan_options: opts)
      if opts == [], do: Agent.update(f.current, &%{&1 | inputs: nil})
      {:ok, host} = Host.start_link(f.config)
      ref = Process.monitor(host)
      assert_receive {:DOWN, ^ref, :process, ^host, :normal}
      refute GenServer.call(f.driver, :snapshot).resources
      refute_receive {:claimed, _, ^host, _}
    end
  end

  test "time in the first clock callback counts before claiming the driver" do
    f = fixture(start: false, plan_options: [limits: %{"startup_ms" => 40}])
    delay_claim(f, :now)
  end

  test "time in admission counts against startup even with a stationary clock" do
    f = fixture(start: false, plan_options: [limits: %{"startup_ms" => 40}])
    delay_claim(f, :current_inputs)
  end

  test "a shorter Context bounds admission independently of the startup ceiling" do
    delay_claim(fixture(start: false, deadline: 140), :current_inputs)
  end

  defp delay_claim(f, field) do
    observer = self()
    original = Map.fetch!(f.config, field)

    callback = fn ->
      unless Process.put({__MODULE__, field}, true) do
        send(observer, {:before_claim, self()})

        receive do
          :resume -> :ok
        end
      end

      original.()
    end

    host = start_supervised!({Host, Map.put(f.config, field, callback)})
    ref = Process.monitor(host)
    assert_receive {:before_claim, ^host}, 1_000
    waiter = Task.async(fn -> Host.await_ready(host) end)
    await_queue(host, 1)
    Process.sleep(60)
    send(host, :resume)

    assert {:error, %Error{code: :codec_unavailable}} = Task.await(waiter)
    assert_receive {:DOWN, ^ref, :process, ^host, :normal}, 1_000
    refute GenServer.call(f.driver, :snapshot).resources
    refute_received {:claimed, _, _, _}
    refute_received {:write, _, _, _}
    refute_received {:close, _, _, _}
  end

  test "the post-admission clock sample must still authorize the initial claim" do
    for now <- [99, 140] do
      f = fixture(start: false, plan_options: [limits: %{"startup_ms" => 40}])

      check = fn ->
        Agent.update(f.current, &%{&1 | now: now})
        f.config.current_inputs.()
      end

      host = start_supervised!({Host, %{f.config | current_inputs: check}}, id: make_ref())
      ref = Process.monitor(host)
      assert {:error, %Error{}} = Host.await_ready(host)
      assert_receive {:DOWN, ^ref, :process, ^host, _}, 1_000
      refute GenServer.call(f.driver, :snapshot).resources
      refute_received {:claimed, _, _, _}
      refute_received {:write, _, _, _}
      refute_received {:close, _, _, _}
    end
  end

  test "a paused Host retains one readiness call and one stop while another Host works" do
    f = fixture()
    other = fixture(generation: 2)
    assert :ok == Host.await_ready(f.host)
    assert :ok == Host.await_ready(other.host)
    :ok = :sys.suspend(f.host)

    {ready, stop} =
      try do
        ready = Task.async(fn -> Host.await_ready(f.host) end)
        await_queue(f.host, 1)
        stop = Task.async(fn -> Host.stop(f.host) end)
        await_queue(f.host, 2)
        assert_overloaded(f.host, [:await_ready, :stop], 63)
        assert {:message_queue_len, 2} = Process.info(f.host, :message_queue_len)
        assert :ok = Host.await_ready(other.host)
        assert {:ok, _} = decode(other, <<0x12, 0x34>>)
        assert :ok = Host.stop(other.host)
        {ready, stop}
      after
        :ok = :sys.resume(f.host)
      end

    assert :ok = Task.await(ready)
    assert :ok = Task.await(stop)
    assert_stopped_once(f)
  end

  test "stop, readiness and decode retain independent capacity during an exchange" do
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    decoding = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    driver = f.driver
    assert_receive {:write, ^driver, "decode", 1}
    assert :ok = Host.await_ready(f.host)
    assert {:error, %Error{code: :overloaded}} = decode(f, <<0x12, 0x34>>)
    assert :ok = Host.stop(f.host)
    assert {:error, %Error{code: :instance_draining}} = Task.await(decoding)
    assert_stopped_once(f)
  end

  test "a dead readiness holder is signalled once and old notifications cannot take a later slot" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)
    old = abandoned_control(f.host, :await_ready)
    assert :ready = :sys.get_state(f.host).phase
    :ok = :sys.suspend(f.host)

    ready =
      try do
        send(f.host, {Host.Control, :await_ready, old})
        task = Task.async(fn -> Host.await_ready(f.host) end)
        await_queue(f.host, 2)
        task
      after
        :ok = :sys.resume(f.host)
      end

    assert :ok = Task.await(ready)
    assert :ok = Host.await_ready(f.host)
    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert :ok = Host.stop(f.host)
    assert_stopped_once(f)
  end

  test "contenders wake an abandoned stop without taking its reply" do
    f = fixture()
    host = f.host
    assert :ok == Host.await_ready(host)
    ref = Process.monitor(host)
    abandoned_control(host, :stop)
    assert_receive {:DOWN, ^ref, :process, ^host, :normal}, 1000
    assert_stopped_once(f)
  end

  test "a submitted stop survives caller death and a readiness call queued behind it" do
    %{host: host} = f = fixture()
    assert :ok == Host.await_ready(host)
    ref = Process.monitor(host)
    :ok = :sys.suspend(host)

    ready =
      try do
        {caller, call_ref} = spawn_monitor(fn -> Host.stop(host) end)
        await_queue(host, 1)
        Process.exit(caller, :kill)
        assert_receive {:DOWN, ^call_ref, :process, ^caller, :killed}
        assert_overloaded(host, [:stop], 32)
        assert {:message_queue_len, 1} = Process.info(host, :message_queue_len)
        waiter = Task.async(fn -> Host.await_ready(host) end)
        await_queue(host, 2)
        waiter
      after
        :ok = :sys.resume(host)
      end

    assert {:error, %Error{code: :instance_draining}} = Task.await(ready)
    assert_receive {:DOWN, ^ref, :process, ^host, :normal}, 1000
    assert_stopped_once(f)
  end

  @tag capture_log: true
  test "neither queued control can report success when the Host dies before acceptance" do
    %{host: host} = f = fixture()
    assert :ok == Host.await_ready(host)
    :ok = :sys.suspend(host)
    ready = Task.async(fn -> Host.await_ready(host) end)
    stop = Task.async(fn -> Host.stop(host) end)
    await_queue(host, 2)
    Process.exit(host, :kill)

    for task <- [ready, stop] do
      assert {:error, %Error{code: :codec_unavailable}} = Task.await(task)
    end

    refute_received {:write, _, "stop", _}
    refute_received {:close, _, _, _}
    driver = f.driver
    assert_receive {:custody_released, ^driver}, 1000
    refute GenServer.call(driver, :snapshot).resources
  end

  test "the controls never send a raw request to an unrelated process" do
    pid =
      spawn_link(fn ->
        receive do
          :finish -> :ok
        end
      end)

    try do
      for control <- [&Host.await_ready/1, &Host.stop/1] do
        assert {:error, %Error{code: :invalid_configuration}} = control.(:wrong)
        assert {:error, %Error{code: :codec_unavailable}} = control.(self())
        assert {:error, %Error{code: :codec_unavailable}} = control.(pid)
      end

      assert {:message_queue_len, 0} = Process.info(pid, :message_queue_len)
    after
      send(pid, :finish)
    end
  end

  defp abandoned_control(host, op) do
    owner = self()
    :ok = :sys.suspend(host)

    try do
      {holder, ref} = spawn_monitor(fn -> send(owner, Host.Control.reserve(host, op)) end)
      assert_receive {:ok, {^op, {^holder, _}, wake}}
      assert_receive {:DOWN, ^ref, :process, ^holder, :normal}
      assert {:message_queue_len, 0} = Process.info(host, :message_queue_len)
      assert_overloaded(host, [op], 64)
      assert {:message_queue_len, 1} = Process.info(host, :message_queue_len)
      wake
    after
      :ok = :sys.resume(host)
    end
  end

  defp await_queue(host, n, attempts \\ 500)
  defp await_queue(_, _, 0), do: flunk("controls did not reach the paused Host")

  defp await_queue(host, n, attempts) do
    case Process.info(host, :message_queue_len) do
      {:message_queue_len, ^n} ->
        :ok

      _ ->
        Process.sleep(1)
        await_queue(host, n, attempts - 1)
    end
  end

  defp assert_overloaded(host, controls, count) do
    tasks = for op <- controls, _ <- 1..count, do: Task.async(fn -> apply(Host, op, [host]) end)

    for result <- Task.await_many(tasks, 1000) do
      assert {:error, %Error{code: :overloaded}} = result
    end
  end

  defp assert_stopped_once(%{driver: driver}) do
    assert_receive {:write, ^driver, "stop", nil}
    assert_receive {:close, ^driver, _, _}
    refute_received {:write, ^driver, "stop", nil}
    refute_received {:close, ^driver, _, _}
    refute GenServer.call(driver, :snapshot).resources
  end

  test "startup waiter bounds, early output, mismatched and duplicate ready retire the generation" do
    f = fixture(mode: :hold_open)
    assert_receive {:claimed, driver, host, _}
    assert driver == f.driver and host == f.host
    assert {:error, %Error{code: :instance_not_ready}} = decode(f, <<0x12, 0x34>>)
    waiter = Task.async(fn -> Host.await_ready(f.host) end)
    sync(f.host)
    assert {:error, %Error{code: :overloaded}} = Host.await_ready(f.host)
    emit(f, {:stdout, "{"})
    assert {:error, %Error{code: :protocol_fault}} = Task.await(waiter)

    for mode <- [:wrong_ready, :double_reply, :partial_tail] do
      f = fixture(mode: :manual_ready)
      waiter = Task.async(fn -> Host.await_ready(f.host) end)
      sync(f.host)
      GenServer.call(f.driver, {:mode, mode})
      ready = ready(f)
      bytes = encoded(if(mode == :wrong_ready, do: Map.put(ready, "generation", 2), else: ready))

      bytes =
        case mode do
          :double_reply -> bytes <> bytes
          :partial_tail -> bytes <> "{"
          _ -> bytes
        end

      emit(f, {:stdout, bytes})
      assert {:error, %Error{code: :protocol_fault}} = Task.await(waiter)
    end

    f = fixture()
    assert :ok == Host.await_ready(f.host)
    ref = Process.monitor(f.host)
    emit(f, {:stdout, encoded(ready(f))})
    assert_receive {:DOWN, ^ref, :process, _, :normal}
  end

  test "correlation faults and unsolicited tails fail before success without fallback" do
    for mode <- [:wrong_seq, :wrong_request, :double_reply, :partial_tail] do
      f = fixture()
      assert :ok == Host.await_ready(f.host)
      GenServer.call(f.driver, {:mode, mode})
      assert {:error, %Error{code: :protocol_fault}} = decode(f, <<0x12, 0x34>>)
      refute GenServer.call(f.driver, :snapshot).resources
      assert_receive {:write, _, "decode", 1}
      refute_receive {:write, _, "decode", 2}
    end
  end

  test "deterministic decoder refusals keep ready and increment sequences" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)
    assert {:error, %Error{code: :invalid_input}} = decode(f, <<0xAB, 0xCD>>)

    assert {:error, %Error{code: :unsupported_format}} =
             decode(f, <<0x12, 0x34>>, %{"format" => "other"})

    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert_receive {:write, _, "decode", 1}
    assert_receive {:write, _, "decode", 2}
    assert_receive {:write, _, "decode", 3}
    assert :ok == Host.stop(f.host)
  end

  @tag capture_log: true
  test "a malformed Call with the expected field count cannot retire the owner" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)
    {:ok, call} = Call.new(f.config.plan, f.config.context)

    for missing <- [:plan, :context] do
      forged = Map.put(Map.delete(call, missing), :foreign, true)

      assert {:error, %Error{code: :invalid_configuration}} =
               Host.decode(<<1, 2>>, @metadata, forged, f.host)
    end

    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert_receive {:write, _, "decode", 1}
    assert :ok = Host.stop(f.host)
  end

  @tag capture_log: true
  test "the executor rejects malformed arguments before sending data to a suspended Host" do
    f = fixture()
    assert :ok = Host.await_ready(f.host)
    {:ok, call} = Call.new(f.config.plan, f.config.context)
    :ok = :sys.suspend(f.host)

    try do
      huge = :binary.copy("a", 65_537)

      jobs = [
        {:invalid_input, huge, @metadata, call},
        {:invalid_metadata, <<1>>, %{"key" => huge}, call},
        {:invalid_metadata, <<1>>, %{"x" => %{}}, call},
        {:invalid_configuration, <<1>>, @metadata, Map.put(call, :extra, true)}
      ]

      tasks =
        for {expected, bytes, metadata, candidate} <- jobs do
          Task.async(fn ->
            {expected, Host.decode(bytes, metadata, candidate, f.host)}
          end)
        end

      results = Task.yield_many(tasks, 1_000)
      {:messages, messages} = Process.info(f.host, :messages)
      assert Enum.count(messages, &match?({:"$gen_call", _, _}, &1)) == 0

      for {_, response} <- results do
        assert {:ok, {code, {:error, %Error{code: code, phase: :admission}}}} = response
      end
    after
      :ok = :sys.resume(f.host)
    end

    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert_receive {:write, _, "decode", 1}
    assert :ok = Host.stop(f.host)
  end

  test "a ready reply in the mailbox cannot hide competing requests behind it" do
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    first = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    bytes = encoded(reply_frame("result", 1, %{"value" => @decimal}))
    :ok = :sys.suspend(f.host)

    {results, backlog} =
      try do
        :ok = emit(f, {:stdout, bytes})
        :ok = GenServer.call(f.driver, {:mode, :normal})
        tasks = for _ <- 1..24, do: Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
        results = Task.yield_many(tasks, 250)
        {results, Process.info(f.host, :message_queue_len)}
      after
        :ok = :sys.resume(f.host)
      end

    assert {:ok, _} = Task.await(first)
    for {task, nil} <- results, do: Task.await(task)
    refute_received {:write, _, "decode", _}
    assert backlog == {:message_queue_len, 1}
    assert Enum.all?(results, &match?({_, {:ok, {:error, %Error{code: :overloaded}}}}, &1))
    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert_receive {:write, _, "decode", 2}
    assert :ok == Host.stop(f.host)
  end

  test "a paused idle owner receives at most one data call" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)
    :ok = :sys.suspend(f.host)

    {results, backlog} =
      try do
        tasks = for _ <- 1..24, do: Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
        results = Task.yield_many(tasks, 250)
        {results, Process.info(f.host, :message_queue_len)}
      after
        :ok = :sys.resume(f.host)
      end

    assert [{:ok, _}] = for({task, nil} <- results, do: Task.await(task))
    assert backlog == {:message_queue_len, 1}
    assert 23 == Enum.count(results, &match?({_, {:ok, {:error, %Error{code: :overloaded}}}}, &1))
    assert_receive {:write, _, "decode", 1}
    refute_received {:write, _, "decode", _}
    assert :ok == Host.stop(f.host)
  end

  test "time behind a paused owner counts against the first request before dispatch" do
    f = fixture(plan_options: [limits: %{"request_ms" => 40}])
    assert :ok == Host.await_ready(f.host)
    :ok = :sys.suspend(f.host)

    task =
      try do
        caller = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
        await_data(f.host, 250)
        Process.sleep(60)
        caller
      after
        :ok = :sys.resume(f.host)
      end

    assert {:error, %Error{code: :deadline_exceeded}} = Task.await(task)
    refute_received {:write, _, "decode", _}
    assert_received {:close, _, _, _}
  end

  test "a short request Context includes current admission with a stationary clock" do
    f = during_request(fn _ -> Process.sleep(70) end)
    context = Context.new!(request_id: "short", deadline: 140)

    assert {:error, %Error{code: :deadline_exceeded}} =
             Codec.decode(f.config.plan, <<0x12, 0x34>>, @metadata, context, {Host, f.host})

    refute_received {:write, _, "decode", _}
    assert_received {:close, _, _, _}
    refute GenServer.call(f.driver, :snapshot).resources
  end

  test "dispatch refuses a clock that regresses during current admission" do
    f = during_request(fn current -> Agent.update(current, &%{&1 | now: 150}) end)
    Agent.update(f.current, &%{&1 | now: 200})
    assert {:error, %Error{code: :deadline_exceeded}} = decode(f, <<0x12, 0x34>>)
    refute_received {:write, _, "decode", _}
    assert_received {:close, _, _, _}
  end

  test "only the remaining request budget reaches the driver" do
    for {deadline, now} <- [{700, 550}, {nil, 950}] do
      f = during_request(fn current -> Agent.update(current, &%{&1 | now: now}) end)
      context = Context.new!(request_id: "short", deadline: deadline)

      assert {:ok, _} =
               Codec.decode(f.config.plan, <<0x12, 0x34>>, @metadata, context, {Host, f.host})

      assert_received {:decode_budget, budget}
      assert budget in 1..150
      assert :ok == Host.stop(f.host)
    end
  end

  test "a reply cannot predate the post-admission dispatch sample" do
    f = during_request(fn current -> Agent.update(current, &%{&1 | now: 150}) end)
    GenServer.call(f.driver, {:mode, :manual_decode})
    task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    Agent.update(f.current, &%{&1 | now: 149})
    emit(f, {:stdout, encoded(reply_frame("result", 1, %{"value" => @decimal}))})
    assert {:error, %Error{code: :deadline_exceeded}} = Task.await(task)
    assert_received {:close, _, _, _}
  end

  defp during_request(change) do
    f = fixture(start: false)
    armed = :atomics.new(1, [])

    callback = fn ->
      if :atomics.exchange(armed, 1, 0) == 1, do: change.(f.current)
      f.config.current_inputs.()
    end

    host = start_supervised!({Host, %{f.config | current_inputs: callback}}, id: make_ref())
    assert :ok == Host.await_ready(host)
    :atomics.put(armed, 1, 1)
    %{f | host: host}
  end

  test "an advancing callback clock does not charge the same wait twice" do
    f = fixture(deadline: 700)
    assert :ok == Host.await_ready(f.host)
    :ok = :sys.suspend(f.host)

    task =
      try do
        caller = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
        await_data(f.host, 250)
        Process.sleep(180)
        Agent.update(f.current, &%{&1 | now: 550})
        caller
      after
        :ok = :sys.resume(f.host)
      end

    assert {:ok, _} = Task.await(task)
    assert_receive {:write, _, "decode", 1}
    assert :ok == Host.stop(f.host)
  end

  test "a live holder and a delayed retirement for the previous call cannot close the owner" do
    f = fixture()
    host = f.host
    assert :ok == Host.await_ready(host)
    {:ok, call} = Call.new(f.config.plan, f.config.context)
    parent = self()

    {holder, ref} =
      spawn_monitor(fn ->
        {:ok, ticket} = Host.Slot.reserve(host)
        send(host, {Host.Slot, ticket})
        reply = GenServer.call(host, {ticket, <<0x12, 0x34>>, @metadata, call})
        send(parent, {ticket, reply})
      end)

    assert_receive {{:decode, ^holder, _, _} = ticket, {:ok, _}}, 1_000
    assert_receive {:DOWN, ^ref, :process, ^holder, :normal}, 1_000
    assert_receive {:write, _, "decode", 1}
    send(host, {Host.Slot, ticket})
    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert_receive {:write, _, "decode", 2}
    assert :ok == Host.stop(host)
  end

  test "a burst of short-lived contenders signals an abandoned reservation only once" do
    f = fixture()
    host = f.host
    assert :ok == Host.await_ready(host)
    monitor = Process.monitor(host)
    parent = self()
    :ok = :sys.suspend(host)

    backlog =
      try do
        {holder, ref} = spawn_monitor(fn -> send(parent, Host.Slot.reserve(host)) end)
        assert_receive {:ok, {:decode, ^holder, _, _}}
        assert_receive {:DOWN, ^ref, :process, ^holder, :normal}

        for _ <- 1..24 do
          {caller, call_ref} =
            spawn_monitor(fn -> send(parent, {self(), Host.Slot.reserve(host)}) end)

          assert_receive {^caller, {:error, :overloaded}}
          assert_receive {:DOWN, ^call_ref, :process, ^caller, :normal}
        end

        Process.info(host, :message_queue_len)
      after
        :ok = :sys.resume(host)
      end

    assert backlog == {:message_queue_len, 1}
    assert_receive {:DOWN, ^monitor, :process, ^host, :normal}, 1_000
    assert_received {:close, _, _, _}
    refute_received {:write, _, "decode", _}
    refute GenServer.call(f.driver, :snapshot).resources
  end

  test "a caller lost between reservation and submission never hands its slot to new work" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)
    parent = self()
    host = f.host
    monitor = Process.monitor(host)

    {caller, caller_ref} =
      spawn_monitor(fn ->
        send(parent, Host.Slot.reserve(host))
      end)

    assert_receive {:ok, {:decode, ^caller, _, _}}
    assert_receive {:DOWN, ^caller_ref, :process, ^caller, :normal}
    assert {:error, %Error{code: :overloaded}} = decode(f, <<0x12, 0x34>>)
    assert_receive {:DOWN, ^monitor, :process, ^host, :normal}, 1_000
    assert_received {:close, _, _, _}
    refute_received {:write, _, "decode", _}
    refute GenServer.call(f.driver, :snapshot).resources
    assert {:error, %Error{code: :codec_unavailable}} = decode(f, <<0x12, 0x34>>)
  end

  defp await_data(_, 0), do: flunk("request did not reach the paused owner")

  defp await_data(pid, attempts) do
    case Process.info(pid, :message_queue_len) do
      {:message_queue_len, 1} ->
        :ok

      _ ->
        Process.sleep(1)
        await_data(pid, attempts - 1)
    end
  end

  test "one active request, no queue, exact Plan and sequence exhaustion" do
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    assert {:error, %Error{code: :overloaded}} = decode(f, <<0x12, 0x34>>)
    emit(f, {:stdout, encoded(reply_frame("result", 1, %{"value" => @decimal}))})
    assert {:ok, _} = Task.await(task)

    {:ok, newer} =
      Call.new(
        RegisterProcessFixture.plan(@configuration, generation: 2),
        Context.new!(request_id: "request")
      )

    assert {:error, %Error{code: :stale_generation}} = Host.decode(<<>>, @metadata, newer, f.host)

    {:ok, other} =
      Plan.new(
        f.config.plan.admission,
        Map.put(@configuration, "scale", 0),
        f.config.plan.instance_key,
        &RegisterCodec.validate_configuration/2
      )

    {:ok, other} = Call.new(other, Context.new!(request_id: "request"))
    assert {:error, %Error{code: :correlation_failed}} = Host.decode(<<>>, @metadata, other, f.host)

    assert {:error, %Error{code: :invalid_configuration}} =
             Host.decode(<<>>, @metadata, nil, f.host)

    assert {:error, %Error{code: :invalid_input}} = decode(f, String.duplicate("x", 65_537))
    :sys.replace_state(f.host, &%{&1 | seq: 9_007_199_254_740_992})
    assert {:error, %Error{code: :codec_unavailable}} = decode(f, <<0x12, 0x34>>)
    refute_receive {:write, _, "decode", 2}
  end

  test "deadline equality, backward clocks and current admission refuse late results" do
    for change <- [:deadline, :backwards, :admission] do
      f = fixture(mode: :manual_decode, deadline: 200)
      assert :ok == Host.await_ready(f.host)
      task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
      assert_receive {:write, _, "decode", 1}

      case change do
        :deadline -> Agent.update(f.current, &%{&1 | now: 200})
        :backwards -> Agent.update(f.current, &%{&1 | now: 99})
        :admission -> Agent.update(f.current, &%{&1 | inputs: nil})
      end

      emit(f, {:stdout, encoded(reply_frame("result", 1, %{"value" => @decimal}))})
      assert {:error, %Error{code: code}} = Task.await(task)
      assert code in [:deadline_exceeded, :invalid_admission_inputs]
    end

    f = fixture(mode: :manual_decode, plan_options: [limits: %{"request_ms" => 20}])
    assert :ok == Host.await_ready(f.host)
    assert {:error, %Error{code: :deadline_exceeded}} = decode(f, <<0x12, 0x34>>)
    refute GenServer.call(f.driver, :snapshot).resources
  end

  test "hello cannot move backwards from the claim sample" do
    f = fixture(mode: :hold_open, start: false)
    samples = start_supervised!({Agent, fn -> [100, 105, 104, 106, 107] end})
    now = fn -> Agent.get_and_update(samples, fn [head | tail] -> {head, tail} end) end
    host = start_supervised!({Host, %{f.config | now: now}})
    waiter = Task.async(fn -> Host.await_ready(host) end)
    sync(host)
    emit(f, :opened)
    assert {:error, %Error{code: :deadline_exceeded}} = Task.await(waiter)
    assert_received {:claimed, _, ^host, _}
    refute_received {:write, _, "hello", _}
    assert_received {:write, _, "stop", nil}
    assert_received {:close, _, _, _}
    refute_received {:close, _, _, _}
  end

  test "ready cannot move backwards from hello even if it is later than startup" do
    f = fixture(mode: :hold_open, start: false)
    samples = start_supervised!({Agent, fn -> [100, 102, 105, 104, 106, 107] end})
    now = fn -> Agent.get_and_update(samples, fn [head | tail] -> {head, tail} end) end
    host = start_supervised!({Host, %{f.config | now: now}})
    waiter = Task.async(fn -> Host.await_ready(host) end)
    sync(host)
    GenServer.call(f.driver, {:mode, :manual_ready})
    emit(f, :opened)
    emit(f, {:stdout, encoded(ready(f))})
    assert {:error, %Error{code: :deadline_exceeded}} = Task.await(waiter)
    assert_received {:write, _, "stop", nil}
    assert_received {:close, _, _, _}
    refute_received {:write, _, "decode", _}
  end

  test "a DateTime regression below one millisecond cannot authorize another request" do
    f = fixture(start: false)
    now = ~U[2026-10-08 00:00:00.500001Z]
    Agent.update(f.current, &%{&1 | now: now})
    host = start_supervised!({Host, f.config})
    assert :ok == Host.await_ready(host)
    Agent.update(f.current, &%{&1 | now: DateTime.add(now, -1, :microsecond)})
    assert {:error, %Error{}} = decode(%{f | host: host}, <<0x12, 0x34>>)
    refute_received {:write, _, "decode", _}
    assert_received {:close, _, _, _}
  end

  test "a queued valid result cannot outlive the local timer with a stationary supplied clock" do
    f = fixture(mode: :manual_decode, plan_options: [limits: %{"request_ms" => 100}])
    assert :ok == Host.await_ready(f.host)
    waiter = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    bytes = encoded(reply_frame("result", 1, %{"value" => @decimal}))
    delay_acceptance(f, {:stdout, bytes})
    assert {:error, %Error{code: :deadline_exceeded}} = Task.await(waiter)
    assert_received {:close, _, _, _}
    refute_received {:write, _, "decode", _}
  end

  test "the local timer also bounds ready and cleanup confirmation" do
    f = fixture(mode: :manual_ready, plan_options: [limits: %{"startup_ms" => 100}])
    waiter = Task.async(fn -> Host.await_ready(f.host) end)
    sync(f.host)
    delay_acceptance(f, {:stdout, encoded(ready(f))})
    assert {:error, %Error{code: :deadline_exceeded}} = Task.await(waiter)

    f = fixture(cleanup: :hang, plan_options: [limits: %{"shutdown_ms" => 100}])
    assert :ok == Host.await_ready(f.host)
    stop = Task.async(fn -> Host.stop(f.host) end)
    driver = f.driver
    assert_receive {:close, ^driver, _, ms}
    assert ms in 1..100
    delay_acceptance(f, {:closed, :confirmed_local})
    assert {:error, %Error{code: :cleanup_unconfirmed}} = Task.await(stop)
  end

  test "stop dispatch consumes the same elapsed budget as driver cleanup" do
    %{host: host, driver: driver} = fixture()
    assert :ok == Host.await_ready(host)
    trace = :trace.session_create(__MODULE__, self(), [])
    :ok = :sys.suspend(driver)

    stop =
      try do
        1 = :trace.process(trace, host, true, [:send])
        stop = Task.async(fn -> Host.stop(host) end)

        assert_receive {:trace, ^host, :send, {:"$gen_call", _, {:write, _, bytes}}, ^driver}
        assert bytes == encoded(%{"v" => 1, "type" => "stop"})
        Process.sleep(40)
        stop
      after
        :sys.resume(driver)
        :trace.session_destroy(trace)
      end

    assert :ok = Task.await(stop)
    assert_received {:close, ^driver, _, remaining}
    assert remaining in 1..965
    refute_received {:close, ^driver, _, _}
  end

  defp delay_acceptance(f, event) do
    # Deliver the valid message first, then let its timer fire behind it.
    :ok = :sys.suspend(f.host)

    try do
      :ok = emit(f, event)
      Process.sleep(120)
    after
      :ok = :sys.resume(f.host)
    end
  end

  test "an owner lost behind an already delivered result still retires that generation" do
    owner = spawn(fn -> Process.sleep(:infinity) end)
    on_exit(fn -> Process.exit(owner, :kill) end)
    f = fixture(owner: owner, mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    bytes = encoded(reply_frame("result", 1, %{"value" => @decimal}))
    :ok = :sys.suspend(f.host)

    try do
      :ok = emit(f, {:stdout, bytes})
      lost = Process.monitor(owner)
      Process.exit(owner, :kill)
      assert_receive {:DOWN, ^lost, :process, ^owner, :killed}
    after
      :sys.resume(f.host)
    end

    assert {:error, %Error{code: :owner_lost}} = Task.await(task)
    assert_received {:write, _, "stop", nil}
    assert_received {:close, _, _, _}
    refute_received {:write, _, "decode", _}
    refute_received {:close, _, _, _}
  end

  test "queued results cannot outlive the pending caller or the configured driver" do
    for role <- [:caller, :driver] do
      f = fixture(mode: :manual_decode)
      assert :ok == Host.await_ready(f.host)
      observer = self()
      monitor = Process.monitor(f.host)

      caller =
        spawn(fn ->
          result = decode(f, <<0x12, 0x34>>)
          send(observer, {:result, self(), result})
        end)

      assert_receive {:write, _, "decode", 1}
      bytes = encoded(reply_frame("result", 1, %{"value" => @decimal}))
      :ok = :sys.suspend(f.host)

      try do
        :ok = emit(f, {:stdout, bytes})
        pid = if role == :caller, do: caller, else: f.driver
        lost = Process.monitor(pid)
        Process.exit(pid, :kill)
        assert_receive {:DOWN, ^lost, :process, ^pid, :killed}
      after
        :sys.resume(f.host)
      end

      assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1_000

      if role == :driver do
        assert_receive {:result, ^caller, {:error, %Error{code: :cleanup_unconfirmed}}}
      else
        refute_received {:result, ^caller, _}
        assert_received {:write, _, "stop", nil}
        assert_received {:close, _, _, _}
      end
    end
  end

  test "loss during the initial admission callback cannot open the driver" do
    owner = spawn(fn -> Process.sleep(:infinity) end)
    on_exit(fn -> Process.exit(owner, :kill) end)
    f = fixture(owner: owner, start: false)
    observer = self()

    check = fn ->
      send(observer, {:admitting, self()})

      receive do
        :resume -> f.config.current_inputs.()
      end
    end

    host = start_supervised!({Host, %{f.config | current_inputs: check}})
    monitor = Process.monitor(host)
    assert_receive {:admitting, ^host}
    lost = Process.monitor(owner)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^lost, :process, ^owner, :killed}
    send(host, :resume)
    assert_receive {:DOWN, ^monitor, :process, ^host, :normal}, 1_000
    refute_received {:claimed, _, _, _}
    refute_received {:write, _, _, _}
    refute_received {:close, _, _, _}
  end

  test "all loss notifications require the installed monitor and its actual process" do
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    state = :sys.get_state(f.host)

    for ref <- [state.owner_ref, state.driver_ref, state.pending.monitor] do
      send(f.host, {:DOWN, ref, :process, f.host, :normal})
    end

    bytes = encoded(reply_frame("result", 1, %{"value" => @decimal}))
    emit(f, {:stdout, bytes})
    assert {:ok, %{value: @decimal}} = Task.await(task)
    assert :ok = Host.stop(f.host)
  end

  test "caller loss and consumer owner loss retire opened and partially opened resources" do
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    caller = spawn(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    ref = Process.monitor(f.host)
    Process.exit(caller, :kill)
    assert_receive {:DOWN, ^ref, :process, _, :normal}
    refute GenServer.call(f.driver, :snapshot).resources

    for mode <- [:hold_open, :normal] do
      owner =
        spawn(fn ->
          receive do
            :stop -> :ok
          end
        end)

      f = fixture(mode: mode, owner: owner)
      assert_receive {:claimed, _, _, _}
      if mode == :normal, do: assert(:ok == Host.await_ready(f.host))
      ref = Process.monitor(f.host)
      Process.exit(owner, :kill)
      assert_receive {:DOWN, ^ref, :process, _, :normal}
      refute GenServer.call(f.driver, :snapshot).resources
    end
  end

  @tag capture_log: true
  test "independent scripted custody survives forced host death, driver death is unconfirmed" do
    f = fixture(mode: :hold_open)
    assert_receive {:claimed, _, _, _}
    Process.unlink(f.host)
    Process.exit(f.host, :kill)
    assert_receive {:custody_released, _}
    refute GenServer.call(f.driver, :snapshot).resources
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)
    task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
    assert_receive {:write, _, "decode", 1}
    Process.exit(f.driver, :kill)
    assert {:error, %Error{code: :cleanup_unconfirmed}} = Task.await(task)
  end

  test "stop drains once, hung or refused cleanup never reports confirmation" do
    for cleanup <- [:unconfirmed, :hang] do
      f =
        fixture(
          cleanup: cleanup,
          mode: :manual_decode,
          plan_options: [limits: %{"shutdown_ms" => 20}]
        )

      assert :ok == Host.await_ready(f.host)
      pending = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
      assert_receive {:write, _, "decode", 1}
      stop = Task.async(fn -> Host.stop(f.host) end)
      assert_receive {:close, _, _, ms}
      assert ms in 1..20

      if cleanup == :hang do
        assert {:error, %Error{code: :instance_draining}} = decode(f, <<0x12, 0x34>>)
        assert {:error, %Error{code: :overloaded}} = Host.stop(f.host)
        assert {:error, %Error{code: :instance_draining}} = Host.await_ready(f.host)
        emit(f, {:stdout, "discard-secret"})
      end

      assert {:error, %Error{code: :cleanup_unconfirmed}} = Task.await(pending)
      assert {:error, %Error{code: :cleanup_unconfirmed}} = Task.await(stop)
      assert_receive {:write, _, "stop", nil}
      refute_receive {:close, _, _, _}
    end
  end

  test "stderr is bounded and discarded, foreign channels never enter framing" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)
    send(f.host, {:wotex_modbus_codec, make_ref(), {:stdout, String.duplicate("x", 300_000)}})
    send(f.host, :unrelated)
    emit(f, {:stdout, <<>>})
    emit(f, {:stderr, String.duplicate("x", 4096)})
    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    ref = Process.monitor(f.host)
    emit(f, {:stderr, "x"})
    assert_receive {:DOWN, ^ref, :process, _, :normal}
    refute GenServer.call(f.driver, :snapshot).resources
  end

  test "inspection, status, callback exceptions and protocol faults expose no secret canaries" do
    log =
      capture_log(fn ->
        f = fixture(driver_secret: "configuration-secret-canary")
        assert :ok == Host.await_ready(f.host)
        refute inspect(Host.child_spec(f.config)) =~ "configuration-secret-canary"
        refute inspect(:sys.get_status(f.host)) =~ "configuration-secret-canary"
        GenServer.call(f.driver, {:mode, :manual_decode})
        task = Task.async(fn -> decode(f, "input-secret-canary") end)
        assert_receive {:write, _, "decode", 1}
        emit(f, {:stderr, "stderr-secret-canary"})
        emit(f, {:stdout, "{\"diagnostic\":\"output-secret-canary\"}\n"})
        assert {:error, %Error{code: :protocol_fault} = error} = Task.await(task)
        refute inspect(error) =~ "secret-canary"

        for result <- [:raise, :throw, :exit, {:error, "driver-secret-canary"}, :bad] do
          f = fixture(returns: %{write: result})
          ref = Process.monitor(f.host)
          assert_receive {:DOWN, ^ref, :process, _, :normal}
        end
      end)

    refute log =~ "secret-canary"
  end

  test "reference widths, byte orders, signed values and scale extrema cross the host unchanged" do
    for width <- 1..4, byte <- ~w(big little), word <- ~w(big little) do
      config =
        Map.merge(@configuration, %{
          "registers" => width,
          "byte_order" => byte,
          "word_order" => word
        })

      words =
        for <<a, b <- :binary.copy(<<0x12, 0x34>>, width)>>,
          do: if(byte == "big", do: <<a, b>>, else: <<b, a>>)

      words = if word == "big", do: words, else: Enum.reverse(words)
      input = IO.iodata_to_binary(words)
      f = fixture(configuration: config)
      assert :ok == Host.await_ready(f.host)
      assert {:ok, result} = decode(f, input)

      assert result.value == %{
               "type" => "decimal",
               "coefficient" => String.duplicate("1234", width),
               "exponent" => -2
             }

      assert :ok == Host.stop(f.host)
    end

    for scale <- [-32_768, 32_767], {sign, coefficient} <- [{12, "123"}, {13, "-123"}] do
      f = fixture(configuration: Map.merge(@configuration, %{"signed" => true, "scale" => scale}))
      assert :ok == Host.await_ready(f.host)
      assert {:ok, result} = decode(f, <<0x12, 3::4, sign::4>>)

      assert result.value == %{
               "type" => "decimal",
               "coefficient" => coefficient,
               "exponent" => scale
             }

      assert {:error, %Error{code: :unsupported_value}} = decode(f, <<0, 0x0D>>)
      assert :ok == Host.stop(f.host)
    end
  end

  test "decode dispatch validates current admission, clocks, frame ceilings and metadata" do
    for changed <- [nil, :backwards, :mismatch, :invalid_clock, :expired] do
      f = fixture(deadline: 200)
      assert :ok == Host.await_ready(f.host)

      case changed do
        nil -> Agent.update(f.current, &%{&1 | inputs: nil})
        :backwards -> Agent.update(f.current, &%{&1 | now: 99})
        :mismatch -> Agent.update(f.current, &%{&1 | now: ~U[2026-10-08 00:00:00Z]})
        :invalid_clock -> Agent.update(f.current, &%{&1 | now: :invalid})
        :expired -> Agent.update(f.current, &%{&1 | now: 200})
      end

      assert {:error, %Error{}} = decode(f, <<0x12, 0x34>>)
      assert_receive {:close, _, _, _}
      refute_receive {:write, _, "decode", _}
    end

    f = fixture(plan_options: [limits: %{"frame_bytes" => 700}])
    assert :ok == Host.await_ready(f.host)
    assert {:error, %Error{code: :invalid_input}} = decode(f, :binary.copy(<<0>>, 1000))
    assert {:ok, _} = decode(f, <<0x12, 0x34>>)

    assert {:error, %Error{code: :invalid_metadata, phase: :admission}} =
             Host.decode(<<0>>, nil, Call.new(f.config.plan, f.config.context) |> elem(1), f.host)

    assert :ok == Host.stop(f.host)
  end

  test "DateTime deadlines, startup expiry and unknown messages fail closed" do
    now = ~U[2026-10-08 00:00:00Z]
    f = fixture(start: false, deadline: DateTime.add(now, 1, :second))
    Agent.update(f.current, &%{&1 | now: now})
    host = start_supervised!({Host, f.config}, id: make_ref())
    assert :ok == Host.await_ready(host)
    assert {:ok, _} = decode(%{f | host: host}, <<0x12, 0x34>>)
    assert :ok == Host.stop(host)
    f = fixture(mode: :hold_open, plan_options: [limits: %{"startup_ms" => 20}])
    assert {:error, %Error{code: :deadline_exceeded}} = Host.await_ready(f.host)

    for event <- [:opened, {:stderr, nil}, {:failed, "foreign-secret"}, :exited] do
      f = fixture()
      assert :ok == Host.await_ready(f.host)
      ref = Process.monitor(f.host)
      emit(f, event)
      assert_receive {:DOWN, ^ref, :process, _, :normal}
      refute GenServer.call(f.driver, :snapshot).resources
    end
  end

  test "four fixed refusals preserve readiness and stale timers cannot retire an idle instance" do
    f = fixture(mode: :manual_decode)
    assert :ok == Host.await_ready(f.host)

    for {code, seq} <-
          Enum.with_index(~w(invalid_input unsupported_format unsupported_value output_limit), 1) do
      task = Task.async(fn -> decode(f, <<0x12, 0x34>>) end)
      assert_receive {:write, _, "decode", ^seq}
      emit(f, {:stdout, encoded(reply_frame("refusal", seq, %{"code" => code}))})
      assert {:error, %Error{} = error} = Task.await(task)
      assert Atom.to_string(error.code) == code
      assert :ok == Host.await_ready(f.host)
    end

    send(f.host, {:timeout, make_ref()})
    assert {:error, %Error{code: :invalid_input}} = GenServer.call(f.host, :unexpected)
    assert :ok == Host.stop(f.host)
  end

  test "shared driver claims and callback failures cannot clean another owner's resources" do
    f = fixture()
    assert :ok == Host.await_ready(f.host)

    {:ok, second} =
      Host.start_link(%{
        f.config
        | plan: RegisterProcessFixture.plan(@configuration, generation: 2)
      })

    ref = Process.monitor(second)
    assert_receive {:DOWN, ^ref, :process, ^second, :normal}
    assert GenServer.call(f.driver, :snapshot).resources
    assert {:ok, _} = decode(f, <<0x12, 0x34>>)
    assert :ok == Host.stop(f.host)

    for result <- [
          :raise,
          :throw,
          :exit,
          {:error, :artifact_unverified},
          {:error, :enforcement_unavailable},
          {:error, :startup_failed},
          {:error, :codec_unavailable},
          {:error, :overloaded},
          {:error, :cleanup_unconfirmed},
          {:error, "secret"},
          :bad
        ] do
      f = fixture(returns: %{open: result})
      ref = Process.monitor(f.host)
      assert_receive {:DOWN, ^ref, :process, _, :normal}
      refute GenServer.call(f.driver, :snapshot).resources
    end

    for result <- [:raise, {:error, :cleanup_unconfirmed}, :bad] do
      f = fixture(returns: %{close: result})
      assert :ok == Host.await_ready(f.host)
      assert {:error, %Error{code: :cleanup_unconfirmed}} = Host.stop(f.host)
    end
  end

  test "the public Host emits complete, byte-preserving reference exchanges" do
    [signed, reversed] = Wotex.Modbus.RegisterTranscript.capture()
    assert length(signed) == 7
    assert length(reversed) == 5
    refute hd(signed) == hd(reversed)
  end

  defp fixture(opts \\ []) do
    plan =
      RegisterProcessFixture.plan(
        Keyword.get(opts, :configuration, @configuration),
        Keyword.merge(Keyword.get(opts, :plan_options, []), Keyword.take(opts, [:generation]))
      )

    driver =
      start_supervised!(
        {RegisterProcessDriver,
         %{
           observer: self(),
           mode: Keyword.get(opts, :mode, :normal),
           cleanup: Keyword.get(opts, :cleanup, :confirmed_local)
         }},
        id: make_ref(),
        restart: :temporary
      )

    inputs =
      RegisterProcessFixture.inputs(plan.admission.descriptor, Keyword.get(opts, :plan_options, []))

    current = start_supervised!({Agent, fn -> %{inputs: inputs, now: 100} end}, id: make_ref())

    profile = %{
      pid: driver,
      artifact: plan.admission.descriptor.value["artifact"],
      enforcement: plan.admission.registration.value["enforcement"],
      codec_contract: RegisterCodec.contract()
    }

    context = Context.new!(request_id: "request", deadline: Keyword.get(opts, :deadline))

    config = %{
      plan: plan,
      context: context,
      driver:
        {RegisterProcessDriver,
         %{
           profile: profile,
           secret: Keyword.get(opts, :driver_secret),
           returns: Keyword.get(opts, :returns, %{})
         }},
      current_inputs: fn -> Agent.get(current, & &1.inputs) end,
      now: fn -> Agent.get(current, & &1.now) end,
      owner: Keyword.get(opts, :owner, self())
    }

    host =
      if Keyword.get(opts, :start, true),
        do: start_supervised!({Host, config}, id: make_ref()),
        else: nil

    %{config: config, current: current, driver: driver, host: host}
  end

  defp decode(f, input, metadata \\ @metadata),
    do: Codec.decode(f.config.plan, input, metadata, f.config.context, {Host, f.host})

  defp emit(f, event), do: GenServer.call(f.driver, {:emit, event})
  defp sync(host), do: sync(host, 1000)

  defp sync(host, attempts) when attempts > 0 do
    case :sys.get_state(host).ready_waiter do
      nil ->
        Process.sleep(1)
        sync(host, attempts - 1)

      _ ->
        :ok
    end
  end

  defp sync(_, 0), do: flunk("startup waiter was not registered")

  defp ready(f) do
    assert_receive {:write, driver, "hello", nil}
    assert driver == f.driver

    GenServer.call(f.driver, :snapshot).hello
    |> Map.delete("configuration")
    |> Map.put("type", "ready")
  end

  defp encoded(frame) do
    {:ok, bytes} = Wire.encode(frame)
    bytes
  end

  defp reply_frame(type, seq, values),
    do: Map.merge(%{"v" => 1, "type" => type, "seq" => seq, "request_id" => "request"}, values)
end
