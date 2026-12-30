defmodule Wotex.Thread.Software.Run do
  @moduledoc """
  Runs the tests for `mix wotex.thread.software.run`.

  1. The native tests, with checks for memory errors.
  2. All Elixir tests except those for hardware, with the normal program.
  3. The software tests again, with checks for memory errors.

  `test/software/acceptance.json` lists the tests that must run. The run fails if one of them fails, is skipped
  or is missing, or if a program is still running at the end. Those programs are stopped.

  `software-run/result.json` has the results, versions and hashes. For another run you need a new build folder.
  """

  alias Wotex.Thread.Native.{Command, Source}
  alias Wotex.Thread.Software.{Build, Inputs}

  @project_root Path.expand("../../../..", __DIR__)
  @suite_timeout 1_200_000
  @native_timeout 120_000
  @output_limit 16_777_216
  @normal_arguments ~w(test --include interop --include software --exclude hardware --seed 0)
  @sanitizer_options [
    {"ASAN_OPTIONS", "detect_leaks=1:halt_on_error=1:abort_on_error=0"},
    {"UBSAN_OPTIONS", "halt_on_error=1:print_stacktrace=1"}
  ]

  @typedoc "Observed case outcomes for one lane."
  @type evaluation :: %{String.t() => term()}

  @doc "Validates exactly one absolute `--workspace` argument."
  @spec arguments(term()) :: {:ok, Path.t()} | {:error, :invalid_software_run_arguments}
  def arguments(args) do
    case Build.arguments(args) do
      {:ok, workspace} -> {:ok, workspace}
      _ -> {:error, :invalid_software_run_arguments}
    end
  end

  @typedoc """
  What a test run uses from outside.

  This is the operating system, the folder of the package, the check of the build, the function that runs the tests, and the list
  of processes to see whether something is left.
  """
  @type environment :: %{
          platform: {atom(), atom()},
          project_root: Path.t(),
          build: (Path.t() -> {:ok, map()} | {:error, term()}),
          mix: Path.t() | nil,
          proc: Path.t()
        }

  @doc "Returns the production software run environment."
  @spec environment() :: environment()
  def environment do
    %{
      platform: :os.type(),
      project_root: @project_root,
      build: &Build.run/1,
      mix: nil,
      proc: "/proc"
    }
  end

  @doc "Runs all software lanes and writes `software-run/result.json`."
  @spec run(term(), environment()) ::
          {:ok, %{result: map(), path: Path.t()}} | {:error, term()}
  def run(workspace, environment \\ environment())

  def run(workspace, environment) when is_binary(workspace) and is_map(environment) do
    with :ok <- platform(environment),
         {:ok, ^workspace} <- arguments(["--workspace", workspace]),
         :ok <- built(workspace),
         {:ok, %{reused: true, manifest: manifest}} <- environment.build.(workspace),
         {:ok, inventory} <- Inputs.inventory(environment.project_root),
         {:ok, mix} <- executable(environment),
         {:ok, output} <- output_directory(workspace) do
      result = execute(workspace, output, manifest, inventory, mix, environment)
      path = Path.join(output, "result.json")
      :ok = File.write(path, Jason.encode_to_iodata!(result, pretty: true), [:exclusive, :sync])

      if result["status"] == "passed",
        do: {:ok, %{result: result, path: path}},
        else: {:error, {:software_run_failed, path}}
    end
  end

  def run(_, _), do: {:error, :invalid_software_run_arguments}

  defp built(workspace) do
    if File.regular?(Path.join(workspace, "software-manifest.json")),
      do: :ok,
      else: {:error, :software_workspace_not_built}
  end

  @doc """
  Checks that all required tests ran and passed.

  Required cases must have distinct, nonempty module and test name pairs.
  Each line is JSON with `module`, `name` and `state`. The result lists tests that are missing, failed or ran twice, and lines
  that cannot be read.
  """
  @spec evaluate([map()], binary()) :: evaluation()
  def evaluate(required, lines) when is_list(required) and is_binary(lines) do
    {counts, failures, malformed, total} =
      lines
      |> String.split("\n", trim: true)
      |> Enum.reduce({%{}, [], 0, 0}, &record_case/2)

    missing =
      for %{"module" => module, "name" => name} <- required,
          not match?({_, 1}, Map.get(counts, {module, name})),
          do: %{"module" => module, "name" => name}

    duplicates =
      for {{module, name}, {count, _}} <- counts,
          count > 1,
          do: %{"module" => module, "name" => name}

    %{
      "cases" => total,
      "passed" => total - length(failures),
      "missing_or_not_passed" => missing,
      "not_passed" => Enum.reverse(failures),
      "duplicates" => duplicates,
      "malformed_lines" => malformed,
      "accepted" =>
        total > 0 and Inputs.valid_inventory?(required) and missing == [] and failures == [] and
          duplicates == [] and malformed == 0
    }
  end

  defp record_case(line, {counts, failures, malformed, total}) do
    case Jason.decode(line) do
      {:ok, %{"module" => module, "name" => name, "state" => state} = item}
      when map_size(item) == 3 and byte_size(module) > 0 and byte_size(name) > 0 and
             state in ["passed", "failed", "skipped", "invalid"] ->
        key = {module, name}
        {seen, passed} = Map.get(counts, key, {0, 0})

        {passed, failures} =
          if state == "passed", do: {passed + 1, failures}, else: {passed, [item | failures]}

        {Map.put(counts, key, {seen + 1, passed}), failures, malformed, total + 1}

      _ ->
        {counts, failures, malformed + 1, total}
    end
  end

  defp platform(%{platform: platform}) do
    if platform == {:unix, :linux}, do: :ok, else: {:error, :linux_required}
  end

  defp executable(environment) do
    case environment.mix || System.find_executable("mix") do
      path when is_binary(path) -> {:ok, path}
      _ -> {:error, {:missing_software_tool, "mix"}}
    end
  end

  defp output_directory(workspace) do
    path = Path.join(workspace, "software-run")

    case File.mkdir(path) do
      :ok -> {:ok, path}
      {:error, :eexist} -> {:error, :software_run_exists}
      _ -> {:error, :software_run_unavailable}
    end
  end

  defp execute(workspace, output, manifest, inventory, mix, environment) do
    started = System.monotonic_time(:millisecond)
    source = Inputs.source(environment.project_root)
    guardian = Path.join(workspace, "bin/build-command")
    executables = Build.executables(workspace)
    fixture = Build.fixture(workspace)

    native =
      Enum.map(
        executables.native_tests,
        &native_test(guardian, output, &1, environment.project_root)
      )

    lanes =
      for {lane, host, arguments, extra} <- [
            {"normal", executables.host, @normal_arguments, []},
            {"sanitized", executables.sanitized_host,
             ["test" | inventory["sanitized"]["paths"]] ++ ~w(--seed 0), @sanitizer_options}
          ] do
        suite(
          %{
            guardian: guardian,
            output: output,
            executables: executables,
            mix: mix,
            environment: environment
          },
          %{lane: lane, host: host, arguments: arguments, extra: extra, inventory: inventory[lane]}
        )
      end

    cleanup = cleanup(workspace, environment)
    source_after = Inputs.source(environment.project_root)

    passed =
      source == source_after and
        Enum.all?(native, &(&1["exit_status"] == 0)) and
        Enum.all?(lanes, &(&1["exit_status"] == 0 and &1["evaluation"]["accepted"])) and
        cleanup["survivors"] == 0

    %{
      "schema" => "wotex.thread.software-run",
      "version" => 1,
      "status" => if(passed, do: "passed", else: "failed"),
      "elapsed_ms" => System.monotonic_time(:millisecond) - started,
      "source" => source,
      "source_unchanged" => source == source_after,
      "software_manifest_sha256" => digest(Path.join(workspace, "software-manifest.json")),
      "binaries" => manifest["binaries"],
      "fixture" => %{
        "daemon_socket" => Path.relative_to(fixture.daemon_socket, workspace),
        "node_ids" => Map.new(fixture.node_ids, fn {name, id} -> {Atom.to_string(name), id} end)
      },
      "native_hosts" => %{
        "normal" => digest(executables.host),
        "sanitized" => digest(executables.sanitized_host)
      },
      "toolchain" => Inputs.toolchain(),
      "erl_flags" => System.get_env("ERL_FLAGS"),
      "native_tests" => native,
      "lanes" => lanes,
      "cleanup" => cleanup
    }
  end

  defp native_test(guardian, output, executable, project_root) do
    name = Path.basename(executable)

    arguments =
      if name == "wotex-thread-management-test",
        do: [Path.join(project_root, "priv/fixtures/contract-v1.json")],
        else: []

    step = %{
      id: :native_test,
      executable: executable,
      cwd: output,
      args: arguments,
      env: [{"PATH", "/usr/bin:/bin"}, {"LC_ALL", "C"} | @sanitizer_options],
      timeout_ms: @native_timeout,
      output_bytes: 1_048_576,
      cleanup_ms: 1_000
    }

    {status, bytes} = command_result(Command.run(guardian, step))
    log = Path.join(output, "#{name}.log")
    :ok = File.write(log, bytes, [:exclusive])

    %{
      "name" => name,
      "sha256" => digest(executable),
      "exit_status" => status,
      "log_sha256" => digest(log)
    }
  end

  defp suite(context, %{lane: lane, host: host, arguments: arguments, extra: extra} = lane_spec) do
    %{
      guardian: guardian,
      output: output,
      executables: executables,
      mix: mix,
      environment: environment
    } =
      context

    inventory = lane_spec.inventory
    fixture = Build.fixture(Path.dirname(output))
    cases = Path.join(output, "#{lane}-cases.jsonl")
    tmp = Path.join(output, "tmp-#{lane}")
    :ok = File.mkdir(tmp)

    observer = if lane == "normal", do: executables.observer, else: executables.sanitized_observer

    env =
      [
        {"PATH", System.get_env("PATH", "/usr/bin:/bin")},
        {"HOME", System.get_env("HOME", tmp)},
        {"LANG", "C.UTF-8"},
        {"LC_ALL", "C.UTF-8"},
        {"MIX_ENV", "test"},
        {"TMPDIR", tmp},
        {"WOTEX_REQUIRE_SOFTWARE", "1"},
        {"WOTEX_THREAD_HOST", host},
        {"WOTEX_THREAD_RCP", executables.rcp},
        {"WOTEX_THREAD_RCP_SHA256", digest(executables.rcp)},
        {"WOTEX_THREAD_OBSERVER", observer},
        {"WOTEX_THREAD_OBSERVER_SHA256", digest(observer)},
        {"WOTEX_THREAD_DAEMON", executables.daemon},
        {"WOTEX_THREAD_COAP_PEER", executables.coap_peer},
        {"WOTEX_THREAD_DAEMON_SOCKET", fixture.daemon_socket},
        {"WOTEX_THREAD_NODE_LEADER", Integer.to_string(fixture.node_ids.leader)},
        {"WOTEX_THREAD_NODE_JOINER", Integer.to_string(fixture.node_ids.joiner)},
        {"WOTEX_THREAD_NODE_DAEMON", Integer.to_string(fixture.node_ids.daemon)},
        {"WOTEX_THREAD_NODE_SENSOR", Integer.to_string(fixture.node_ids.sensor)},
        {"WOTEX_THREAD_NODE_LIGHT", Integer.to_string(fixture.node_ids.light)},
        {"WOTEX_THREAD_CONTRACT_DRIVER", executables.contract_driver},
        {"WOTEX_THREAD_DATASET_SEED", executables.dataset_seed},
        {"WOTEX_THREAD_FLOW_HOST", executables.flow_host},
        {"WOTEX_THREAD_CASE_RESULTS", cases}
      ] ++
        Enum.flat_map(~w(MIX_HOME HEX_HOME WOTEX_PATH_DEPS ERL_FLAGS), fn key ->
          case System.get_env(key) do
            nil -> []
            value -> [{key, value}]
          end
        end) ++ extra

    step = %{
      id: :software_suite,
      executable: mix,
      cwd: environment.project_root,
      args: arguments,
      env: env,
      timeout_ms: @suite_timeout,
      output_bytes: @output_limit,
      cleanup_ms: 5_000
    }

    {status, bytes} = command_result(Command.run(guardian, step))
    log = Path.join(output, "#{lane}.log")
    :ok = File.write(log, bytes, [:exclusive])
    lines = if File.regular?(cases), do: File.read!(cases), else: ""

    %{
      "lane" => lane,
      "command" => ["mix" | arguments],
      "seed" => 0,
      "exit_status" => status,
      "log_sha256" => digest(log),
      "cases_sha256" => if(File.regular?(cases), do: digest(cases), else: nil),
      "evaluation" => evaluate(inventory["required"], lines)
    }
  end

  defp command_result({:ok, %{output: bytes, exit_status: status}}), do: {status, bytes}
  defp command_result({:error, _, %{output: bytes, exit_status: status}}), do: {status, bytes}

  # Any process still executing a workspace binary after the lanes is an owned survivor.
  defp cleanup(workspace, environment) do
    prefix = workspace <> "/"
    proc = environment.proc

    survivors =
      for entry <- File.ls!(proc),
          entry =~ ~r/\A\d+\z/,
          {:ok, target} <- [File.read_link(Path.join([proc, entry, "exe"]))],
          String.starts_with?(target, prefix),
          do: String.to_integer(entry)

    Enum.each(
      survivors,
      &System.cmd("/bin/kill", ["-KILL", Integer.to_string(&1)],
        stderr_to_stdout: true,
        env: cleared_environment()
      )
    )

    %{"survivors" => length(survivors)}
  end

  defp cleared_environment, do: Enum.map(System.get_env(), fn {key, _} -> {key, nil} end)

  defp digest(path) do
    case Source.digest(path) do
      {:ok, hash} -> hash
      _ -> nil
    end
  end
end
