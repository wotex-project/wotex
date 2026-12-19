defmodule Wotex.BLE.NativeStartupTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.BLE
  alias Wotex.BLE.{BlueZ, Error, Peer, StartupBarrier}
  alias Wotex.BLE.BlueZ.{Connection, Options}

  @root Path.expand("../../..", __DIR__)

  setup_all do
    compiler = System.find_executable("cc") || flunk("native startup tests require C11")

    directory =
      Path.join(
        System.tmp_dir!(),
        "wotex-ble-beam-startup-#{System.pid()}-#{System.unique_integer([:positive])}"
      )

    File.mkdir!(directory)
    on_exit(fn -> File.rm_rf!(directory) end)

    guardian =
      compile!(compiler, Path.join(@root, "priv/bluez/native/custody.c"), directory, "custody")

    executable =
      compile!(compiler, Path.join(@root, "test/native/beam_startup_sdk.c"), directory, "sdk")

    slow = Path.join(directory, "slow-sdk")
    {:ok, file} = File.open(slow, [:write, :binary, :raw])
    {:ok, 67_108_863} = :file.position(file, 67_108_863)
    :ok = :file.write(file, <<0>>)
    :ok = File.close(file)
    :ok = File.chmod(slow, 0o700)

    {:ok, peer} =
      Peer.new(%{
        adapter: "/org/bluez/hci0",
        address: "AA:BB:CC:DD:EE:FF",
        address_type: :random
      })

    selectors = [
      executable: executable,
      executable_sha256: digest(executable),
      guardian: guardian,
      guardian_sha256: digest(guardian)
    ]

    {:ok,
     options:
       [
         client: BlueZ,
         lifecycle: :persistent,
         peer: peer,
         connection: :borrowed,
         bus_address: "unix:path=/tmp/wotex-ble-native-test",
         timeout: 2000
       ] ++ selectors,
     marker: executable <> ".started",
     slow: slow}
  end

  test "WBL-B01 WBL-B02 BEAM verifies both artifacts before guardian-owned startup", context do
    assert {:ok, session} = BLE.connect(context.options)
    assert File.read!(context.marker) == "started\n"

    state = :sys.get_state(session.handle.pid)
    assert state.options.backend == :bluez_native
    assert state.status == :ready
    assert String.match?(state.session_generation, ~r/\A[0-9a-f]{32}\z/)

    monitor = Process.monitor(session.handle.pid)
    assert :ok = BLE.disconnect(session)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 100
  end

  test "WBL-B02 native reports return exact owner-admitted cumulative credit", context do
    assert {:ok, session} = BLE.connect(context.options)

    assert {:ok, subscription} =
             BLE.subscribe(session, %{address: target(), max_queue_length: 2})

    reference = subscription.reference
    assert_receive {:wotex_ble, ^reference, {:ok, <<1>>, metadata}}, 1000
    assert_receive {:wotex_ble, ^reference, {:ok, <<2>>, ^metadata}}, 1000

    eventually(fn ->
      state = :sys.get_state(session.handle.pid)
      state.report_flow.records == %{} and state.report_flow.acknowledged_sequence == 2
    end)

    assert :ok = BLE.unsubscribe(session, subscription)

    state = :sys.get_state(session.handle.pid)
    assert state.subscriptions == %{}
    assert state.report_flow.streams == %{}
    assert state.report_flow.records == %{}
    assert :ok = BLE.disconnect(session)
  end

  test "WBL-B02 native terminal control retires one stream without closing the session", context do
    assert {:ok, session} = BLE.connect(context.options)

    assert {:ok, subscription} =
             BLE.subscribe(session, %{address: target(), max_queue_length: 2})

    reference = subscription.reference
    assert_receive {:wotex_ble, ^reference, {:ok, <<1>>, _}}, 1000
    assert_receive {:wotex_ble, ^reference, {:ok, <<2>>, _}}, 1000

    eventually(fn ->
      :sys.get_state(session.handle.pid).report_flow.records == %{}
    end)

    state = :sys.get_state(session.handle.pid)
    monitor = Process.monitor(subscription.pid)

    terminal = %{
      "version" => 1,
      "session_generation" => state.session_generation,
      "subscription_id" => "1",
      "generation" => 1,
      "event" => "error",
      "value" => nil,
      "metadata" => %{"error" => %{"code" => "subscription_lost"}}
    }

    send(state.handle.pid, {state.port, {:data, {:eol, Jason.encode!(terminal)}}})
    assert_receive {:wotex_ble, ^reference, {:error, %Error{code: :subscription_lost}}}, 1000
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000

    eventually(fn -> :sys.get_state(session.handle.pid).subscriptions == %{} end)
    assert Process.alive?(session.handle.pid)
    assert :ok = BLE.disconnect(session)
  end

  test "WBL-B02 forged native flow frames close the exact generation", context do
    for forged <- [
          fn generation ->
            %{"version" => 1, "session_generation" => generation, "event" => "unknown"}
          end,
          fn generation ->
            %{
              "version" => 1,
              "session_generation" => generation,
              "report_sequence" => 1,
              "subscription_id" => "99"
            }
          end
        ] do
      assert {:ok, session} = BLE.connect(context.options)
      state = :sys.get_state(session.handle.pid)
      monitor = Process.monitor(session.handle.pid)
      frame = forged.(state.session_generation)
      send(state.handle.pid, {state.port, {:data, {:eol, Jason.encode!(frame)}}})
      assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
    end

    assert {:ok, session} = BLE.connect(context.options)

    assert {:ok, subscription} =
             BLE.subscribe(session, %{address: target(), max_queue_length: 2})

    reference = subscription.reference
    assert_receive {:wotex_ble, ^reference, {:ok, <<1>>, metadata}}, 1000
    assert_receive {:wotex_ble, ^reference, {:ok, <<2>>, ^metadata}}, 1000
    state = :sys.get_state(session.handle.pid)
    monitor = Process.monitor(session.handle.pid)

    wrong_generation =
      if state.session_generation == String.duplicate("a", 32),
        do: String.duplicate("b", 32),
        else: String.duplicate("a", 32)

    forged = %{
      "version" => 1,
      "session_generation" => wrong_generation,
      "report_sequence" => 3,
      "subscription_id" => "1",
      "generation" => 1,
      "event" => "value",
      "value" => %{"type" => "bytes", "base64" => "Aw=="},
      "metadata" => %{
        "source" => "bluez_value_change",
        "characteristic" => %{
          "service_uuid" => target().service,
          "characteristic_uuid" => target().characteristic,
          "service_path" => "/service",
          "object_path" => target().object_path,
          "handle" => 1,
          "generation" => 1,
          "flags" => ["notify"]
        },
        "requested_mode" => "auto",
        "effective_mode" => "notify"
      }
    }

    send(state.handle.pid, {state.port, {:data, {:eol, Jason.encode!(forged)}}})
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
  end

  test "WBL-B02 malformed terminal and retirement controls fail closed", context do
    for forged <- [
          fn state ->
            %{
              "version" => 1,
              "session_generation" => state.session_generation,
              "subscription_id" => "1",
              "generation" => 1,
              "event" => "error",
              "value" => nil,
              "metadata" => %{"error" => %{"code" => "subscription_lost"}},
              "extra" => true
            }
          end,
          fn state ->
            %{
              "version" => 1,
              "event" => "stream_retired",
              "session_generation" => state.session_generation,
              "subscription_id" => "1",
              "generation" => 1,
              "last_report_sequence" => 99
            }
          end
        ] do
      assert {:ok, session} = BLE.connect(context.options)

      assert {:ok, subscription} =
               BLE.subscribe(session, %{address: target(), max_queue_length: 2})

      reference = subscription.reference
      assert_receive {:wotex_ble, ^reference, {:ok, <<1>>, metadata}}, 1000
      assert_receive {:wotex_ble, ^reference, {:ok, <<2>>, ^metadata}}, 1000
      state = :sys.get_state(session.handle.pid)
      monitor = Process.monitor(session.handle.pid)
      send(state.handle.pid, {state.port, {:data, {:eol, Jason.encode!(forged.(state))}}})
      assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
      assert_receive {:wotex_ble, ^reference, {:error, %Error{code: :invalid_response}}}, 1000
    end
  end

  test "WBL-B02 an observed retirement makes later owner cancellation local", context do
    assert {:ok, session} = BLE.connect(context.options)

    assert {:ok, subscription} =
             BLE.subscribe(session, %{address: target(), max_queue_length: 2})

    reference = subscription.reference
    assert_receive {:wotex_ble, ^reference, {:ok, <<1>>, metadata}}, 1000
    assert_receive {:wotex_ble, ^reference, {:ok, <<2>>, ^metadata}}, 1000

    eventually(fn ->
      :sys.get_state(session.handle.pid).report_flow.records == %{}
    end)

    state = :sys.get_state(session.handle.pid)

    retirement = %{
      "version" => 1,
      "event" => "stream_retired",
      "session_generation" => state.session_generation,
      "subscription_id" => "1",
      "generation" => 1,
      "last_report_sequence" => 2
    }

    send(state.handle.pid, {state.port, {:data, {:eol, Jason.encode!(retirement)}}})
    eventually(fn -> :sys.get_state(session.handle.pid).subscriptions["1"].retired end)
    GenServer.cast(session.handle.pid, :untrusted_cast)
    assert Process.alive?(session.handle.pid)

    monitor = Process.monitor(subscription.pid)
    assert :ok = BLE.unsubscribe(session, subscription)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
    assert :sys.get_state(session.handle.pid).subscriptions == %{}
    GenServer.stop(session.handle.pid)
  end

  test "WBL-B01 incomplete or mismatched native identity starts no process", context do
    File.rm(context.marker)

    assert {:error, %Error{code: :invalid_options}} =
             BLE.connect(Keyword.delete(context.options, :guardian_sha256))

    refute File.exists?(context.marker)

    malformed =
      Keyword.put(context.options, :executable_sha256, String.duplicate("A", 64))

    assert {:error, %Error{code: :invalid_options}} = BLE.connect(malformed)

    refute File.exists?(context.marker)

    forged = Keyword.put(context.options, :executable_sha256, String.duplicate("0", 64))

    assert {:error, %Error{code: :incompatible_backend, field: :executable}} =
             BLE.connect(forged)

    refute File.exists?(context.marker)
  end

  test "an abandoned connection expires even without an open call", context do
    File.rm(context.marker)
    connection = start_held!(context, self(), now() + 100)
    monitor = Process.monitor(connection)
    assert_receive {:DOWN, ^monitor, :process, ^connection, :normal}, 1_000
    refute File.exists?(context.marker)
  end

  for phase <- [:requested, :verified, :ready, :open], cause <- [:owner, :starter] do
    test "BlueZ stops after #{phase} if the #{cause} is gone", context do
      interrupt_startup(context, unquote(phase), unquote(cause))
    end
  end

  defp interrupt_startup(context, phase, cause) do
    owner = StartupBarrier.owner()
    File.rm(context.marker)
    connection = start_held!(context, owner, now() + 5_000)
    :ok = StartupBarrier.interrupt(connection, phase, owner, cause)
    assert File.exists?(context.marker) == phase in [:ready, :open]
  end

  test "an on-time verification cannot spawn the guardian after expiry", context do
    File.rm(context.marker)
    deadline = now() + 200
    connection = start_held!(context, self(), deadline)
    :ok = StartupBarrier.interrupt(connection, :verified, self(), deadline)
    refute File.exists?(context.marker)
  end

  defp start_held!(context, owner, deadline) do
    options =
      context.options
      |> Keyword.drop([:client, :lifecycle])
      |> Keyword.put(:owner, owner)

    assert {:ok, options} = Options.new(options)
    assert {:ok, pid} = GenServer.start(Connection, Map.put(options, :deadline, deadline))
    pid
  end

  test "persistent BlueZ refuses an owner from another node before startup", context do
    File.rm(context.marker)
    name = Atom.to_string(:ble_owner@unavailable)
    # A local fixture for a PID on another node. No distribution or connection is needed.
    pid =
      :erlang.binary_to_term(<<131, 88, 119, byte_size(name), name::binary, 1::32, 0::32, 0::32>>, [
        :safe
      ])

    assert node(pid) == :ble_owner@unavailable

    assert {:error, %Error{code: :invalid_options}} =
             BLE.connect(Keyword.put(context.options, :owner, pid))

    refute File.exists?(context.marker)
  end

  test "WBL-B01 owner loss interrupts in-flight artifact verification", context do
    parent = self()

    owner =
      spawn(fn ->
        receive do
          {:open, connection} ->
            send(parent, {:owner_result, GenServer.call(connection, :open, :infinity)})
        end
      end)

    connection = start_verifying!(context, owner)
    monitor = Process.monitor(connection)
    send(owner, {:open, connection})
    verifier = suspend_verifier!(connection)
    assert Process.alive?(verifier)

    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^monitor, :process, ^connection, :normal}, 1000
    refute_receive {:owner_result, _}
  end

  test "WBL-B01 original startup deadline interrupts artifact verification", context do
    connection = start_verifying!(context, self())
    monitor = Process.monitor(connection)
    task = Task.async(fn -> GenServer.call(connection, :open, :infinity) end)
    verifier = suspend_verifier!(connection)
    assert Process.alive?(verifier)

    send(connection, :startup_timeout)

    assert {:error, %Error{code: :timeout, field: :native_artifacts}} = Task.await(task)
    assert_receive {:DOWN, ^monitor, :process, ^connection, :normal}, 100
  end

  test "WBL-B01 verifier failure and owner shutdown release in-flight work", context do
    connection = start_verifying!(context, self())
    monitor = Process.monitor(connection)
    task = Task.async(fn -> GenServer.call(connection, :open, :infinity) end)
    verifier = suspend_verifier!(connection)
    Process.exit(verifier, :kill)

    assert {:error, %Error{code: :transport_unavailable, field: :native_artifacts}} =
             Task.await(task)

    assert_receive {:DOWN, ^monitor, :process, ^connection, :normal}, 100

    connection = start_verifying!(context, self())
    caller = spawn(fn -> GenServer.call(connection, :open, :infinity) end)
    caller_monitor = Process.monitor(caller)
    verifier = suspend_verifier!(connection)
    verifier_monitor = Process.monitor(verifier)
    GenServer.stop(connection)
    assert_receive {:DOWN, ^verifier_monitor, :process, ^verifier, :killed}, 100
    assert_receive {:DOWN, ^caller_monitor, :process, ^caller, _}, 100
  end

  defp compile!(compiler, source, directory, name) do
    target = Path.join(directory, name)

    {output, status} =
      System.cmd(
        compiler,
        ["-std=c11", "-Wall", "-Wextra", "-Werror", source, "-o", target],
        cd: directory,
        # GCC resolves its linker through PATH; every other variable is cleared.
        env:
          Enum.map(System.get_env(), fn
            {"PATH", value} -> {"PATH", value}
            {key, _} -> {key, nil}
          end),
        stderr_to_stdout: true
      )

    assert status == 0, output
    target
  end

  defp digest(path) do
    :sha256
    |> :crypto.hash(File.read!(path))
    |> Base.encode16(case: :lower)
  end

  defp target do
    %{
      service: "0000180f-0000-1000-8000-00805f9b34fb",
      characteristic: "00002a19-0000-1000-8000-00805f9b34fb",
      object_path: "/characteristic",
      handle: 1,
      generation: 1
    }
  end

  defp start_verifying!(context, owner) do
    options =
      context.options
      |> Keyword.drop([:client, :lifecycle])
      |> Keyword.put(:owner, owner)
      |> Keyword.put(:executable, context.slow)
      |> Keyword.put(:executable_sha256, String.duplicate("0", 64))

    assert {:ok, options} = Options.new(options)

    assert {:ok, connection} =
             GenServer.start(Connection, Map.put(options, :deadline, now() + 5000))

    connection
  end

  defp suspend_verifier!(connection, attempts \\ 100) do
    case :sys.get_state(connection) do
      %{status: :verifying, verifier_pid: pid} when is_pid(pid) ->
        true = :erlang.suspend_process(pid)
        pid

      _ when attempts > 0 ->
        Process.sleep(1)
        suspend_verifier!(connection, attempts - 1)

      state ->
        flunk("connection did not enter native verification: #{inspect(state)}")
    end
  end

  defp eventually(function, attempts \\ 100) do
    if function.() do
      :ok
    else
      assert attempts > 0
      Process.sleep(5)
      eventually(function, attempts - 1)
    end
  end

  defp now, do: System.monotonic_time(:millisecond)
end
