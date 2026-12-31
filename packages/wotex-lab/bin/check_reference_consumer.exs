# Full reference-consumer gate. It builds the selected WoTEx packages as Hex
# archives, resolves the Lab and Workbench test artifacts from a private local
# registry with Git absent, and runs both suites through a bounded native
# process-group supervisor. Optional service lanes run only when their exact
# prerequisites are provisioned. The dashboard check also requires an explicit
# WOTEX_LAB_GRAFANA=1. Its fixture checks the pinned images without pulling.
#
# Run from this package with:
# `WOTEX_PATH_DEPS=1 mix run --no-start bin/check_reference_consumer.exs`.

Code.require_file("support/archive_repository.exs", __DIR__)
Code.require_file("support/reference_summary.exs", __DIR__)
Code.require_file("support/source_archive.exs", __DIR__)
Code.require_file("support/reference_inputs.exs", __DIR__)
Code.require_file("support/reference_runner.exs", __DIR__)
Code.require_file("support/reference_services.exs", __DIR__)
Code.require_file("support/work_directory.exs", __DIR__)
Code.require_file("support/child_environment.exs", __DIR__)

defmodule Wotex.Lab.Check.ReferenceConsumer do
  @moduledoc false

  alias Wotex.Lab.Check.{
    ArchiveRepository,
    ChildEnvironment,
    ReferenceInputs,
    ReferenceRunner,
    ReferenceServices,
    ReferenceSummary,
    SourceArchive
  }

  alias Wotex.Lab.Evidence.{Digest, Record}

  @deadline_ms 1_800_000
  @output_bytes 8_388_608
  @seed 1
  @large_tests ~w(--only reference_large_file
                  test/wotex_lab_workbench/hosted_investigation_test.exs
                  test/wotex_lab_workbench/documentation_publication_test.exs)
  @formal_tests ~w(--only reference_formal
                  test/wotex_lab_workbench/formal_test.exs
                  test/wotex_lab_workbench/sessions_room_test.exs
                  test/wotex_lab_workbench_web/workbench_live_test.exs)
  @packages [
    {:wotex, "wotex"},
    {:wotex_nx, "wotex-nx"},
    {:wotex_runtime, "wotex-runtime"},
    {:wotex_directory, "wotex-directory"},
    {:wotex_continuum, "wotex-continuum"},
    {:wotex_binding_http, "wotex-binding-http"},
    {:wotex_binding_mqtt, "wotex-binding-mqtt"},
    {:wotex_modbus, "wotex-modbus"},
    {:wotex_conformance, "wotex-conformance"},
    {:wotex_lab, "wotex-lab"}
  ]
  @native_packages ~w(baml_elixir ex_maude explorer mdex_native)a
  @workbench_patterns (SourceArchive.workbench_patterns() -- ["priv/static/**/*"]) ++
                        ~w(priv/static/brand/**/* priv/static/contract-assets/**/* priv/static/css/**/*
                          priv/static/icons/**/* priv/static/robots.txt)
  @checkout ~w(cookbook_catalogue cookbook graph source_archive renderer_sources
               docs/checkout docs/cohort_resolver docs/publication_workflow docs/source_tree docs/staging)
            |> Enum.map(&"test/wotex/lab/#{&1}_test.exs")

  @spec run() :: :ok
  def run do
    root = Path.expand("..", __DIR__)
    host_source = Path.join(root, "hosts/workbench")
    File.cd!(root)

    System.get_env("WOTEX_PATH_DEPS") == "1" ||
      abort("reference source admission requires explicit WOTEX_PATH_DEPS=1")

    source_cohort?() || abort("reference preflight refused unreviewed workspace source drift")

    work = Wotex.Lab.Check.WorkDirectory.create!(root, :reference)
    started = System.monotonic_time()
    identities = source_identities(root, host_source)
    engine = maude_engine()
    runner = ReferenceRunner.build!(root, work)
    lanes = lanes(engine, runner, work)
    IO.puts("lanes: " <> Enum.map_join(lanes, ", ", fn {lane, on?} -> "#{lane}=#{on?}" end))

    checkout = checkout!(root, host_source, work)
    hosted = Path.join(work, "hosted")
    runtime = System.find_executable("escript") || abort("escript is unavailable")
    :ok = Mix.Tasks.Wotex.Lab.Hosted.Artifact.build(hosted, runtime)
    manifest = Digest.file!(Path.join(hosted, "native-build.json"))
    tarballs = Path.join(work, "tarballs")
    File.mkdir!(tarballs)
    local = ArchiveRepository.build_archives!(root, @packages, tarballs)
    local_names = MapSet.new(local, & &1.name)

    public =
      ArchiveRepository.copy_public_archives!(
        [Path.join(root, "mix.lock"), Path.join(host_source, "mix.lock")],
        tarballs,
        local_names
      )

    admitted = local ++ public
    native = admit_native_artifacts(work, host_source)
    :ok = ReferenceInputs.stage_audit(Path.expand("../..", root), work, identities.audit)
    lab_consumer = lab_consumer!(work, root, local)
    {workbench_archive, workbench_consumer} = workbench_consumer!(work, host_source, lab_consumer)
    registry = ArchiveRepository.build_registry!(work, tarballs)
    {httpd, port} = ArchiveRepository.serve!(work, registry)

    try do
      bin = ArchiveRepository.restricted_path!(work)
      environment = environment(work, port, bin)
      assert_git_absent!(bin, environment)

      lab_graph = resolve!(lab_consumer, environment, "Lab")
      lab_resolved = inspect_graph!(lab_consumer, admitted, lab_graph, local_names)
      compile!(lab_consumer, environment, "Lab")
      lab_result = suite!(runner, lab_consumer, environment ++ lab_lane_env(lanes, engine), work)
      File.write!(Path.join(work, "lab-test-output.txt"), lab_result.output)

      workbench_graph = resolve!(workbench_consumer, environment, "Workbench")

      workbench_resolved =
        inspect_graph!(workbench_consumer, admitted, workbench_graph, local_names)

      compile!(workbench_consumer, environment, "Workbench")
      check_mqtt_build!(workbench_consumer, environment)
      frontend!(workbench_consumer, environment)

      worker_env = [
        {"WOTEX_LAB_REFERENCE_HOSTED", hosted},
        {"WOTEX_LAB_REFERENCE_MANIFEST", manifest},
        {"WOTEX_LAB_REFERENCE_RUNTIME", runtime}
      ]

      workbench_result =
        suite!(
          runner,
          workbench_consumer,
          environment ++
            workbench_lane_env(lanes) ++
            [
              {"WOTEX_LAB_REFERENCE_OVERSIZED_SITE", oversized_site!(work)},
              {"WOTEX_LAB_REFERENCE_STORYBOOK", Path.join(work, "storybook")},
              {"WOTEX_LAB_REFERENCE_STORYBOOK_MANIFEST", checkout.storybook}
            ],
          work,
          ~w(--exclude reference_large_file)
        )

      File.write!(Path.join(work, "workbench-test-output.txt"), workbench_result.output)

      large_result =
        suite!(runner, workbench_consumer, environment ++ worker_env, work, @large_tests)

      File.write!(Path.join(work, "workbench-large-test-output.txt"), large_result.output)
      large_summary = ReferenceSummary.parse(large_result.output)

      large_passed? =
        successful?(large_result, large_summary) and match?({:ok, %{tests: 2}}, large_summary)

      formal = formal_suite!(runner, workbench_consumer, environment, work, engine)
      lab_summary = ReferenceSummary.parse(lab_result.output)
      workbench_summary = ReferenceSummary.parse(workbench_result.output)

      unchanged? = unchanged_source?(identities, root, host_source, work)

      elapsed = elapsed_ms(started)

      evidence =
        record(
          root,
          work,
          %{
            checkout: checkout,
            manifest: manifest,
            lanes: lanes,
            admitted: admitted,
            native: native,
            runner: runner,
            workbench_archive: workbench_archive,
            lab_result: lab_result,
            workbench_result: workbench_result,
            large_result: large_result,
            large_summary: large_summary,
            large_passed?: large_passed?,
            formal: formal,
            lab_summary: lab_summary,
            workbench_summary: workbench_summary,
            lab_resolved: lab_resolved,
            workbench_resolved: workbench_resolved,
            identities: identities,
            unchanged?: unchanged?,
            elapsed: elapsed
          }
        )

      cleanup(work, tarballs, registry)
      IO.puts("evidence retained at #{evidence}")

      (successful?(lab_result, lab_summary) and
         successful?(workbench_result, workbench_summary) and large_passed? and
         formal.status in [:pass, :not_run] and unchanged?) ||
        abort("reference programme failed, emitted an invalid summary or changed source")

      IO.puts(
        "reference consumer: Lab and Workbench artifact cohorts passed with bounded output, verified descendant cleanup and Git absent"
      )
    after
      :inets.stop(:httpd, httpd)
    end
  end

  # Never inherit unselected service lanes, production settings or a path
  # to an external fixture. Each invocation adds only its own inputs.
  defp isolated_environment do
    lab =
      for {name, _} <- System.get_env(), String.starts_with?(name, "WOTEX_LAB_"), do: {name, nil}

    Enum.uniq(ChildEnvironment.scrubbed() ++ lab)
  end

  defp environment(work, port, bin) do
    overrides = [
      {"HEX_NO_UPDATE_CHECK", "1"},
      {"WOTEX_LAB_REFERENCE_ARCHIVE", "1"},
      {"RUSTLER_PRECOMPILED_GLOBAL_CACHE_PATH", Path.join(work, "native_cache")}
      | ArchiveRepository.environment(work, port, bin, "test")
    ]

    Enum.uniq_by(overrides ++ isolated_environment(), &elem(&1, 0))
  end

  defp lab_consumer!(work, root, local) do
    archive = Enum.find_value(local, fn item -> if item.name == "wotex_lab", do: item.path end)
    archive || abort("the Lab archive is absent")
    consumer = Path.join(work, "packages/lab-consumer")
    File.mkdir!(Path.dirname(consumer))
    unpack_hex!(archive, consumer, work)

    harness =
      ReferenceInputs.files(root)
      |> Enum.filter(fn path ->
        relative = Path.relative_to(path, root)

        (String.starts_with?(relative, ["test/", "config/", "bin/"]) or relative == "mix.lock") and
          relative not in @checkout
      end)

    copy_files!(root, consumer, harness)
    consumer
  end

  defp unpack_hex!(archive, consumer, work) do
    outer = Path.join(work, "lab-package")
    File.mkdir!(outer)
    File.mkdir!(consumer)

    case :erl_tar.extract(String.to_charlist(archive), cwd: String.to_charlist(outer)) do
      :ok -> :ok
      {:error, reason} -> abort("Lab archive extraction failed: #{inspect(reason)}")
    end

    contents = Path.join(outer, "contents.tar.gz")
    File.regular?(contents) || abort("Lab archive has no contents payload")

    case :erl_tar.extract(String.to_charlist(contents), [
           :compressed,
           cwd: String.to_charlist(consumer)
         ]) do
      :ok -> :ok
      {:error, reason} -> abort("Lab contents extraction failed: #{inspect(reason)}")
    end

    reject_symlinks!(consumer)
  end

  defp workbench_consumer!(work, source, lab_consumer) do
    archive = Path.join(work, "wotex-lab-workbench-reference.tar")
    SourceArchive.create!(source, @workbench_patterns, archive)
    consumer = Path.join(lab_consumer, "hosts/workbench")
    File.mkdir_p!(consumer)

    case :erl_tar.extract(String.to_charlist(archive), cwd: String.to_charlist(consumer)) do
      :ok -> :ok
      {:error, reason} -> abort("Workbench reference extraction failed: #{inspect(reason)}")
    end

    reject_symlinks!(consumer)
    {archive, consumer}
  end

  # The reader must reject an existing 256 MiB + 1 byte site. Its test
  # process has an 8 MiB write limit, so supply a sparse, read-only input
  # on the consumer's filesystem, outside either extracted project.
  defp oversized_site!(work) do
    path = Path.join(work, "packages/oversized-site.etf")

    :ok =
      File.open!(path, [:write, :binary, :exclusive], fn file ->
        :file.pwrite(file, 256 * 1024 * 1024, "!")
      end)

    File.chmod!(path, 0o400)
    path
  end

  defp copy_files!(root, target, files) do
    Enum.each(files, fn source ->
      symlink?(source) && abort("reference harness contains a symlink")
      destination = Path.join(target, Path.relative_to(source, root))
      File.mkdir_p!(Path.dirname(destination))
      File.cp!(source, destination)
    end)
  end

  defp reject_symlinks!(root) do
    root
    |> Path.join("**/*")
    |> Path.wildcard(match_dot: true)
    |> Enum.each(fn path ->
      symlink?(path) &&
        abort("reference artifact contains a symlink: #{Path.relative_to(path, root)}")
    end)
  end

  defp symlink?(path), do: match?({:ok, %File.Stat{type: :symlink}}, File.lstat(path))

  defp assert_git_absent!(bin, env) do
    shell = Path.join(bin, "sh")
    File.regular?(shell) || abort("restricted reference PATH has no shell for its Git sentinel")

    case System.cmd(shell, ["-c", "command -v git >/dev/null 2>&1"],
           env: env,
           stderr_to_stdout: true
         ) do
      {_, 1} -> :ok
      {_, status} -> abort("Git sentinel failed closed with status #{status}")
    end
  end

  defp checkout!(root, host_source, work) do
    env = [
      {"MIX_ENV", "test"},
      {"WOTEX_PATH_DEPS", "1"} | isolated_environment()
    ]

    args = ["test", "--no-color", "--seed", Integer.to_string(@seed) | @checkout]
    output = ArchiveRepository.run!(root, env, args, "reference checkout checks", @deadline_ms)
    summary = ReferenceSummary.parse(output)
    ReferenceSummary.successful?(0, summary) || abort("invalid checkout summary")
    {:ok, counts} = summary

    script = Path.join(root, "bin/support/reference_storybook.exs")

    ArchiveRepository.run!(
      host_source,
      env,
      ["run", "--no-start", script, work],
      "repeated Storybook production",
      @deadline_ms
    )

    path = Path.join(work, "storybook/storybook-manifest.json")
    revision = ArchiveRepository.revision(root)
    %{"source_revision" => ^revision} = Jason.decode!(File.read!(path))
    Map.put(counts, :storybook, Digest.file!(path))
  end

  defp compile!(consumer, env, label) do
    ArchiveRepository.run!(
      consumer,
      env,
      ["deps.compile"],
      "#{label} locked artifact compilation",
      @deadline_ms
    )
  end

  defp frontend!(consumer, env) do
    for args <- [
          ["install", "--offline", "--frozen-lockfile", "--ignore-scripts"],
          ["run", "build"]
        ] do
      ArchiveRepository.run!(
        consumer,
        env,
        ["cmd", "pnpm" | args],
        "Workbench locked frontend",
        @deadline_ms
      )
    end
  end

  defp resolve!(consumer, env, label) do
    path = Path.join(consumer, "mix.lock")
    public = ArchiveRepository.read_lock!(path)

    ArchiveRepository.run!(
      consumer,
      env,
      ["deps.get"],
      "#{label} private registry resolution",
      @deadline_ms
    )

    local = Keyword.keys(@packages)
    resolved = ArchiveRepository.read_lock!(path)

    Map.drop(resolved, local) == public ||
      abort("#{label} public dependency lock changed")

    ArchiveRepository.run!(
      consumer,
      env,
      ["deps.get", "--check-locked"],
      "#{label} artifact dependency resolution",
      @deadline_ms
    )

    tree =
      ArchiveRepository.run!(
        consumer,
        env,
        ["deps.tree"],
        "#{label} artifact dependency graph",
        @deadline_ms
      )

    String.contains?(tree, "path:") && abort("#{label} dependency graph contains a path")
    String.contains?(tree, "git:") && abort("#{label} dependency graph contains Git")
    tree
  end

  defp inspect_graph!(consumer, admitted, tree, local_names) do
    lock = ArchiveRepository.read_lock!(Path.join(consumer, "mix.lock"))
    by_name = Map.new(lock, fn {name, entry} -> {Atom.to_string(name), entry} end)
    archives = Map.new(admitted, &{{&1.name, &1.version}, &1})

    resolved =
      tree
      |> active_packages()
      |> Enum.map(fn name ->
        entry = Map.fetch!(by_name, name)

        (is_tuple(entry) and elem(entry, 0) == :hex) ||
          abort("#{name} did not resolve from a Hex archive")

        version = elem(entry, 2)
        archive = Map.get(archives, {name, version}) || abort("#{name} #{version} was not admitted")
        %{name: name, version: version, archive: Digest.file!(archive.path)}
      end)

    resolved_names = MapSet.new(resolved, & &1.name)

    local_names
    |> MapSet.intersection(MapSet.new(Map.keys(by_name)))
    |> Enum.each(fn name ->
      MapSet.member?(resolved_names, name) || abort("artifact graph omitted local package #{name}")
    end)

    resolved
  end

  # The host overrides the TCP build options omitted from Hex metadata.
  # Check the resolved version against Lab's actual archived requirement.
  defp check_mqtt_build!(consumer, env) do
    lock = ArchiveRepository.read_lock!(Path.join(consumer, "mix.lock"))
    {:hex, :wotex_lab, _, _, _, dependencies, _, _} = Map.fetch!(lock, :wotex_lab)
    {:emqtt, requirement, _} = List.keyfind(dependencies, :emqtt, 0)
    {:hex, :emqtt, version, _, _, _, _, _} = Map.fetch!(lock, :emqtt)
    Version.match?(version, requirement) || abort("the MQTT client disagrees with the Lab archive")

    builds = Path.join(consumer, "_build/test/lib")
    File.regular?(Path.join(builds, "emqtt/ebin/emqtt.beam")) || abort("missing test MQTT client")
    File.regular?(Path.join(builds, "quicer/ebin/quicer.beam")) && abort("unexpected QUIC build")

    production =
      consumer
      |> ArchiveRepository.run!(
        List.keystore(env, "MIX_ENV", 0, {"MIX_ENV", "prod"}),
        ["deps.tree", "--only", "prod"],
        "Workbench production dependency graph",
        @deadline_ms
      )
      |> active_packages()

    "wotex_lab" in production || abort("the production host omitted the Lab")

    Enum.any?(production, &(&1 in ~w(emqtt quicer))) &&
      abort("test MQTT selection leaked to production")
  end

  defp active_packages(tree) do
    tree
    |> String.split("\n", trim: true)
    |> Enum.drop(1)
    |> Enum.map(fn line ->
      case Regex.run(~r/([a-z][a-z0-9_]*)\s+(?:==|~>|>=|<=|>|<|\d)/, line) do
        [_, name] -> name
        nil -> abort("dependency tree line is malformed: #{inspect(line)}")
      end
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp suite!(runner, consumer, env, work, args \\ []) do
    bin = env |> Enum.find_value(fn {key, value} -> if key == "PATH", do: value end)
    restricted_mix = Path.join(bin, "mix")
    File.regular?(restricted_mix) || abort("restricted reference PATH has no Mix executable")

    ReferenceServices.run!(work, Map.new(env), &docker!(runner, work, &1), fn scoped ->
      ReferenceRunner.run!(
        runner,
        consumer,
        restricted_mix,
        ["test", "--no-color", "--seed", Integer.to_string(@seed) | args],
        file_profile: if(args == @large_tests, do: :workbench, else: :standard),
        deadline_ms: @deadline_ms,
        output_bytes: @output_bytes,
        env: Map.to_list(scoped),
        temp_dir: work
      )
    end)
  end

  defp docker!(runner, work, args) do
    case docker(runner, work, args) do
      %{status: 0, outcome: "exit", cleanup: :ok, output: output} -> output
      _ -> raise "reference fixture cleanup command failed"
    end
  end

  defp docker(runner, work, args) do
    if executable = System.find_executable("docker") do
      ReferenceRunner.run!(runner, work, executable, args,
        deadline_ms: 10_000,
        output_bytes: 16_384,
        env: ChildEnvironment.scrubbed(),
        temp_dir: work
      )
    end
  end

  defp successful?(result, summary) do
    result.cleanup == :ok and result.outcome == "exit" and
      ReferenceSummary.successful?(result.status, summary)
  end

  defp formal_suite!(_, _, _, _, nil) do
    %{status: :not_run, fixtures: %{}, outcomes: %{}}
  end

  defp formal_suite!(runner, consumer, env, work, engine) do
    env =
      env ++ [{"WOTEX_LAB_MAUDE", engine.path}, {"WOTEX_LAB_REFERENCE_MAUDE_DIGEST", engine.digest}]

    result = suite!(runner, consumer, env, work, @formal_tests)
    File.write!(Path.join(work, "workbench-formal-test-output.txt"), result.output)
    summary = ReferenceSummary.parse(result.output)
    counts = counts(summary, result)
    unchanged? = Digest.file(engine.path) == {:ok, engine.digest}

    passed? = successful?(result, summary) and counts.tests == 3 and unchanged?

    %{
      status: suite_status(passed?),
      fixtures: %{"maude" => engine.digest},
      outcomes: %{
        formal_tests: counts.tests,
        formal_failures: counts.failures,
        formal_excluded: counts.excluded,
        formal_exit_status: counts.exit_status,
        formal_output_bytes: counts.output_bytes,
        formal_summary_valid: match?({:ok, _}, summary),
        formal_engine_unchanged: unchanged?
      }
    }
  end

  defp lanes(engine, runner, work) do
    images = ReferenceServices.images()

    %{
      broker: image?(runner, work, images.broker),
      grafana: System.get_env("WOTEX_LAB_GRAFANA") == "1",
      greptime: image?(runner, work, images.greptime),
      maude: engine != nil
    }
  end

  defp lab_lane_env(lanes, engine) do
    if(lanes.broker, do: [{"WOTEX_LAB_BROKER", "1"}], else: [{"WOTEX_LAB_BROKER", nil}]) ++
      if(lanes.greptime,
        do: [{"WOTEX_LAB_GREPTIME", "1"}],
        else: [{"WOTEX_LAB_GREPTIME", nil}]
      ) ++
      if(lanes.maude,
        do: [{"WOTEX_LAB_MAUDE", engine.path}],
        else: [{"WOTEX_LAB_MAUDE", nil}]
      )
  end

  defp workbench_lane_env(lanes) do
    if(lanes.greptime,
      do: [{"WOTEX_LAB_GREPTIME", "1"}],
      else: [{"WOTEX_LAB_GREPTIME", nil}]
    ) ++
      if(lanes.grafana,
        do: [{"WOTEX_LAB_GRAFANA", "1"}],
        else: [{"WOTEX_LAB_GRAFANA", nil}]
      )
  end

  defp image?(runner, work, image) do
    args = ["image", "inspect", "--format", "{{.Id}}", image]
    match?(%{status: 0, outcome: "exit", cleanup: :ok}, docker(runner, work, args))
  end

  defp maude_engine do
    with path when is_binary(path) <- System.get_env("WOTEX_LAB_MAUDE"),
         true <- File.regular?(path) do
      %{path: Path.expand(path), digest: Digest.file!(path)}
    else
      _ -> nil
    end
  end

  defp admit_native_artifacts(work, host_source) do
    lock = ArchiveRepository.read_lock!(Path.join(host_source, "mix.lock"))
    source = native_cache()
    target = Path.join(work, "native_cache")
    File.mkdir!(target)

    Enum.map(@native_packages, fn package ->
      version =
        case Map.fetch!(lock, package) do
          {:hex, _, version, _, _, _, "hexpm", _} -> version
          other -> abort("unsupported native package lock entry for #{package}: #{inspect(other)}")
        end

      architecture = List.to_string(:erlang.system_info(:system_architecture))

      matches =
        Path.wildcard(Path.join(source, "*#{package}*-v#{version}-*-#{architecture}.*.tar.gz"))

      case matches do
        [path] ->
          copy = Path.join(target, Path.basename(path))
          File.cp!(path, copy)
          %{name: Atom.to_string(package), version: version, path: copy}

        [] ->
          abort("precompiled artifact for #{package} #{version} is absent from the local cache")

        many ->
          abort("ambiguous precompiled artifacts for #{package} #{version}: #{inspect(many)}")
      end
    end)
  end

  defp native_cache do
    System.get_env("RUSTLER_PRECOMPILED_GLOBAL_CACHE_PATH") ||
      :user_cache
      |> :filename.basedir("rustler_precompiled/precompiled_nifs")
      |> to_string()
  end

  defp unchanged_source?(original, root, host_source, work) do
    original == source_identities(root, host_source) and
      ReferenceInputs.audit_digest(work) == {:ok, original.audit} and source_cohort?()
  end

  defp source_identities(root, host_source) do
    {:ok, lab} = ReferenceInputs.digest(root)
    {:ok, workbench} = Digest.tree(host_source, @workbench_patterns)
    modbus_source = Path.expand("../wotex-modbus", root)
    File.regular?(Path.join(modbus_source, "mix.exs")) || abort("the Modbus source is absent")

    {:ok, modbus} =
      Digest.tree(
        modbus_source,
        ~w(lib/**/* test/**/* priv/**/* mix.exs mix.lock README.md CHANGELOG.md LICENSE NOTICE usage-rules.md)
      )

    {:ok, audit} = ReferenceInputs.audit_digest(Path.expand("../..", root))
    %{lab: lab, workbench: workbench, modbus: modbus, audit: audit}
  end

  defp source_cohort? do
    case System.cmd("elixir", ["bin/check_source_cohort.exs"],
           env: ChildEnvironment.scrubbed(),
           stderr_to_stdout: true
         ) do
      {_, 0} ->
        true

      {output, _} ->
        IO.puts(:stderr, output)
        false
    end
  end

  defp record(root, work, result) do
    %{
      lanes: lanes,
      admitted: admitted,
      native: native,
      runner: runner,
      workbench_archive: workbench_archive,
      lab_result: lab_result,
      workbench_result: workbench_result,
      lab_summary: lab_summary,
      workbench_summary: workbench_summary,
      lab_resolved: lab_resolved,
      workbench_resolved: workbench_resolved,
      identities: identities,
      unchanged?: unchanged?,
      elapsed: elapsed
    } = result

    source_tree_digest =
      Digest.bytes(
        Enum.join([identities.lab, identities.workbench, identities.modbus, identities.audit], "\n")
      )

    {:ok, lock_digest} = Digest.tree(root, ["mix.lock", "hosts/workbench/mix.lock"])
    lab_passed? = successful?(lab_result, lab_summary)
    workbench_passed? = successful?(workbench_result, workbench_summary)

    passed? =
      lab_passed? and workbench_passed? and result.large_passed? and
        result.formal.status in [:pass, :not_run] and unchanged?

    dependencies =
      admitted
      |> Enum.map(&%{name: &1.name, version: &1.version, archive: Digest.file!(&1.path)})
      |> Kernel.++(
        Enum.map(
          native,
          &%{
            name: "native:#{&1.name}",
            version: &1.version,
            archive: Digest.file!(&1.path)
          }
        )
      )
      |> Enum.uniq_by(&{&1.name, &1.version, &1.archive})
      |> Enum.sort_by(&{&1.name, &1.version})

    assertions = [
      %{id: "WLB-C10:reference-consumer:checkout-tests", status: :pass},
      %{id: "WLB-C10:reference-consumer:mqtt-test-build", status: :pass},
      %{id: "WLB-C10:reference-consumer:lab-suite", status: suite_status(lab_passed?)},
      %{
        id: "WLB-C10:reference-consumer:workbench-suite",
        status: suite_status(workbench_passed?)
      },
      %{
        id: "WLB-C10:reference-consumer:workbench-large-files",
        status: suite_status(result.large_passed?)
      },
      %{id: "WLB-C10:reference-consumer:workbench-formal", status: result.formal.status},
      %{id: "WLB-C10:reference-consumer:unchanged-source", status: suite_status(unchanged?)},
      %{id: "WLB-C10:reference-consumer:runner-containment", status: suite_status(passed?)},
      %{
        id: "WLB-C10:reference-consumer:service-cleanup",
        status: if(lanes.broker or lanes.greptime, do: :pass, else: :not_run)
      },
      %{
        id: "WLB-C10:reference-consumer:complete-reference-programme",
        status: suite_status(passed?)
      }
      | Enum.map(lanes, fn {lane, on?} ->
          %{
            id: "WLB-C10:reference-consumer:lane:#{lane}",
            status: if(on?, do: suite_status(passed?), else: :not_run)
          }
        end)
    ]

    lab = counts(lab_summary, lab_result)
    workbench = counts(workbench_summary, workbench_result)
    large = counts(result.large_summary, result.large_result)

    {:ok, evidence} =
      Record.new(
        scenario_id: "reference-consumer:artifact-cohort",
        revision: ArchiveRepository.revision(root),
        attempt: 1,
        source_tree_digest: source_tree_digest,
        lock_digest: lock_digest,
        dependencies: dependencies,
        fixtures: Map.merge(result.formal.fixtures, ReferenceServices.fixtures(lanes)),
        seed: @seed,
        toolchain: Digest.toolchain(Nx.BinaryBackend),
        budgets: %{
          deadline_ms: @deadline_ms,
          output_bytes: @output_bytes,
          workbench_large_file_bytes: 67_108_864
        },
        inputs: [
          "modbus-source:#{identities.modbus}",
          "audit-warning:#{identities.audit}",
          "hosted-manifest:#{result.manifest}",
          "storybook-manifest:#{result.checkout.storybook}",
          "runner:#{runner.digest}",
          "workbench-source:#{Digest.file!(workbench_archive)}",
          "lab-resolved:#{length(lab_resolved)}",
          "workbench-resolved:#{length(workbench_resolved)}"
        ],
        assertions: assertions,
        outcomes:
          Map.merge(result.formal.outcomes, %{
            checkout_tests: result.checkout.tests,
            checkout_excluded: result.checkout.excluded,
            lab_summary_valid: match?({:ok, _}, lab_summary),
            workbench_summary_valid: match?({:ok, _}, workbench_summary),
            lab_tests: lab.tests,
            lab_failures: lab.failures,
            lab_excluded: lab.excluded,
            lab_exit_status: lab.exit_status,
            lab_output_bytes: lab.output_bytes,
            workbench_tests: workbench.tests,
            workbench_failures: workbench.failures,
            workbench_excluded: workbench.excluded,
            workbench_exit_status: workbench.exit_status,
            workbench_output_bytes: workbench.output_bytes,
            large_summary_valid: match?({:ok, _}, result.large_summary),
            large_tests: large.tests,
            large_failures: large.failures,
            large_excluded: large.excluded,
            large_exit_status: large.exit_status,
            large_output_bytes: large.output_bytes,
            git_on_path: false,
            source_artifacts: true,
            archive_only_dependencies: true
          }),
        durations: %{gate_ms: elapsed},
        cleanup: %{
          status: if(passed?, do: :ok, else: :failed),
          details: %{
            runner: "native process group",
            retained: "evidence.json and bounded suite outputs"
          }
        }
      )

    {:ok, bytes} = Record.encode(evidence)
    path = Path.join(work, "evidence.json")
    File.write!(path, bytes)
    path
  end

  defp counts({:ok, counts}, result),
    do: Map.merge(counts, %{exit_status: result.status, output_bytes: result.output_bytes})

  defp counts({:error, _}, result) do
    %{
      tests: 0,
      failures: 0,
      excluded: 0,
      exit_status: result.status,
      output_bytes: result.output_bytes
    }
  end

  defp cleanup(work, tarballs, registry) do
    String.contains?(work, ".archive-check.reference-") ||
      abort("refusing unsafe reference cleanup")

    Enum.each(
      [
        tarballs,
        Path.join(work, "packages"),
        Path.join(work, "tooling"),
        registry,
        Path.join(work, "hosted"),
        Path.join(work, "storybook"),
        Path.join(work, "storybook-repeat"),
        Path.join(work, "lab-package"),
        Path.join(work, "bin"),
        Path.join(work, "hex_home"),
        Path.join(work, "native_cache"),
        Path.join(work, "reference-runner-target"),
        Path.join(work, "wotex-lab-workbench-reference.tar")
      ],
      &File.rm_rf!/1
    )

    File.rm(Path.join(work, "registry_key.pem"))
  end

  defp suite_status(true), do: :pass
  defp suite_status(_), do: :fail

  defp elapsed_ms(started) do
    System.convert_time_unit(System.monotonic_time() - started, :native, :millisecond)
  end

  defp abort(message) do
    IO.puts(:stderr, message)
    System.halt(1)
  end
end

Wotex.Lab.Check.ReferenceConsumer.run()
