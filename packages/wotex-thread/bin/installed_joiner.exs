defmodule Wotex.Thread.Check.InstalledJoiner do
  @moduledoc false

  alias Wotex.Thread.Native.{Command, Source}
  alias Wotex.Thread.Software.{Build, Inputs, Run}

  @inventory "test/support/joiner_cases.json"
  @driver "test/interop/openthread_test.exs"
  @support ~w(test/support/joiner_network.ex test/support/joiner_scenarios.ex
              test/support/runtime_error_port.ex test/support/software_cases.ex
              test/support/software_network.ex)
  @lanes ["normal", "sanitized"]
  @sanitizers [
    {"ASAN_OPTIONS", "detect_leaks=1:halt_on_error=1:abort_on_error=0"},
    {"UBSAN_OPTIONS", "halt_on_error=1:print_stacktrace=1"}
  ]

  @spec prepare([String.t()]) :: nil | map()
  def prepare([]), do: nil

  def prepare(["--commissioning", root]) do
    with {:unix, :linux} <- :os.type(),
         {:ok, ^root} <- Build.arguments(["--workspace", root]),
         true <-
           Enum.all?(
             ~w(software-manifest.json native/native-manifest.json
                              native-sanitized/native-manifest.json software-run/result.json),
             &File.regular?(Path.join(root, &1))
           ),
         {:ok, lanes} <- Inputs.inventory(File.cwd!()),
         {:ok, required} <- inventory(lanes, Jason.decode!(File.read!(@inventory))),
         {:ok, %{reused: true, manifest: manifest}} <- Build.run(root) do
      programs = Build.executables(root)
      receipt = Path.join(root, "software-run/result.json")
      run = receipt |> read!() |> Jason.decode!()
      verify!(root, run, programs, manifest, lanes)
      %{root: root, programs: programs, required: required, receipt: digest(receipt)}
    else
      _ -> refuse("requires Linux and an unchanged, qualified software workspace")
    end
  rescue
    _ -> refuse("could not verify software inputs")
  end

  def prepare(_), do: refuse("expected no arguments or --commissioning ABSOLUTE_WORKSPACE")

  @spec inventory(map(), [map()]) :: {:ok, [map()]} | :error
  def inventory(lanes, vectors) do
    selected =
      for %{"name" => "WTH08-" <> _ = name} <- vectors do
        %{"module" => "Wotex.Thread.OpenThreadInteropTest", "name" => "test " <> name}
      end

    if length(vectors) == 8 and length(selected) == 8 and Inputs.valid_inventory?(selected) and
         Enum.all?(@lanes, &(selection(lanes[&1]) == Enum.sort(selected))),
       do: {:ok, selected},
       else: :error
  end

  defp selection(%{"required" => required}) do
    required
    |> Enum.filter(&String.starts_with?(&1["name"], "test WTH08-"))
    |> Enum.sort()
  end

  defp selection(_), do: nil

  defp verify!(root, run, programs, manifest, lanes) do
    expected = %{
      "schema" => "wotex.thread.software-run",
      "version" => 1,
      "status" => "passed",
      "cleanup" => %{"survivors" => 0},
      "source" => Inputs.source(File.cwd!()),
      "source_unchanged" => true,
      "toolchain" => Inputs.toolchain(),
      "software_manifest_sha256" => digest(Path.join(root, "software-manifest.json")),
      "binaries" => manifest["binaries"],
      "native_hosts" => %{
        "normal" => digest(programs.host),
        "sanitized" => digest(programs.sanitized_host)
      }
    }

    unless Map.take(run, Map.keys(expected)) === expected and
             Enum.map(run["lanes"], & &1["lane"]) == @lanes do
      refuse("stale or incomplete software receipt")
    end

    for lane <- run["lanes"] do
      name = lane["lane"]
      file = Path.join(root, "software-run/#{name}-cases.jsonl")
      observed = Run.evaluate(lanes[name]["required"], read!(file))

      unless lane["exit_status"] == 0 and observed["accepted"] and
               observed === lane["evaluation"] and digest(file) == lane["cases_sha256"] do
        refuse("invalid source case results")
      end
    end
  end

  @spec exercise(nil | map(), Path.t()) :: :ok
  def exercise(nil, _), do: :ok

  def exercise(plan, consumer) do
    files = [@driver, @inventory | @support]
    helper = "test/fixtures/archive_joiner_helper.exs"
    File.cp!(helper, Path.join(consumer, "test/test_helper.exs"))

    for file <- files do
      target = Path.join(consumer, file)
      File.mkdir_p!(Path.dirname(target))
      File.cp!(file, target)
      true = digest(file) == digest(target)
    end

    {:ok, driver} = Source.tree_digest(Path.join(consumer, "test"))
    results = Enum.map(@lanes, &lane!(plan, consumer, &1))

    unless prepare(["--commissioning", plan.root]) === plan and
             Source.tree_digest(Path.join(consumer, "test")) == {:ok, driver} do
      refuse("qualification inputs changed")
    end

    IO.puts("Joiner software_run_sha256=#{plan.receipt} driver_tree_sha256=#{driver}")
    Enum.each(results, &IO.puts/1)
    :ok
  end

  defp lane!(plan, consumer, lane) do
    tmp = Path.join(Path.dirname(consumer), "joiner-#{lane}")
    File.mkdir!(tmp)
    File.chmod!(tmp, 0o700)
    cases = Path.join(tmp, "cases.jsonl")

    step = %{
      id: :archive_commissioning,
      executable: System.find_executable("mix"),
      cwd: consumer,
      args: [
        "test",
        @driver,
        "--no-start",
        "--warnings-as-errors",
        "--only",
        "joiner_matrix",
        "--seed",
        "0"
      ],
      env: environment(plan, lane, tmp, cases),
      timeout_ms: 1_200_000,
      cleanup_ms: 5_000,
      output_bytes: 1_048_576
    }

    with true <- interfaces_free?(),
         {:ok, %{exit_status: 0}} <- Command.run(Path.join(plan.root, "bin/build-command"), step),
         true <- interfaces_free?(),
         true <- exact?(plan.required, read!(cases)) do
      "Joiner #{lane} passed=8 cases_sha256=#{digest(cases)}"
    else
      _ -> refuse("installed #{lane} simulation failed or did not release its interfaces")
    end
  end

  @spec exact?([map()], binary()) :: boolean()
  def exact?(required, lines) do
    length(required) == 8 and
      match?(%{"accepted" => true, "cases" => 8, "passed" => 8}, Run.evaluate(required, lines))
  end

  defp interfaces_free? do
    Enum.all?(~w(wthleader wthjoiner), &(File.lstat("/sys/class/net/#{&1}") == {:error, :enoent}))
  end

  defp environment(plan, lane, tmp, cases) do
    programs = plan.programs

    {host, observer, extra} =
      case lane do
        "normal" -> {programs.host, programs.observer, []}
        "sanitized" -> {programs.sanitized_host, programs.sanitized_observer, @sanitizers}
      end

    nodes = Build.fixture(plan.root).node_ids

    [
      {"PATH", System.fetch_env!("PATH")},
      {"HOME", System.get_env("HOME", tmp)},
      {"LANG", "C.UTF-8"},
      {"LC_ALL", "C.UTF-8"},
      {"MIX_ENV", "test"},
      {"HEX_OFFLINE", "1"},
      {"TMPDIR", tmp},
      {"WOTEX_THREAD_HOST", host},
      {"WOTEX_THREAD_RCP", programs.rcp},
      {"WOTEX_THREAD_RCP_SHA256", digest(programs.rcp)},
      {"WOTEX_THREAD_OBSERVER", observer},
      {"WOTEX_THREAD_OBSERVER_SHA256", digest(observer)},
      {"WOTEX_THREAD_NODE_LEADER", Integer.to_string(nodes.leader)},
      {"WOTEX_THREAD_NODE_JOINER", Integer.to_string(nodes.joiner)},
      {"WOTEX_THREAD_CASE_RESULTS", cases}
    ] ++ Map.to_list(Map.take(System.get_env(), ~w(MIX_HOME HEX_HOME ERL_FLAGS))) ++ extra
  end

  defp read!(file) do
    case File.lstat(file) do
      {:ok, %{type: :regular, size: size}} when size in 1..1_048_576 -> File.read!(file)
      _ -> refuse("missing or oversized case evidence")
    end
  end

  defp digest(path) do
    {:ok, hash} = Source.digest(path)
    hash
  end

  defp refuse(message), do: throw({:violation, "Joiner: " <> message})
end
