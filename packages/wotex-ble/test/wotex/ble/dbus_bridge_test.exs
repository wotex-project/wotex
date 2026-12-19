defmodule Wotex.BLE.DBusBridgeTest do
  @moduledoc false

  @behaviour Wotex.BLE.Agent

  use ExUnit.Case, async: true

  import Wotex.BLE.NativeFixture

  alias Wotex.BLE
  alias Wotex.BLE.{BlueZ, Characteristic, Error, Session}
  alias Wotex.BLE.BlueZ.Connection

  @impl Wotex.BLE.Agent
  def decide(challenge, {receiver, action, _}) do
    send(receiver, {:challenge, challenge, self()})

    case action do
      :accept -> :accept
      :reject -> :reject
      :sleep -> Process.sleep(60_000)
      :raise -> raise "POLICY_SECRET_CANARY"
      :throw -> throw(:policy_failed)
      :exit -> exit(:policy_failed)
      :passkey -> {:passkey, 42}
      :pin -> {:pin, "000042"}
      :invalid -> :not_a_decision
    end
  end

  defp connect(mode \\ "normal") do
    {options, record} = options(mode)
    assert {:ok, session} = BLE.connect([client: BlueZ, lifecycle: :persistent] ++ options)
    on_exit(fn -> BLE.disconnect(session) end)
    {session, record}
  end

  test "WBL-P02 WBL-V03 WBL-N01 real process returns typed duplicate UUID pages" do
    {session, record} = connect()

    assert {:ok, %{generation: 1, characteristics: [%Characteristic{} = first], cursor: cursor}} =
             BLE.discover(session, limit: 1)

    assert first.object_path == "/another/characteristic0"
    assert first.flags == ["read", "future-flag"]

    assert {:ok, %{generation: 1, characteristics: [second], cursor: nil}} =
             BLE.discover(session, cursor: cursor)

    assert second.characteristic_uuid == first.characteristic_uuid
    assert second.object_path == "/another/characteristic1"

    assert {:error, %Error{code: :invalid_cursor}} =
             BLE.discover(session, cursor: String.duplicate("0", 32))

    assert {:error, %Error{code: :invalid_options}} = BLE.discover(session, limit: 65)
    assert {:ok, ^session} = Connection.session(session.handle.pid)
    assert :ok = BLE.disconnect(session)
    assert :ok = BLE.disconnect(session)

    assert closed(record) == %{"closed" => true, "streams" => 0, "pending" => []}
    assert operations(record) == ["open", "discover", "discover", "discover", "close"]
  end

  test "WBL-C03 start_link is explicit and fallible startup never kills caller" do
    {options, _} = options()
    assert {:ok, pid} = Connection.start_link(options)
    assert {:ok, session} = Connection.session(pid)
    assert :ok = BLE.disconnect(session)
    assert Connection.child_spec(options).start == {Connection, :start_link, [options]}
    assert {:error, %Error{code: :invalid_options}} = Connection.start_link([])

    assert {:error, %Error{code: :transport_unavailable}} =
             Connection.connect(Keyword.put(options, :executable, "/nonexistent/host"))

    assert {:error, %Error{code: :invalid_handle}} = Connection.session(nil)
    assert {:error, %Error{code: :invalid_handle}} = Connection.disconnect(%{})
    assert {:error, %Error{code: :invalid_handle}} = Connection.discover(%{}, [], 1)
    assert {:error, %Error{code: :invalid_session}} = BLE.discover(nil)

    assert {:error, %Error{code: :not_supported}} =
             BLE.discover(%Session{client: __MODULE__, handle: nil, timeout: 1})

    assert {:error, %Error{code: :not_supported}} = BlueZ.discover(%{}, [], 1)
  end

  test "WBL-C02 forged handles and ambiguous procedures acquire nothing" do
    {session, record} = connect()
    handle = %{session.handle | reference: make_ref()}
    assert {:error, %Error{code: :invalid_handle}} = Connection.discover(handle, [], 500)
    assert {:error, %Error{code: :invalid_handle}} = Connection.disconnect(handle)

    assert {:error, %Error{code: :ambiguous_characteristic}} =
             BlueZ.request(
               session.handle,
               %{type: :read, service: "180f", characteristic: "2a19"},
               500
             )

    assert {:error, %Error{code: :invalid_address}} =
             BlueZ.request(session.handle, %{type: :read}, 500)

    assert operations(record) == ["open", "read"]
  end

  test "WBL-C07 startup envelopes and process output fail closed" do
    for {mode, code} <- [
          {"wrong_ready", :invalid_response},
          {"startup_error", :disconnected},
          {"truncated", :disconnected},
          {"oversize", :response_limit},
          {"silent", :timeout}
        ] do
      {options, _} = options(mode)

      assert {:error, %Error{code: ^code}} =
               Connection.connect(
                 Keyword.put(
                   options,
                   :timeout,
                   if(mode == "silent", do: 50, else: Keyword.fetch!(options, :timeout))
                 )
               )
    end
  end

  test "WBL-C07 corrupt and wrong-ID responses close an established generation" do
    for mode <- ["invalid_frame", "wrong_id"] do
      {session, _} = connect(mode)
      monitor = Process.monitor(session.handle.pid)
      assert {:error, %Error{code: :invalid_response}} = BLE.discover(session)
      assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1100
    end
  end

  test "WBL-V04 native failures preserve stable error codes" do
    {session, _} = connect("remote_error")
    assert {:error, %Error{code: :not_permitted}} = BLE.discover(session)
    assert Process.alive?(session.handle.pid)
    {session, _} = connect("timeout_error")
    assert {:error, %Error{code: :timeout}} = BLE.discover(session)
  end

  test "WBL-C03 absolute queue deadlines, admission bound and dead caller removal" do
    {session, record} = connect("blocked")
    parent = self()
    first = spawn(fn -> send(parent, {:first, Connection.discover(session.handle, [], 3000)}) end)
    eventually(fn -> map_size(:sys.get_state(session.handle.pid).pending) == 1 end)
    queued = for _ <- 1..63, do: spawn(fn -> Connection.discover(session.handle, [], 2000) end)
    eventually(fn -> map_size(:sys.get_state(session.handle.pid).pending) == 64 end)
    assert {:error, %Error{code: :busy}} = Connection.discover(session.handle, [], 100)
    Enum.each(queued, &Process.exit(&1, :kill))
    eventually(fn -> map_size(:sys.get_state(session.handle.pid).pending) == 1 end)
    assert {:error, %Error{code: :timeout}} = Connection.discover(session.handle, [], 20)
    assert :queue.len(:sys.get_state(session.handle.pid).queue) == 0
    assert operations(record) == ["open", "discover"]
    Process.exit(first, :kill)
    eventually(fn -> not Process.alive?(session.handle.pid) end)
  end

  test "WBL-V04 owner death preempts blocked native discovery" do
    {options, record} = options("blocked")
    parent = self()

    owner =
      spawn(fn ->
        {:ok, handle} = Connection.connect(options)
        send(parent, {:handle, handle})
        Connection.discover(handle, [], 60_000)
      end)

    assert_receive {:handle, handle}, 5000
    eventually(fn -> operations(record) == ["open", "discover"] end)
    monitor = Process.monitor(handle.pid)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
    assert closed(record) == %{"closed" => true, "streams" => 0, "pending" => ["discover"]}
  end

  test "WBL-C03 deadlines close active generation; queued success is serialized" do
    {session, _} = connect("blocked")
    monitor = Process.monitor(session.handle.pid)
    assert {:error, %Error{code: :timeout}} = Connection.discover(session.handle, [], 10)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1100
    {session, record} = connect("slow")
    tasks = for _ <- 1..3, do: Task.async(fn -> BLE.discover(session) end)
    assert Enum.all?(Task.await_many(tasks), &match?({:ok, _}, &1))
    assert count(record, "discover") == 3
  end

  test "WBL-C03 an already queued native reply cannot cross the absolute deadline" do
    {session, record} = connect("slow")
    task = Task.async(fn -> Connection.discover(session.handle, [], 100) end)
    eventually(fn -> count(record, "discover") == 1 end)
    :sys.suspend(session.handle.pid)
    Process.sleep(150)
    :sys.resume(session.handle.pid)
    assert {:error, %Error{code: :timeout}} = Task.await(task)
    eventually(fn -> not Process.alive?(session.handle.pid) end)
  end

  test "WBL-C07 uncooperative bridge is killed within cleanup grace" do
    {session, _} = connect("uncooperative")
    monitor = Process.monitor(session.handle.pid)
    assert {:error, %Error{code: :cleanup_timeout}} = BLE.disconnect(session)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 50
  end

  test "WBL-C03 a close reply at the end of the cooperative allowance still succeeds" do
    {session, record} = connect("close_drain")
    monitor = Process.monitor(session.handle.pid)
    assert :ok = BLE.disconnect(session)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1000
    assert closed(record) == %{"closed" => true, "streams" => 0, "pending" => []}
  end

  test "WBL-C03 concurrent close callers join bounded cleanup and admission stays finite" do
    {session, record} = connect("close_slow")
    tasks = for _ <- 1..32, do: Task.async(fn -> BLE.disconnect(session) end)
    assert Task.await_many(tasks) == List.duplicate(:ok, 32)
    assert closed(record)["pending"] == []

    {session, _} = connect("uncooperative")
    tasks = for _ <- 1..64, do: Task.async(fn -> BLE.disconnect(session) end)
    eventually(fn -> length(:sys.get_state(session.handle.pid).close_from) == 64 end)
    assert {:error, %Error{code: :busy}} = BLE.disconnect(session)
    assert Enum.all?(Task.await_many(tasks), &match?({:error, %Error{code: :cleanup_timeout}}, &1))
  end

  test "WBL-P03 WBL-V06 explicit policy completes first-party Agent exchange" do
    for {mode, action} <- [{"pair", :accept}, {"pair_pin", :pin}, {"pair_passkey", :passkey}] do
      {session, record} = connect(mode)

      assert {:ok, %{paired: true}} =
               BLE.pair(session, %{
                 capability: :display_yes_no,
                 agent: {__MODULE__, {self(), action, "POLICY_SECRET_CANARY"}}
               })

      assert_receive {:challenge, %Wotex.BLE.Challenge{} = challenge, worker}
      refute Process.alive?(worker)
      assert challenge.peer.address == "AA:BB:CC:DD:EE:FF"
      refute inspect(challenge) =~ "123456"
      refute File.read!(record) =~ "POLICY_SECRET_CANARY"
      assert :ok = BLE.disconnect(session)
      assert operations(record) == ["open", "pair", "agent_reply", "close"]
      assert closed(record) == %{"closed" => true, "streams" => 0, "pending" => []}
    end
  end

  test "WBL-V06 rejection, callback exceptions and invalid decisions fail without default acceptance" do
    for action <- [:reject, :raise, :throw, :exit, :invalid] do
      {session, record} = connect("pair")

      assert {:error, %Error{code: :pairing_rejected}} =
               BLE.pair(session, %{
                 capability: :no_input_no_output,
                 agent: {__MODULE__, {self(), action, "POLICY_SECRET_CANARY"}}
               })

      assert_receive {:challenge, _, worker}
      refute Process.alive?(worker)

      assert operations(record) == ["open", "pair", "agent_reply"]
      refute File.read!(record) =~ "POLICY_SECRET_CANARY"

      BLE.disconnect(session)
    end
  end

  test "WBL-C03 policy timeout and owner loss release worker and Agent" do
    {session, record} = connect("pair")

    receiver = self()

    task =
      Task.async(fn ->
        BLE.pair(session, %{
          capability: :display_yes_no,
          timeout: 100,
          agent: {__MODULE__, {receiver, :sleep, "POLICY_SECRET_CANARY"}}
        })
      end)

    assert_receive {:challenge, _, worker}, 1000
    assert {:error, %Error{code: :pairing_rejected}} = Task.await(task)
    eventually(fn -> not Process.alive?(worker) end)
    assert :ok = BLE.disconnect(session)
    assert count(record, "pair") == 1
    assert closed(record)["streams"] == 0

    {options, record} = options("pair")
    receiver = self()

    owner =
      spawn(fn ->
        {:ok, handle} = Connection.connect(options)
        send(receiver, {:handle, handle})

        Connection.pair(
          handle,
          %{
            capability: :display_yes_no,
            agent: {__MODULE__, {receiver, :sleep, "POLICY_SECRET_CANARY"}}
          },
          60_000
        )
      end)

    assert_receive {:handle, handle}, 5000
    assert_receive {:challenge, _, worker}, 5000
    status = inspect(:sys.get_status(handle.pid))
    refute status =~ "POLICY_SECRET_CANARY"
    monitor = Process.monitor(handle.pid)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1100
    refute Process.alive?(worker)
    eventually(fn -> closed(record) != nil end)
    assert closed(record) == %{"closed" => true, "streams" => 0, "pending" => ["pair"]}
  end

  defp target do
    %{
      service: "180f",
      characteristic: "2a19",
      object_path: "/another/characteristic0",
      handle: 1,
      generation: 1
    }
  end

  test "WBL-P04 WBL-S03 WBL-V05 explicit codecs share the acknowledged native procedure" do
    {session, record} = connect("procedure")
    assert {:ok, 42} = BLE.read(session, target(), value_type: :uint16)

    assert {:ok, :written} =
             BLE.write(session, target(), 1234, value_type: :uint16, byte_order: :big)

    assert {:ok, 1234} = BLE.read(session, target(), value_type: :uint16, byte_order: :big)

    for bytes <- [<<>>, :binary.copy(<<42>>, 512)] do
      assert {:ok, :written} = BLE.write(session, target(), bytes)
      assert {:ok, ^bytes} = BLE.read(session, target())
    end

    assert count(record, "write") == 3
    assert count(record, "read") == 4
    assert length(for(%{"submitted" => _} <- calls(record), do: true)) == 3
  end

  test "WBL-C02 forged native inputs and command-only flags never submit a write" do
    {session, record} = connect("procedure_command_only")

    assert {:error, %Error{code: :not_permitted, effect: :none}} =
             BLE.write(session, target(), <<42>>)

    for invalid <- [
          target() |> Map.put(:object_path, "/foreign"),
          target() |> Map.put(:handle, 2),
          target() |> Map.put(:generation, 0)
        ] do
      assert {:error, %Error{effect: :none}} = BLE.write(session, invalid, <<42>>)
    end

    assert {:error, %Error{code: :invalid_value, effect: :none}} =
             BLE.write(session, target(), :binary.copy(<<42>>, 513))

    assert {:error, %Error{code: :invalid_value, effect: :none}} =
             BLE.write(session, target(), 256, value_type: :uint8)

    assert {:error, %Error{code: :invalid_value, effect: :none}} =
             BLE.read(session, target(), value_type: :guess)

    assert {:error, %Error{code: :invalid_options, effect: :none}} =
             BLE.write(session, target(), <<1>>, timeout: 0)

    refute Enum.any?(calls(record), &Map.has_key?(&1, "submitted"))
    assert count(record, "read") == 0
  end

  test "WBL-V05 named D-Bus failures preserve phase and never retry submitted writes" do
    for {name, code} <- [
          {"NotPermitted", :not_permitted},
          {"NotAuthorized", :not_authorized},
          {"NotSupported", :not_supported},
          {"InProgress", :busy},
          {"InvalidOffset", :invalid_offset},
          {"InvalidValueLength", :invalid_value_length},
          {"ImproperlyConfigured", :improperly_configured},
          {"Failed", :remote_error},
          {"FutureCase", :remote_error},
          {"NotConnected", :disconnected}
        ],
        operation <- [:read, :write] do
      dbus_name = "org.bluez.Error." <> name

      {session, record} =
        connect(%{
          "flags" => ["read", "write"],
          "modes" => ["procedure_error"],
          "error" => %{"code" => Atom.to_string(code), "name" => dbus_name}
        })

      effect = if operation == :write, do: :unknown, else: :none

      result =
        if operation == :write,
          do: BLE.write(session, target(), <<42>>),
          else: BLE.read(session, target())

      assert {:error, %Error{code: ^code, effect: ^effect, details: %{dbus_name: ^dbus_name}}} =
               result

      assert count(record, Atom.to_string(operation)) == 1
      BLE.disconnect(session)
    end
  end

  test "WBL-C03 active write timeout and uncertain process loss have unknown effect" do
    for mode <- ["procedure_timeout", "procedure_crash_before_event"] do
      {session, record} = connect(mode)
      monitor = Process.monitor(session.handle.pid)

      assert {:error, %Error{effect: :unknown, class: :permanent, retryable: false}} =
               BLE.write(session, target(), <<42>>, timeout: 100)

      assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1100

      assert count(record, "write") == 1

      assert length(for(%{"submitted" => _} <- calls(record), do: true)) ==
               if(mode == "procedure_timeout", do: 1, else: 0)
    end
  end

  test "a suspended connection cannot keep public callers past the cleanup allowance" do
    {session, record} = connect("procedure")
    session = %{session | timeout: 20}
    owner = session.handle.pid
    monitor = Process.monitor(owner)
    policy = %{capability: :display_yes_no, agent: {__MODULE__, {self(), :accept, nil}}}
    :ok = :sys.suspend(owner)

    replies =
      try do
        [
          fn -> BLE.discover(session) end,
          fn -> BLE.health_check(session) end,
          fn -> BLE.read(session, target()) end,
          fn -> BLE.pair(session, policy) end,
          fn -> BLE.subscribe(session, %{address: target()}) end,
          fn -> Connection.session(owner) end,
          fn -> BLE.write(session, target(), <<1>>) end,
          fn -> BLE.write(session, target(), <<2>>, write_mode: :without_response) end,
          fn -> BLE.disconnect(session) end
        ]
        |> Enum.map(&Task.async/1)
        |> Task.yield_many(1_800)
        |> Enum.map(&elem(&1, 1))
      after
        :ok = :sys.resume(owner)
      end

    for result <- Enum.take(replies, 6) do
      assert {:ok, {:error, %Error{code: :timeout, effect: :none}}} = result
    end

    for result <- Enum.slice(replies, 6, 2) do
      assert {:ok, {:error, %Error{code: :timeout, effect: :unknown, retryable: false}}} = result
    end

    assert {:ok, {:error, %Error{code: :cleanup_timeout}}} = List.last(replies)
    assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}, 1_100
    assert operations(record) == ["open", "close"]
    assert :ok = BLE.disconnect(session)
  end

  test "a missing BEAM reply bounds an already submitted write without replay" do
    {session, record} = connect("procedure_timeout")
    owner = session.handle.pid
    monitor = Process.monitor(owner)
    task = Task.async(fn -> BLE.write(session, target(), <<42>>, timeout: 500) end)
    eventually(fn -> Enum.any?(calls(record), &Map.has_key?(&1, "submitted")) end)
    :ok = :sys.suspend(owner)

    try do
      assert {:ok, {:error, %Error{code: :timeout, effect: :unknown, retryable: false}}} =
               Task.yield(task, 2_200)
    after
      :ok = :sys.resume(owner)
    end

    assert_receive {:DOWN, ^monitor, :process, ^owner, :normal}, 1_100
    assert operations(record) == ["open", "write", "close"]
  end

  test "WBL-C03 queued write expiration has no effect and an expired ACK cannot succeed" do
    {session, record} = connect("procedure_timeout")
    active = spawn(fn -> BLE.read(session, target()) end)
    eventually(fn -> count(record, "read") == 1 end)

    assert {:error, %Error{code: :timeout, effect: :none}} =
             BLE.write(session, target(), <<42>>, timeout: 20)

    assert count(record, "write") == 0
    Process.exit(active, :kill)
    eventually(fn -> not Process.alive?(session.handle.pid) end)

    {session, record} = connect("procedure_slow")
    task = Task.async(fn -> BLE.write(session, target(), <<42>>, timeout: 100) end)
    eventually(fn -> count(record, "write") == 1 end)
    :sys.suspend(session.handle.pid)
    Process.sleep(150)
    :sys.resume(session.handle.pid)
    assert {:error, %Error{code: :timeout, effect: :unknown}} = Task.await(task)
    eventually(fn -> not Process.alive?(session.handle.pid) end)
    assert count(record, "write") == 1
    assert length(for(%{"submitted" => _} <- calls(record), do: true)) == 1
  end

  test "WBL-C07 invalid submission phases and malformed acknowledgements close the generation" do
    for mode <- [
          "procedure_missing_event",
          "procedure_wrong_event",
          "procedure_extra_event",
          "procedure_duplicate_event",
          "procedure_malformed"
        ] do
      {session, _} = connect(mode)

      assert {:error, %Error{code: :invalid_response, effect: :unknown}} =
               BLE.write(session, target(), <<42>>)

      eventually(fn -> not Process.alive?(session.handle.pid) end)
    end

    {session, _} = connect("procedure_read_event")
    assert {:error, %Error{code: :invalid_response, effect: :none}} = BLE.read(session, target())
    eventually(fn -> not Process.alive?(session.handle.pid) end)
  end

  test "WBL-C02 pairing unsupported and invalid policies acquire nothing" do
    assert {:error, %Error{code: :invalid_session}} = BLE.pair(nil, %{})

    assert {:error, %Error{code: :not_supported}} =
             BLE.pair(%Session{client: __MODULE__, handle: nil, timeout: 1}, %{})

    assert {:error, %Error{code: :invalid_handle}} = Connection.pair(nil, %{}, 1)
    assert {:error, %Error{code: :not_supported}} = BlueZ.pair(%{}, %{}, 1)
    {session, record} = connect("pair")

    assert {:error, %Error{code: :invalid_options}} =
             BLE.pair(session, %{capability: :display_yes_no, agent: {__MODULE__, nil}, timeout: 0})

    assert {:error, %Error{code: :invalid_options}} =
             BLE.pair(session, %{capability: :display_yes_no, agent: {:erlang, nil}})

    assert operations(record) == ["open"]
  end

  test "WBL-C07 exhausted dispatch counter rejects pairing policy control without rollover" do
    {session, record} = connect("pair")
    :sys.replace_state(session.handle.pid, &%{&1 | counter: 0xFFFF_FFFF_FFFF_FFFE})

    assert {:error, %Error{code: :request_id_exhausted}} =
             BLE.pair(session, %{
               capability: :display_yes_no,
               agent: {__MODULE__, {self(), :accept, :canary}}
             })

    assert :ok = BLE.disconnect(session)

    assert Enum.map(Enum.filter(calls(record), &Map.has_key?(&1, "wire_id")), & &1["wire_id"]) ==
             ["open", "18446744073709551615", "close"]

    assert closed(record)["pending"] == ["pair"]
  end

  test "WBL-P06 WBL-S05 health uses live original peer state with bounded failures" do
    {session, record} = connect()
    assert {:ok, %{connected: true, services_resolved: true} = health} = BLE.health_check(session)
    assert map_size(health) == 2
    assert operations(record) == ["open", "health"]
    assert :ok = BLE.disconnect(session)

    for {mode, code} <- [
          {"health_missing", :invalid_response},
          {"health_wrong_peer", :peer_changed},
          {"health_disconnected", :disconnected},
          {"health_timeout", :timeout}
        ] do
      {session, record} = connect(mode)
      monitor = Process.monitor(session.handle.pid)
      timeout = if mode == "health_timeout", do: 50, else: session.timeout

      assert {:error, %Error{code: ^code, effect: :none}} =
               Connection.health_check(session.handle, timeout)

      assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1100
      assert count(record, "health") == 1
    end
  end

  test "WBL-P06 WBL-C02 unsupported health and forged handles perform no I/O" do
    assert {:error, %Error{code: :probe_required}} = BLE.health_check(nil)

    assert {:error, %Error{code: :probe_required}} =
             BLE.health_check(%Session{client: __MODULE__, handle: nil, timeout: 1})

    assert {:error, %Error{code: :probe_required}} = BlueZ.health_check(%{}, 1)
    assert {:error, %Error{code: :invalid_handle}} = Connection.health_check(nil, 1)
    {session, record} = connect()

    assert {:error, %Error{code: :invalid_handle}} =
             Connection.health_check(%{session.handle | reference: make_ref()}, 1000)

    for timeout <- [0, 60_001, :infinity, nil] do
      assert {:error, %Error{code: :invalid_handle}} =
               Connection.health_check(session.handle, timeout)
    end

    assert operations(record) == ["open"]
  end

  test "WBL-P06 WBL-S05 WBL-I03 real Runtime reaches persistent native procedures and closes each owner" do
    {native_options, record} = options("procedure_runtime")

    {:ok, td} =
      Wotex.ThingDescription.from_map(%{
        "@context" => "https://www.w3.org/2022/wot/td/v1.1",
        "title" => "Native Runtime fixture",
        "securityDefinitions" => %{"none" => %{"scheme" => "nosec"}},
        "security" => ["none"],
        "properties" => %{
          "reading" => %{
            "forms" => [
              %{
                "href" => "ble://peer/180f/2a19",
                "wotex:bleValueType" => "uint16"
              }
            ]
          }
        }
      })

    {:ok, consumed} =
      Wotex.Runtime.ConsumedThing.new(td,
        profiles: [BLE.profile()],
        credentials: {Wotex.BLE.RuntimeErrorPort, nil},
        transports: %{
          ble:
            {Wotex.BLE.Transport,
             [client: BlueZ, lifecycle: :persistent, target: "peer"] ++ native_options}
        }
      )

    context = Wotex.Runtime.Context.new!(request_id: "native-runtime")

    assert {:ok, %{payload: 42, status: :ok}} =
             Wotex.Runtime.ConsumedThing.read_property(consumed, "reading", context)

    assert {:ok, %{payload: :written, status: :ok}} =
             Wotex.Runtime.ConsumedThing.write_property(consumed, "reading", 513, context)

    trace = calls(record)
    assert count(record, "read") == 1
    assert count(record, "write") == 1
    closes = Enum.filter(trace, &Map.has_key?(&1, "closed"))
    assert closes == List.duplicate(%{"closed" => true, "streams" => 0, "pending" => []}, 2)
    for %{"pid" => pid} <- trace, do: eventually(fn -> process_gone?(pid) end)
  end
end
