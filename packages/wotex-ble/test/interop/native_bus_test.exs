Code.require_file("../support/native_command.ex", __DIR__)

defmodule Wotex.BLE.NativeBusTest do
  @moduledoc false

  use ExUnit.Case, async: false

  alias Wotex.BLE.BlueZ.Response
  alias Wotex.BLE.{NativeCommand, NativeLane}

  # build_command.c admits at most 600,000 ms per guarded command.
  # Allow ExUnit to wait for the guardian's bounded teardown as well.
  @bus_budget min(NativeLane.timeout(60_000), 600_000)
  @moduletag :interop
  @root Path.expand("../..", __DIR__)

  @fixtures @root
            |> Path.join("priv/fixtures/native-port-v1.json")
            |> File.read!()
            |> Jason.decode!()
            |> Map.fetch!("cases")

  @contract @root
            |> Path.join("priv/fixtures/contract-v1.json")
            |> File.read!()
            |> Jason.decode!()
            |> Map.fetch!("cases")
            |> Enum.filter(&(&1["kind"] == "lifecycle_contract"))
  @contract_operations ~w(subscribe_value_changes subscribe_wrong_source subscribe_ambiguous_procedure)

  setup_all do
    source = required_directory!("WOTEX_BLE_DBUS_SOURCE")
    build = required_directory!("WOTEX_BLE_DBUS_BUILD")
    compiler = System.find_executable("c++") || flunk("native bus fixture requires C++17")
    bootstrap = System.find_executable("cc") || flunk("native bus fixture requires C11")

    directory =
      Path.join(
        System.tmp_dir!(),
        "wotex-ble-native-bus-#{System.pid()}-#{System.unique_integer([:positive])}"
      )

    File.mkdir!(directory)
    on_exit(fn -> File.rm_rf!(directory) end)
    guardian = Path.join(directory, "command")
    executable = Path.join(directory, "bus-test")
    config = Path.join(directory, "bus.conf")
    daemon = artifact!(build, ["bin/dbus-daemon", "bus/dbus-daemon"])
    library = library!(build)

    options = [
      cd: @root,
      timeout: NativeLane.timeout(15_000),
      limit: 1_048_576,
      env: NativeLane.environment(clean_environment())
    ]

    compile_options = Keyword.put(options, :timeout, @bus_budget)

    assert {:ok, output, 0} =
             NativeCommand.bootstrap(
               bootstrap,
               Path.join(@root, "priv/bluez/native/build_command.c"),
               guardian,
               options
             )

    assert output == ""

    arguments =
      NativeLane.flags() ++
        [
          "-std=c++17",
          "-Wall",
          "-Wextra",
          "-Werror",
          "-pedantic",
          "-I",
          Path.join(@root, "priv/bluez/native"),
          "-I",
          source,
          "-I",
          build,
          Path.join(@root, "test/native/bus_test.cpp"),
          library,
          "-Wl,-rpath,#{Path.dirname(library)}",
          "-o",
          executable
        ]

    assert {:ok, output, 0} = NativeCommand.run(guardian, compiler, arguments, compile_options)
    assert output == ""

    host = Path.join(directory, "bluez-native")

    host_arguments =
      Enum.map(arguments, fn
        ^executable ->
          host

        source_path ->
          if source_path == Path.join(@root, "test/native/bus_test.cpp"),
            do: Path.join(@root, "priv/bluez/native/main.cpp"),
            else: source_path
      end)

    assert {:ok, "", 0} = NativeCommand.run(guardian, compiler, host_arguments, compile_options)

    File.write!(config, """
    <!DOCTYPE busconfig PUBLIC "-//freedesktop//DTD D-Bus Bus Configuration 1.0//EN"
      "http://www.freedesktop.org/standards/dbus/1.0/busconfig.dtd">
    <busconfig>
      <type>session</type><listen>unix:tmpdir=#{directory}</listen><auth>EXTERNAL</auth>
      <policy context="default">
        <allow send_destination="*"/><allow receive_sender="*"/><allow own="*"/>
        <deny send_path="/org/bluez/denied" send_member="GetManagedObjects"/>
      </policy>
    </busconfig>
    """)

    {:ok,
     guardian: guardian,
     executable: executable,
     host: host,
     daemon: daemon,
     config: config,
     options: options}
  end

  @tag timeout: @bus_budget + 2_000
  test "WBL-B01/S02 typed snapshots, private ownership and exact replies", context do
    # This executable composes every bus component suite, including the
    # 1,000-launch custody churn. Budget the complete harness separately from
    # the unchanged per-operation deadlines asserted inside the executable.
    options = Keyword.put(context.options, :timeout, @bus_budget)

    assert {:ok, "native bus ownership invariants passed\n", 0} =
             NativeCommand.run(
               context.guardian,
               context.executable,
               [context.daemon, context.config],
               options
             )
  end

  @tag timeout: @bus_budget + 2_000
  test "WBL-B02/B04 actual SDK executable, owned input and opening cancellation", context do
    # Repeated owned closes exercise the final cleanup turn. Each retains its
    # original deadline; this budget covers the complete process harness.
    options = Keyword.put(context.options, :timeout, NativeLane.timeout(30_000))

    assert {:ok, "native host process invariants passed\n", 0} =
             NativeCommand.run(
               context.guardian,
               context.executable,
               ["--host-executable", context.host, context.daemon, context.config] ++ leak_audit(),
               options
             )
  end

  for fixture <- @fixtures, fixture["operation"] == "native_host" do
    @fixture fixture
    test "#{fixture["id"]} executes the actual native SDK host", context do
      assert {:ok, output, 0} =
               NativeCommand.run(
                 context.guardian,
                 context.executable,
                 [
                   "--host-input",
                   Jason.encode!(@fixture["input"]),
                   context.host,
                   context.daemon,
                   context.config
                 ],
                 context.options
               )

      assert Jason.decode!(output) == @fixture["expectation"]["value"]
    end
  end

  for fixture <- @fixtures, fixture["operation"] in ["agent_prompt", "notify_mode"] do
    @fixture fixture
    test "#{fixture["id"]} executes the native typed policy boundary", context do
      operation =
        if @fixture["operation"] == "agent_prompt", do: "--agent-input", else: "--notify-mode-input"

      assert {:ok, output, 0} =
               NativeCommand.run(
                 context.guardian,
                 context.executable,
                 [operation, Jason.encode!(@fixture["input"])],
                 context.options
               )

      assert Jason.decode!(output) == @fixture["expectation"]["value"]
    end
  end

  for fixture <- @fixtures,
      fixture["operation"] in [
        "pair_lifecycle",
        "gatt_procedure",
        "notify_lifecycle",
        "peer_health"
      ] do
    @fixture fixture
    test "#{fixture["id"]} executes the actual native operation lifecycle", context do
      operation =
        case @fixture["operation"] do
          "pair_lifecycle" -> "--pair-input"
          "gatt_procedure" -> "--gatt-input"
          "notify_lifecycle" -> "--notify-input"
          "peer_health" -> "--health-input"
        end

      assert {:ok, output, 0} =
               NativeCommand.run(
                 context.guardian,
                 context.executable,
                 [operation, Jason.encode!(@fixture["input"]), context.daemon, context.config],
                 context.options
               )

      assert Jason.decode!(output) == @fixture["expectation"]["value"]
    end
  end

  # WBL-N04 lifecycle cases run against the native notification owner and the
  # private daemon as scripted backend. The corpus names the observed fields.
  for fixture <- @contract do
    @fixture fixture
    test "#{fixture["id"]} WBL-N04 executes the lifecycle contract through the native owner",
         context do
      assert @fixture["operation"] in @contract_operations
      assert @fixture["expectation"]["operator"] == "exact"

      assert {:ok, output, 0} =
               NativeCommand.run(
                 context.guardian,
                 context.executable,
                 [
                   "--contract-input",
                   Jason.encode!(@fixture["input"]),
                   context.daemon,
                   context.config
                 ],
                 context.options
               )

      expected = @fixture["expectation"]["value"]
      observed = observation(Jason.decode!(output))
      assert Map.take(observed, Map.keys(expected)) == expected
    end
  end

  defp observation(%{"result" => result, "deliveries" => deliveries} = native) do
    %{
      native
      | "result" => failure(result),
        "deliveries" =>
          Enum.map(deliveries, fn %{
                                    "value" => %{"type" => "bytes", "base64" => base64},
                                    "source" => source
                                  } ->
            bytes = Base.decode64!(base64)
            %{"bytes_hex" => Base.encode16(bytes, case: :lower), "source" => source}
          end)
    }
  end

  defp failure(nil), do: nil

  # The native error envelope is projected through the production BEAM reply
  # admission, which assigns the stable code and effect.
  defp failure(envelope) do
    frame = %{"version" => 1, "id" => "contract", "ok" => false, "error" => envelope}
    assert {:error, error} = Response.parse(frame, "subscribe")
    %{"error" => %{"code" => Atom.to_string(error.code), "effect" => Atom.to_string(error.effect)}}
  end

  defp leak_audit, do: if(NativeLane.leak_audit?(), do: ["--leak-audit"], else: [])

  defp required_directory!(name) do
    value = System.get_env(name)

    assert is_binary(value) and Path.type(value) == :absolute and File.dir?(value),
           "selected native bus fixture requires #{name} as an absolute directory"

    value
  end

  defp library!(build) do
    filename =
      case :os.type() do
        {:unix, :darwin} -> "libdbus-1.3.dylib"
        {:unix, :linux} -> "libdbus-1.so"
      end

    artifact!(build, ["lib/#{filename}", "dbus/#{filename}"])
  end

  defp artifact!(build, paths) do
    path = Enum.find_value(paths, &existing_file(build, &1))
    assert path, "selected native bus fixture requires #{inspect(paths)} under #{build}"
    path
  end

  defp existing_file(build, path) do
    full = Path.join(build, path)
    if File.regular?(full), do: full
  end

  defp clean_environment do
    Enum.map(System.get_env(), fn
      {"PATH", value} -> {"PATH", value}
      {name, _} -> {name, nil}
    end)
  end
end
