defmodule Wotex.Thread.SdkBridgeTest do
  @moduledoc false

  use ExUnit.Case, async: false
  alias Wotex.Thread.{Error, OpenThread, Session, State}
  alias Wotex.Thread.OpenThread.Connection

  @moduletag requirements: ["WTH-S03", "WTH-C03", "WTH-C07"], vectors: ["WTH-V04"]

  setup do
    directory =
      Path.join(
        System.tmp_dir!(),
        "wotex-thread-beam-#{System.pid()}-#{System.unique_integer([:positive])}"
      )

    File.mkdir_p!(directory)
    executable = Path.join(directory, "bridge")
    source = File.read!(Path.expand("../../fixtures/sdk_bridge.escript", __DIR__))

    escript = System.find_executable("escript") || raise "Escript is required for the injected peer"

    # The injected peer runs with the lane's emulator flags; the owner clears its environment,
    # so flags such as the emulated-x86_64 `+JMsingle true` travel in the escript header.
    header =
      case System.get_env("ERL_FLAGS") do
        flags when is_binary(flags) and flags != "" -> "#!" <> escript <> "\n%%! " <> flags
        _ -> "#!" <> escript
      end

    File.write!(executable, String.replace(source, "#!/usr/bin/env escript", header))
    File.chmod!(executable, 0o700)
    File.write!(Path.join(directory, "mode"), "normal")
    on_exit(fn -> File.rm_rf!(directory) end)

    options = [
      executable: executable,
      executable_sha256: digest(executable),
      radio_url: "spinel+hdlc+uart:///fixture/radio",
      interface: "wthfixture",
      storage_path: Path.join(directory, "private-canary-store"),
      storage_mode: :create_new,
      owner: self(),
      timeout: 5000
    ]

    %{directory: directory, options: options}
  end

  test "WTH-S03 native Client opens, inspects and closes a persistent generation", context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    handle = session.handle
    assert {:ok, %State{role: :disabled}} = Wotex.Thread.inspect_state(session, [])
    assert {:ok, %State{role: :disabled}} = Wotex.Thread.inspect_state(session, timeout: 1000)

    assert {:ok, %State{role: :disabled, generation: 1}} =
             OpenThread.request(handle, %{type: :inspect}, 1000)

    assert {:ok, "disabled"} = OpenThread.request(handle, %{type: :state}, 1000)
    assert {:ok, "fixture"} = OpenThread.request(handle, %{type: :version}, 1000)
    assert {:ok, nil} = OpenThread.request(handle, %{type: :network_name}, 1000)
    assert {:ok, nil} = OpenThread.request(handle, %{type: :rloc16}, 1000)
    assert :ok = OpenThread.disconnect(handle)
    assert :ok = OpenThread.disconnect(handle)
    refute Process.alive?(handle.pid)
    assert File.read!(Path.join(context.directory, "exited")) == "done"

    assert Enum.map(requests(context), & &1["operation"]) == [
             "open",
             "inspect",
             "inspect",
             "inspect",
             "state",
             "version",
             "network_name",
             "rloc16",
             "close"
           ]

    assert Enum.uniq(Enum.map(requests(context), & &1["id"])) ==
             Enum.map(requests(context), & &1["id"])
  end

  test "WTH-B02 exactly one random flow_open precedes open for each generation", context do
    generations =
      for _ <- 1..2 do
        File.rm_rf!(Path.join(context.directory, "flow"))
        assert {:ok, handle} = OpenThread.connect(context.options)

        assert [generation] =
                 String.split(File.read!(Path.join(context.directory, "flow")))

        assert generation =~ ~r/\A[0-9a-f]{32}\z/
        refute inspect(:sys.get_status(handle.pid)) =~ generation
        assert :ok = OpenThread.disconnect(handle)
        assert Enum.map(requests(context), & &1["operation"]) |> Enum.take(-2) == ["open", "close"]
        generation
      end

    assert Enum.uniq(generations) == generations
  end

  test "WTH-C03 supervision is explicit, temporary and returns an acquired Session", context do
    spec = OpenThread.child_spec(context.options)
    assert spec.restart == :temporary and spec.shutdown == 1000
    assert {:ok, supervisor} = Supervisor.start_link([spec], strategy: :one_for_one)
    [{OpenThread, pid, :worker, _}] = Supervisor.which_children(supervisor)
    assert {:ok, %Session{client: OpenThread, handle: handle}} = OpenThread.session(pid)
    assert :ok = OpenThread.disconnect(handle)
    # The supervisor processes the child's exit independently of the close reply.
    eventually(fn -> Supervisor.which_children(supervisor) == [] end)
    Supervisor.stop(supervisor)
  end

  test "WTH-C02 forged handles, invalid messages and options acquire no native request", context do
    assert {:error, %Error{code: :invalid_options}} =
             OpenThread.connect([{:unknown, true} | context.options])

    assert {:error, %Error{code: :transport_unavailable}} =
             OpenThread.connect(
               Keyword.put(context.options, :executable, "/missing/thread-executable")
             )

    assert {:ok, handle} = OpenThread.connect(context.options)

    for invalid <- [
          nil,
          Map.put(handle, :generation, 2),
          Map.put(handle, :extra, true),
          Map.put(handle, :pid, :bad),
          Map.put(handle, :reference, :bad),
          Map.put(handle, :reference, make_ref())
        ] do
      assert {:error, %Error{code: :invalid_handle}} =
               OpenThread.request(invalid, %{type: :state}, 1000)
    end

    assert {:error, %Error{code: :invalid_options}} = OpenThread.request(handle, %{type: :state}, 0)

    for request <- [
          nil,
          %{type: :inspect, extra: true},
          %{type: :state, extra: true},
          %{type: :set_enabled}
        ] do
      assert {:error, _} = OpenThread.request(handle, request, 1000)
    end

    assert {:error, _} = OpenThread.session(nil)
    assert {:error, _} = OpenThread.disconnect(nil)
    assert length(requests(context)) == 1
    refute inspect(handle) =~ "private-canary"
    refute inspect(:sys.get_status(handle.pid)) =~ "private-canary"
    assert :ok = OpenThread.disconnect(handle)
  end

  test "WTH-B01 a digest mismatch starts no native process", context do
    options =
      Keyword.put(context.options, :executable_sha256, String.duplicate("0", 64))

    assert {:error, %Error{code: :incompatible_backend, field: :executable}} =
             OpenThread.connect(options)

    assert requests(context) == []
    refute File.exists?(Path.join(context.directory, "pid"))
  end

  test "WTH-C03 unrelated processes never receive owner calls or cleanup", context do
    assert {:ok, handle} = OpenThread.connect(context.options)
    {:ok, unrelated} = Agent.start(fn -> :unrelated end)

    for pid <- [self(), unrelated] do
      forged = %{handle | pid: pid}
      assert {:error, %Error{code: :invalid_handle}} = OpenThread.session(pid)
      assert {:error, %Error{code: :invalid_handle}} = OpenThread.disconnect(forged)

      assert {:error, %Error{code: :invalid_handle}} =
               OpenThread.request(forged, %{type: :state}, 100)

      assert Process.alive?(pid)
    end

    assert Agent.get(unrelated, & &1) == :unrelated
    refute_received {:"$gen_call", _, _}
    Agent.stop(unrelated)
    assert :ok = OpenThread.disconnect(handle)
  end

  test "WTH-C03 expired startup and dead owners acquire no executable", context do
    {:ok, config} = Wotex.Thread.OpenThread.Config.new(context.options)

    assert {:error, %Error{code: :timeout}} =
             GenServer.start(Connection, {config, System.monotonic_time(:millisecond), self()})

    dead = spawn(fn -> :ok end)
    monitor = Process.monitor(dead)
    assert_receive {:DOWN, ^monitor, :process, ^dead, _}

    assert {:error, %Error{code: :owner_down}} =
             GenServer.start(
               Connection,
               {%{config | owner: dead}, System.monotonic_time(:millisecond) + 1000, self()}
             )

    refute File.exists?(Path.join(context.directory, "pid"))
  end

  test "WTH-C07 wrong reply IDs, duplicates, truncated output and line overflow close the generation",
       context do
    for mode <- ["wrong_id", "duplicate", "truncated", "large", "bad_json"] do
      File.write!(Path.join(context.directory, "mode"), mode)
      assert {:ok, handle} = OpenThread.connect(context.options)
      result = OpenThread.request(handle, %{type: :state}, 1000)

      if mode == "duplicate",
        do: assert(result == {:ok, "disabled"}),
        else: assert(match?({:error, %Error{}}, result))

      eventually(fn -> not Process.alive?(handle.pid) end)
    end
  end

  test "WTH-C03 startup deadlines expire before ready or open without returning a Session",
       context do
    source = Path.expand("../../fixtures/startup_stall_peer.c", __DIR__)

    for {name, defines} <- [{"startup-stall", []}, {"open-stall", ["-DWOTEX_THREAD_OPEN_STALL"]}] do
      executable = Path.join(context.directory, name)

      assert {_, 0} =
               System.cmd(
                 "/usr/bin/cc",
                 ["-std=c11", "-Wall", "-Wextra", "-Werror"] ++
                   defines ++ [source, "-o", executable],
                 stderr_to_stdout: true,
                 env: command_env()
               )

      options =
        Keyword.merge(context.options,
          executable: executable,
          executable_sha256: digest(executable),
          timeout: 100
        )

      started = System.monotonic_time(:millisecond)
      assert {:error, %Error{code: :timeout}} = OpenThread.connect(options)
      assert System.monotonic_time(:millisecond) - started < 1100
    end
  end

  test "WTH-C03 ready queued before expiry is still a timeout when processed after it", context do
    File.write!(Path.join(context.directory, "mode"), "startup_wait")
    assert {:ok, pid} = OpenThread.start_link(Keyword.put(context.options, :timeout, 5_000))
    %{port: port, deadline: deadline, status: :starting} = :sys.get_state(pid)
    :ok = :sys.suspend(pid)
    waiter = Task.async(fn -> OpenThread.session(pid) end)

    try do
      File.write!(Path.join(context.directory, "release"), "yes")

      eventually(
        fn ->
          {:messages, messages} = Process.info(pid, :messages)
          Enum.any?(messages, &match?({^port, {:data, {:eol, _}}}, &1))
        end,
        400
      )

      assert System.monotonic_time(:millisecond) < deadline
      Process.sleep(max(deadline - System.monotonic_time(:millisecond), 0) + 1)
    after
      :sys.resume(pid)
    end

    assert {:error, %Error{code: :timeout}} = Task.await(waiter)
    refute Process.alive?(pid)
    assert File.read!(Path.join(context.directory, "exited")) == "done"
  end

  test "WTH-C07 wrong backend identity and open replies fail without returning a Session",
       context do
    cases = [
      {"bad_ready", :invalid_response, ["close"]},
      {"open_bad", :invalid_response, ["open", "close"]},
      {"open_error", :storage_unavailable, ["open", "close"]}
    ]

    for {mode, code, operations} <- cases do
      File.write!(Path.join(context.directory, "mode"), mode)
      File.rm_rf!(Path.join(context.directory, "requests"))
      started = System.monotonic_time(:millisecond)
      assert {:error, %Error{code: ^code}} = OpenThread.connect(context.options)
      assert System.monotonic_time(:millisecond) - started < 5000
      assert Enum.map(requests(context), & &1["operation"]) == operations
    end
  end

  test "WTH-C03 queued deadlines and caller death never send cancelled requests", context do
    File.write!(Path.join(context.directory, "mode"), "wait")
    assert {:ok, handle} = OpenThread.connect(context.options)
    first = Task.async(fn -> OpenThread.request(handle, %{type: :state}, 2000) end)
    eventually(fn -> length(requests(context)) == 2 end)
    queued = Task.async(fn -> OpenThread.request(handle, %{type: :version}, 30) end)
    assert {:error, %Error{code: :timeout}} = Task.await(queued)
    dying = spawn(fn -> OpenThread.request(handle, %{type: :rloc16}, 2000) end)
    eventually(fn -> map_size(:sys.get_state(handle.pid).pending) == 2 end)
    Process.exit(dying, :kill)
    eventually(fn -> map_size(:sys.get_state(handle.pid).pending) == 1 end)
    File.write!(Path.join(context.directory, "release"), "yes")
    assert {:ok, "disabled"} = Task.await(first)
    assert :ok = OpenThread.disconnect(handle)
    assert Enum.map(requests(context), & &1["operation"]) == ["open", "state", "close"]
  end

  test "WTH-C03 ordinary admission reserves one of 64 bounded slots for stop", context do
    File.write!(Path.join(context.directory, "mode"), "wait")
    assert {:ok, handle} = OpenThread.connect(context.options)

    tasks =
      for _ <- 1..63, do: Task.async(fn -> OpenThread.request(handle, %{type: :state}, 5000) end)

    eventually(fn -> map_size(:sys.get_state(handle.pid).pending) == 63 end)
    assert {:error, %Error{code: :busy}} = OpenThread.request(handle, %{type: :state}, 1000)
    assert length(requests(context)) == 2
    File.write!(Path.join(context.directory, "release"), "yes")
    for task <- tasks, do: assert(Task.await(task) == {:ok, "disabled"})
    assert :ok = OpenThread.disconnect(handle)
    assert length(requests(context)) == 65
  end

  test "WTH-C03 receiver and explicit owner death close their native generation", context do
    caller = self()

    owner =
      spawn(fn ->
        receive do
          :stop -> :ok
        end
      end)

    assert {:ok, handle} = OpenThread.connect(Keyword.put(context.options, :owner, owner))
    monitor = Process.monitor(handle.pid)
    Process.exit(owner, :kill)
    assert_receive {:DOWN, ^monitor, :process, _, :normal}, 1100
    File.write!(Path.join(context.directory, "mode"), "wait")
    assert {:ok, second} = OpenThread.connect(context.options)

    request =
      spawn(fn ->
        send(caller, :requesting)
        OpenThread.request(second, %{type: :state}, 5000)
      end)

    assert_receive :requesting
    eventually(fn -> length(requests(context)) >= 4 end)
    Process.exit(request, :kill)
    eventually(fn -> not Process.alive?(second.pid) end)
  end

  test "WTH-C03 concurrent close joins cleanup and a stuck bridge is killed before return",
       context do
    File.write!(Path.join(context.directory, "mode"), "close_stall")
    assert {:ok, handle} = OpenThread.connect(context.options)
    native_pid = File.read!(Path.join(context.directory, "pid")) |> String.to_integer()
    tasks = for _ <- 1..64, do: Task.async(fn -> OpenThread.disconnect(handle) end)
    eventually(fn -> length(:sys.get_state(handle.pid).close_waiters) == 64 end)
    assert {:error, %Error{code: :busy}} = OpenThread.disconnect(handle)
    send(handle.pid, {:EXIT, :sys.get_state(handle.pid).port, :normal})

    assert {:error, %Error{code: :connection_closed}} =
             OpenThread.request(handle, %{type: :state}, 100)

    for task <- tasks, do: assert({:error, %Error{code: :cleanup_timeout}} = Task.await(task))
    refute Process.alive?(handle.pid)

    assert {_, exit_code} =
             System.cmd("/bin/kill", ["-0", Integer.to_string(native_pid)],
               stderr_to_stdout: true,
               env: Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
             )

    assert exit_code != 0
    assert :ok = OpenThread.disconnect(handle)
    assert Enum.count(requests(context), &(&1["operation"] == "close")) == 1
  end

  test "WTH-C03 active deadlines terminate the generation and cancel queued work", context do
    File.write!(Path.join(context.directory, "mode"), "wait")
    assert {:ok, handle} = OpenThread.connect(context.options)
    active = Task.async(fn -> OpenThread.request(handle, %{type: :state}, 100) end)
    eventually(fn -> length(requests(context)) == 2 end)
    queued = Task.async(fn -> OpenThread.request(handle, %{type: :version}, 1000) end)
    assert {:error, %Error{code: :timeout}} = Task.await(active)
    assert {:error, %Error{code: :timeout}} = Task.await(queued)
    refute Process.alive?(handle.pid)
    assert Enum.map(requests(context), & &1["operation"]) == ["open", "state", "close"]

    assert {:error, %Error{code: :connection_closed}} =
             OpenThread.request(handle, %{type: :state}, 100)
  end

  test "WTH-C07 unknown numeric SDK errors remain typed without closing a healthy generation",
       context do
    File.write!(Path.join(context.directory, "mode"), "error")
    assert {:ok, handle} = OpenThread.connect(context.options)

    assert {:error, %Error{code: :remote_error, details: %{status: 253}}} =
             OpenThread.request(handle, %{type: :inspect}, 1000)

    assert Process.alive?(handle.pid)
    assert :ok = OpenThread.disconnect(handle)
  end

  test "WTH-C03 startup waiter capacity and cancellation remain responsive", context do
    File.write!(Path.join(context.directory, "mode"), "startup_wait")
    assert {:ok, pid} = OpenThread.start_link(context.options)
    dying = spawn(fn -> OpenThread.session(pid) end)
    eventually(fn -> map_size(:sys.get_state(pid).waiters) == 1 end)
    Process.exit(dying, :kill)
    eventually(fn -> map_size(:sys.get_state(pid).waiters) == 0 end)
    tasks = for _ <- 1..64, do: Task.async(fn -> OpenThread.session(pid) end)
    eventually(fn -> map_size(:sys.get_state(pid).waiters) == 64 end)
    assert {:error, %Error{code: :busy}} = OpenThread.session(pid)
    File.write!(Path.join(context.directory, "release"), "yes")

    sessions =
      Enum.map(tasks, fn task ->
        assert {:ok, %Session{}} = result = Task.await(task)
        elem(result, 1)
      end)

    assert length(Enum.uniq(sessions)) == 1
    session = hd(sessions)
    assert {:ok, ^session} = OpenThread.session(pid)
    assert :ok = OpenThread.disconnect(session.handle)
  end

  test "WTH-C03 final owner admission rejects forged messages and expired work", context do
    assert {:ok, handle} = OpenThread.connect(context.options)
    deadline = System.monotonic_time(:millisecond) + 1000

    assert {:error, %Error{code: :invalid_message}} =
             GenServer.call(
               handle.pid,
               {handle.reference, :request, %{type: :unknown}, deadline, make_ref()}
             )

    assert {:error, %Error{code: :timeout}} =
             GenServer.call(
               handle.pid,
               {handle.reference, :request, %{type: :state}, deadline - 1000, make_ref()}
             )

    assert {:error, %Error{code: :invalid_handle}} = GenServer.call(handle.pid, :forged)
    send(handle.pid, {:deadline, "missing"})
    send(handle.pid, {:DOWN, make_ref(), :process, self(), :normal})
    send(handle.pid, :stale)
    helper = Port.open({:spawn_executable, System.find_executable("cat")}, [:binary])
    send(handle.pid, {:EXIT, helper, :normal})
    Port.close(helper)
    send(handle.pid, {:EXIT, :sys.get_state(handle.pid).port, :normal})
    assert {:ok, "disabled"} = OpenThread.request(handle, %{type: :state}, 1000)
    assert Enum.map(requests(context), & &1["operation"]) == ["open", "state"]
    assert :ok = OpenThread.disconnect(handle)
  end

  test "WTH-C03 malformed close acknowledgement does not become successful cleanup", context do
    File.write!(Path.join(context.directory, "mode"), "close_bad")
    assert {:ok, handle} = OpenThread.connect(context.options)
    assert {:error, %Error{code: :invalid_response}} = OpenThread.disconnect(handle)
    refute Process.alive?(handle.pid)
  end

  test "WTH-C03 status formatting redacts native configuration and queued requests" do
    redacted =
      Connection.format_status(%{
        state: %{status: :ready, pending: %{1 => :secret}, subscriptions: %{2 => :secret}},
        message: "secret-message",
        reason: "secret-reason",
        log: ["secret-log"],
        unrelated: :preserved
      })

    refute inspect(redacted) =~ "secret"
    assert redacted.state == %{status: :ready, pending: 1, subscriptions: 1}
    assert redacted.unrelated == :preserved
  end

  test "WTH-S01 WTH-V02 native Dataset dispatch keeps credential bytes out of status", context do
    {:ok, dataset} = Wotex.Thread.Dataset.decode(<<5, 16, "canary-key-16byt">>)
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    assert :ok = Wotex.Thread.validate_dataset(session, dataset, :active, 1000)

    assert {:ok, %Wotex.Thread.Dataset{entries: [{250, <<0>>}]}} =
             Wotex.Thread.get_dataset(session, :pending, 1000)

    refute inspect(:sys.get_status(session.handle.pid)) =~ "canary-key"
    assert :ok = Wotex.Thread.disconnect(session)

    File.write!(Path.join(context.directory, "mode"), "dataset_missing")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :dataset_not_found}} =
             Wotex.Thread.get_dataset(session, :active, 1000)

    assert :ok = Wotex.Thread.disconnect(session)

    File.write!(Path.join(context.directory, "mode"), "dataset_invalid")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_dataset}} =
             Wotex.Thread.validate_dataset(session, dataset, :active, 1000)

    assert Process.alive?(session.handle.pid)

    assert {:error, %Error{code: :invalid_response}} =
             Wotex.Thread.get_dataset(session, :active, 1000)

    refute Process.alive?(session.handle.pid)
  end

  test "WTH-S04 WTH-C04 explicit state changes validate before dispatch and preserve failures",
       context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    for invalid <- [
          %{ipv6: false, thread: true},
          %{ipv6: true},
          %{ipv6: true, thread: false, extra: true},
          %{ipv6: 1, thread: false},
          nil
        ] do
      assert {:error, %Error{effect: :none}} = Wotex.Thread.set_enabled(session, invalid, 1000)
    end

    assert length(requests(context)) == 1

    assert {:ok, %State{ipv6_enabled: true, thread_enabled: false}} =
             Wotex.Thread.set_enabled(session, %{ipv6: true, thread: false}, 1000)

    assert :ok = Wotex.Thread.disconnect(session)

    File.write!(Path.join(context.directory, "mode"), "error")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{effect: :unknown, retryable: false, details: %{status: 253}}} =
             Wotex.Thread.set_enabled(session, %{ipv6: true, thread: false}, 1000)

    assert :ok = Wotex.Thread.disconnect(session)
    refute_received {:wotex_thread_submitted, _}
  end

  test "WTH-C04 queued mutations have no effect while active timeout and owner loss stay unknown",
       context do
    File.write!(Path.join(context.directory, "mode"), "wait")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    active =
      Task.async(fn -> Wotex.Thread.set_enabled(session, %{ipv6: true, thread: false}, 150) end)

    eventually(fn -> length(requests(context)) == 2 end)

    assert {:error, %Error{code: :timeout, effect: :none}} =
             Wotex.Thread.set_enabled(session, %{ipv6: false, thread: false}, 20)

    assert {:error, %Error{code: :timeout, effect: :unknown}} = Task.await(active)
    assert Enum.map(requests(context), & &1["operation"]) == ["open", "set_enabled", "close"]
    File.rm!(Path.join(context.directory, "requests"))

    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    active =
      Task.async(fn -> Wotex.Thread.set_enabled(session, %{ipv6: true, thread: false}, 1000) end)

    eventually(fn -> length(requests(context)) == 2 end)
    native_pid = File.read!(Path.join(context.directory, "pid")) |> String.to_integer()
    Process.exit(session.handle.pid, :kill)
    assert {:error, %Error{code: :connection_closed, effect: :unknown}} = Task.await(active)

    eventually(fn ->
      {_, status} =
        System.cmd("/bin/kill", ["-0", Integer.to_string(native_pid)],
          stderr_to_stdout: true,
          env: Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)
        )

      status != 0
    end)

    assert {:error, %Error{code: :connection_closed, effect: :none}} =
             Wotex.Thread.set_enabled(session, %{ipv6: false, thread: false}, 100)

    refute_received {:wotex_thread_submitted, _}
  end

  test "WTH-S04 WTH-V05 formation only accepts leader success and bounded failure state", context do
    {:ok, dataset} = Wotex.Thread.Dataset.decode(<<250, 1, 0>>)
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:ok, %State{role: :leader, ipv6_enabled: true, thread_enabled: true}} =
             Wotex.Thread.form_network(session, dataset, 1000)

    assert :ok = Wotex.Thread.disconnect(session)

    File.write!(Path.join(context.directory, "mode"), "error")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error,
            %Error{
              code: :creation_not_allowed,
              effect: :unknown,
              details: %{state: %State{role: :disabled}}
            }} = Wotex.Thread.form_network(session, dataset, 1000)

    assert :ok = Wotex.Thread.disconnect(session)

    File.write!(Path.join(context.directory, "mode"), "form_bad")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_response, effect: :unknown}} =
             Wotex.Thread.form_network(session, dataset, 1000)

    refute Process.alive?(session.handle.pid)
  end

  test "WTH-S04 management acceptance and rejection preserve effect uncertainty", context do
    {:ok, dataset} = Wotex.Thread.Dataset.decode(<<250, 1, 0>>)
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    for operation <- [:management_active_set, :management_pending_set] do
      assert {:ok, %{accepted: true, effective: :not_verified}} =
               apply(Wotex.Thread, operation, [session, %{dataset: dataset}, 1000])
    end

    assert :ok = Wotex.Thread.disconnect(session)
    File.write!(Path.join(context.directory, "mode"), "error")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :remote_error, effect: :unknown, details: %{status: 37}}} =
             Wotex.Thread.management_active_set(session, %{dataset: dataset}, 1000)

    assert :ok = Wotex.Thread.disconnect(session)
  end

  test "WTH-C07 management must not assert verified effectiveness", context do
    File.write!(Path.join(context.directory, "mode"), "management_bad")
    {:ok, dataset} = Wotex.Thread.Dataset.decode(<<250, 1, 0>>)
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_response, effect: :unknown}} =
             Wotex.Thread.management_pending_set(session, %{dataset: dataset}, 1000)

    eventually(fn -> not Process.alive?(session.handle.pid) end)
  end

  test "WTH-S05 exact commissioner operations preserve their public contracts", context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    {:ok, identity} = Wotex.Thread.JoinerIdentity.new(%{eui64: <<42::64>>})
    {:ok, admission} = Wotex.Thread.JoinerAdmission.new(%{identity: identity, pskd: "WTEST123"})
    assert {:ok, %{state: :active}} = Wotex.Thread.commissioner_start(session, timeout: 1000)

    assert {:ok, %{identity: %{eui64: <<42::64>>}, lifetime_s: 60}} =
             Wotex.Thread.add_joiner(session, admission, 1000)

    assert :ok = Wotex.Thread.remove_joiner(session, identity, 1000)
    assert {:ok, %{state: :disabled}} = Wotex.Thread.commissioner_stop(session, timeout: 1000)
    assert :ok = Wotex.Thread.disconnect(session)

    assert Enum.map(requests(context), & &1["operation"]) ==
             [
               "open",
               "commissioner_start",
               "add_joiner",
               "remove_joiner",
               "commissioner_stop",
               "close"
             ]
  end

  test "WTH-S05 Joiner success is final callback completion and stop is explicit", context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    request = %{
      pskd: "WTEST123",
      discerner: %{discerner: %{length: 12, value: 42}},
      provisioning_url: "https://device.invalid",
      vendor_name: "Wotex",
      vendor_model: "Fixture",
      vendor_sw_version: "1.0",
      vendor_data: "opaque"
    }

    assert {:ok, %{joined: true}} = Wotex.Thread.joiner_start(session, request, 1000)
    assert :ok = Wotex.Thread.joiner_stop(session, timeout: 1000)
    assert :ok = Wotex.Thread.disconnect(session)

    [_, start, stop, _] = requests(context)
    assert start["operation"] == "joiner_start"

    assert start["parameters"] == %{
             "pskd" => "WTEST123",
             "discerner" => %{"type" => "discerner", "length" => 12, "value" => "42"},
             "provisioning_url" => "https://device.invalid",
             "vendor_name" => "Wotex",
             "vendor_model" => "Fixture",
             "vendor_sw_version" => "1.0",
             "vendor_data" => "opaque"
           }

    assert stop["operation"] == "joiner_stop"
    assert stop["parameters"] == %{}
  end

  test "WTH-S05 Joiner stop cancels only the active attempt and preserves the session", context do
    File.write!(Path.join(context.directory, "mode"), "joiner_pending")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    joining = Task.async(fn -> Wotex.Thread.joiner_start(session, %{pskd: "WTEST123"}, 5000) end)
    eventually(fn -> Enum.any?(requests(context), &(&1["operation"] == "joiner_start")) end)
    read = Task.async(fn -> Wotex.Thread.inspect_state(session, []) end)

    assert {:error, %Error{code: :busy, effect: :none}} =
             Wotex.Thread.joiner_start(session, %{pskd: "WTEST123"}, 1000)

    assert :ok = Wotex.Thread.joiner_stop(session, timeout: 1000)
    assert {:error, %Error{code: :cancelled, effect: :unknown}} = Task.await(joining)
    assert {:ok, %State{}} = Task.await(read)
    assert {:ok, %State{}} = Wotex.Thread.inspect_state(session, [])
    assert :ok = Wotex.Thread.disconnect(session)

    assert Enum.map(requests(context), & &1["operation"]) ==
             ["open", "joiner_start", "joiner_stop", "inspect", "inspect", "close"]
  end

  test "WTH-S05 Joiner validation and callback errors stay structured", context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_joiner_config, effect: :none}} =
             Wotex.Thread.joiner_start(session, %{pskd: "bad"}, 1000)

    for options <- [1000, [unknown: true], [timeout: 0], [timeout: 1, timeout: 2]] do
      assert {:error, %Error{effect: :none}} = Wotex.Thread.joiner_stop(session, options)
    end

    assert Enum.map(requests(context), & &1["operation"]) == ["open"]
    assert :ok = Wotex.Thread.disconnect(session)

    File.write!(Path.join(context.directory, "mode"), "joiner_error")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :remote_error, effect: :unknown, details: %{status: 7}}} =
             Wotex.Thread.joiner_start(session, %{pskd: "WTEST123"}, 1000)

    assert :ok = Wotex.Thread.disconnect(session)
  end

  test "WTH-C07 a Joiner start cannot claim success before a valid final result", context do
    File.write!(Path.join(context.directory, "mode"), "joiner_bad")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_response, effect: :unknown}} =
             Wotex.Thread.joiner_start(session, %{pskd: "WTEST123"}, 1000)

    eventually(fn -> not Process.alive?(session.handle.pid) end)
  end

  test "WTH-N01 map admissions and options follow the standalone contract", context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    assert {:ok, %{state: :active}} = Wotex.Thread.commissioner_start(session, [])
    identity = %{discerner: %{length: 1, value: 1}}

    assert {:ok, %{identity: ^identity, lifetime_s: 60}} =
             Wotex.Thread.add_joiner(session, %{identity: identity, pskd: "WTEST123"}, 1000)

    assert :ok = Wotex.Thread.remove_joiner(session, identity, 1000)

    for options <- [1000, [unknown: true], [timeout: 1, timeout: 2], [timeout: 0]] do
      assert {:error, %Error{effect: :none}} = Wotex.Thread.commissioner_start(session, options)
      assert {:error, %Error{effect: :none}} = Wotex.Thread.commissioner_stop(session, options)
    end

    assert {:ok, %{state: :disabled}} = Wotex.Thread.commissioner_stop(session, [])
    assert :ok = Wotex.Thread.disconnect(session)
  end

  test "WTH-C07 successful admission must match the submitted identity and lifetime", context do
    for mode <- ["admission_wrong", "admission_lifetime"] do
      File.write!(Path.join(context.directory, "mode"), mode)
      assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

      assert {:error, %Error{code: :invalid_response, effect: :unknown}} =
               Wotex.Thread.add_joiner(
                 session,
                 %{identity: %{eui64: <<42::64>>}, pskd: "WTEST123"},
                 1000
               )

      eventually(fn -> not Process.alive?(session.handle.pid) end)
    end
  end

  test "WTH-C03 stop bypasses queued reads and cancels a pending commissioner petition", context do
    File.write!(Path.join(context.directory, "mode"), "petition_pending")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    petition = Task.async(fn -> Wotex.Thread.commissioner_start(session, timeout: 5000) end)
    eventually(fn -> Enum.any?(requests(context), &(&1["operation"] == "commissioner_start")) end)
    read = Task.async(fn -> Wotex.Thread.inspect_state(session, []) end)
    eventually(fn -> map_size(:sys.get_state(session.handle.pid).pending) == 2 end)
    assert {:ok, %{state: :disabled}} = Wotex.Thread.commissioner_stop(session, timeout: 1000)
    assert {:error, %Error{code: :cancelled, effect: :unknown}} = Task.await(petition)
    assert {:ok, %State{}} = Task.await(read)
    state = :sys.get_state(session.handle.pid)
    assert state.pending == %{} and state.active == nil and state.control == nil
    assert :queue.is_empty(state.queue) and :queue.is_empty(state.controls)
    assert :ok = Wotex.Thread.disconnect(session)

    assert Enum.map(requests(context), & &1["operation"]) ==
             ["open", "commissioner_start", "commissioner_stop", "inspect", "close"]
  end

  test "WTH-C03 a saturated ordinary queue still admits explicit stop", context do
    File.write!(Path.join(context.directory, "mode"), "petition_pending")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    petition = Task.async(fn -> Wotex.Thread.commissioner_start(session, timeout: 5000) end)
    eventually(fn -> Enum.any?(requests(context), &(&1["operation"] == "commissioner_start")) end)
    reads = for _ <- 1..62, do: Task.async(fn -> Wotex.Thread.inspect_state(session, []) end)
    eventually(fn -> map_size(:sys.get_state(session.handle.pid).pending) == 63 end)
    assert {:error, %Error{code: :busy, effect: :none}} = Wotex.Thread.inspect_state(session, [])
    assert {:ok, %{state: :disabled}} = Wotex.Thread.commissioner_stop(session, timeout: 1000)
    assert {:error, %Error{code: :cancelled, effect: :unknown}} = Task.await(petition)
    Enum.each(reads, fn task -> assert {:ok, %State{}} = Task.await(task) end)
    assert :ok = Wotex.Thread.disconnect(session)
  end

  test "WTH-C04 stop deadline closes both submitted mutations with unknown effect", context do
    File.write!(Path.join(context.directory, "mode"), "petition_stop_wait")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])
    petition = Task.async(fn -> Wotex.Thread.commissioner_start(session, timeout: 5000) end)
    eventually(fn -> Enum.any?(requests(context), &(&1["operation"] == "commissioner_start")) end)

    assert {:error, %Error{code: :timeout, effect: :unknown}} =
             Wotex.Thread.commissioner_stop(session, timeout: 50)

    assert {:error, %Error{code: :timeout, effect: :unknown}} = Task.await(petition)
    eventually(fn -> not Process.alive?(session.handle.pid) end)
    assert File.read!(Path.join(context.directory, "exited")) == "done"
  end

  test "WTH-C07 petitioning is not a successful active commissioner", context do
    File.write!(Path.join(context.directory, "mode"), "commissioner_bad")
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_response, effect: :unknown}} =
             Wotex.Thread.commissioner_start(session, timeout: 1000)

    eventually(fn -> not Process.alive?(session.handle.pid) end)
  end

  test "WTH-S05 native admission errors remain structured before client acquisition", context do
    assert {:ok, session} = Wotex.Thread.connect([{:client, OpenThread} | context.options])

    assert {:error, %Error{code: :invalid_joiner_admission, effect: :none}} =
             Wotex.Thread.add_joiner(session, nil, 1000)

    assert {:error, %Error{code: :invalid_joiner_identity, effect: :none}} =
             Wotex.Thread.remove_joiner(session, :any, 1000)

    assert Enum.map(requests(context), & &1["operation"]) == ["open"]
    assert :ok = Wotex.Thread.disconnect(session)
  end

  defp command_env,
    do: Enum.map(System.get_env(), fn {key, value} -> {key, if(key == "PATH", do: value)} end)

  defp digest(path),
    do: :crypto.hash(:sha256, File.read!(path)) |> Base.encode16(case: :lower)

  defp requests(context) do
    case File.read(Path.join(context.directory, "requests")) do
      {:ok, bytes} ->
        bytes
        |> String.split("\n", trim: true)
        |> Enum.map(&Jason.decode!/1)

      {:error, :enoent} ->
        []
    end
  end

  defp eventually(predicate, remaining \\ 100)
  defp eventually(predicate, 0), do: assert(predicate.())

  defp eventually(predicate, remaining) do
    unless predicate.() do
      Process.sleep(10)
      eventually(predicate, remaining - 1)
    end
  end
end
