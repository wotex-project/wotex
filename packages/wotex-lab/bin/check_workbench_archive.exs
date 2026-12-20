# Workbench archive gate: a source artifact for the explicit host resolves the
# full profile from admitted package archives with Git unavailable, compiles in
# production and emits an executable release. Runs through Mix:
# `mix run --no-start bin/check_workbench_archive.exs`.

Code.require_file("support/work_directory.exs", __DIR__)
Code.require_file("support/archive_repository.exs", __DIR__)
Code.require_file("support/release_review.exs", __DIR__)
Code.require_file("support/renderer_sources.exs", __DIR__)
Code.require_file("support/child_environment.exs", __DIR__)
Code.require_file("support/workbench_browser.exs", __DIR__)

defmodule Wotex.Lab.Check.WorkbenchArchive do
  @moduledoc false

  alias Wotex.Lab.Check.{ArchiveRepository, ChildEnvironment, ReleaseReview, RendererSources}
  alias Wotex.Lab.Evidence.{Digest, Record}

  @packages [
    {:wotex, "wotex"},
    {:wotex_nx, "wotex-nx"},
    {:wotex_runtime, "wotex-runtime"},
    {:wotex_modbus, "wotex-modbus"},
    {:wotex_directory, "wotex-directory"},
    {:wotex_continuum, "wotex-continuum"},
    {:wotex_binding_http, "wotex-binding-http"},
    {:wotex_binding_mqtt, "wotex-binding-mqtt"},
    {:wotex_lab, "wotex-lab"}
  ]
  @source_entries ~w(config lib priv/static priv/seeds priv/seeds.exs README.md mix.exs mix.lock)
  @native_packages ~w(baml_elixir ex_maude explorer)a
  @deadline_ms 900_000
  @cohort ~w(hosts/workbench/config/**/* hosts/workbench/lib/**/*
             hosts/workbench/tools/documentation/browser_fixture.exs
             hosts/workbench/tools/documentation/browser_fixture_support.exs
             hosts/workbench/tools/documentation/stage_release.exs
             hosts/workbench/storybook/**/*
             hosts/workbench/priv/static/**/* hosts/workbench/priv/seeds.exs
             hosts/workbench/priv/seeds/**/*
             hosts/workbench/README.md hosts/workbench/mix.exs hosts/workbench/mix.lock
             hosts/workbench/package.json hosts/workbench/pnpm-lock.yaml
             bin/check_workbench_archive.exs bin/support/archive_repository.exs
             bin/support/child_environment.exs bin/support/release_review.exs
             bin/support/renderer_sources.exs bin/support/workbench_browser.exs
             hosts/workbench/test/test_helper.exs hosts/workbench/test/e2e/archive_journeys_test.exs
             hosts/workbench/test/e2e/documentation_publication_test.exs
             hosts/workbench/test/support/browser_accessibility.ex
             hosts/workbench/test/support/documentation_browser.ex
             hosts/workbench/test/support/documentation_server.ex
             hosts/workbench/test/support/reader_viewport.ex
             hosts/workbench/test/support/publication_batches.ex
             bin/support/work_directory.exs priv/provenance/workbench-bom.cdx.json
             priv/provenance/wotex-lab-api.json
             priv/provenance/wotex-lab-compatibility.json)

  @spec run([String.t()]) :: :ok
  def run(argv) do
    {output, candidates, selection, browser?} = options!(argv)
    root = Path.expand("..", __DIR__)
    host_source = Path.join(root, "hosts/workbench")
    work = Wotex.Lab.Check.WorkDirectory.create!(root, :workbench_archive)
    tarballs = Path.join(work, "tarballs")
    File.mkdir!(tarballs)
    started = System.monotonic_time()

    overrides =
      for {app, source} <- candidates do
        ArchiveRepository.build_archive!(app, source, tarballs)
      end

    local = ArchiveRepository.build_archives!(root, @packages, tarballs) ++ overrides

    local_names = MapSet.new(local, & &1.name)

    public =
      ArchiveRepository.copy_public_archives!(
        [Path.join(host_source, "mix.lock")],
        tarballs,
        local_names
      )

    admitted = local ++ public
    native = admit_native_artifacts(work, host_source)
    documentation = stage_documentation!(work, host_source, candidates, selection)
    source_archive = build_source_archive(work, host_source, documentation, overrides)
    consumer = extract_source_archive(work, source_archive)
    registry = ArchiveRepository.build_registry!(work, tarballs)
    {httpd, port} = ArchiveRepository.serve!(work, registry)

    try do
      bin = ArchiveRepository.restricted_path!(work)

      env = [
        {"RUSTLER_PRECOMPILED_GLOBAL_CACHE_PATH", Path.join(work, "native_cache")}
        | RendererSources.environment([]) ++ ArchiveRepository.environment(work, port, bin)
      ]

      run!(consumer, env, ["deps.get", "--only", "prod"], "Workbench dependency resolution")
      tree = run!(consumer, env, ["deps.tree", "--only", "prod"], "Workbench dependency graph")
      check_tree!(tree)
      resolved = inspect_graph(consumer, admitted, tree)
      check_sbom!(root, ReleaseReview.bom!(consumer, resolved, admitted))
      run!(consumer, env, ["compile", "--warnings-as-errors"], "Workbench compilation")
      run!(consumer, env, ["release", "--overwrite"], "Workbench release")
      archive = release_archive!(work, consumer)
      browser = if browser?, do: {host_source, candidates, selection}
      checks = extracted_smoke!(archive, browser)
      hosted = Digest.file!(Path.join(documentation, ".wotex/hosted-site.json"))
      kind = if selection == :fixture, do: "fixture", else: "release"

      artifacts = [
        "documentation:#{kind}:#{hosted}" | export_artifacts(output, archive, source_archive)
      ]

      File.rm!(archive)
      elapsed = elapsed_ms(started)

      evidence =
        record(
          root,
          work,
          source_archive,
          admitted,
          native,
          resolved,
          checks,
          artifacts,
          elapsed
        )

      cleanup(work, source_archive, tarballs, consumer, registry)

      IO.puts(
        "workbench archive: production release built from #{length(resolved)} admitted archives without Git"
      )

      IO.puts("evidence retained at #{evidence}")
    after
      :inets.stop(:httpd, httpd)
    end
  end

  defp stage_documentation!(work, host_source, candidates, selection) do
    destination = Path.join(work, "documentation-fixture")
    arguments = documentation_arguments(host_source, destination, selection)

    environment = [
      {"MIX_ENV", "test"},
      {"WOTEX_PATH_DEPS", "1"}
      | RendererSources.environment(candidates) ++ ChildEnvironment.scrubbed()
    ]

    {log, status} =
      System.cmd(
        "mix",
        ["run", "--no-start" | arguments],
        cd: host_source,
        env: environment,
        stderr_to_stdout: true
      )

    status == 0 || abort("Workbench documentation staging failed (#{status}):\n#{log}")

    File.regular?(Path.join(destination, ".wotex/site.etf")) ||
      abort("Workbench documentation staging omitted the hosted site")

    destination
  end

  defp documentation_arguments(host_source, destination, :fixture) do
    pagefind = Path.join(host_source, "node_modules/.bin/pagefind")
    File.regular?(pagefind) || abort("Pagefind is absent from the Workbench asset toolchain")

    [
      "tools/documentation/browser_fixture.exs",
      "--destination",
      destination,
      "--pagefind-executable",
      pagefind,
      "--build-only"
    ]
  end

  defp documentation_arguments(_, destination, {source, digest}) do
    ["tools/documentation/stage_release.exs", source, destination, digest]
  end

  defp build_source_archive(work, host_source, documentation, candidates) do
    archive = Path.join(work, "wotex-lab-workbench-source.tar")
    stage = Path.join(work, "workbench-source")
    File.mkdir!(stage)

    Enum.each(@source_entries, fn entry ->
      source = Path.join(host_source, entry)
      target = Path.join(stage, entry)
      File.mkdir_p!(Path.dirname(target))

      case File.cp_r(source, target) do
        {:ok, _} -> :ok
        {:error, reason, path} -> abort("copying #{path} into the source stage failed: #{reason}")
      end
    end)

    documentation_source = Path.join(documentation, ".wotex")
    documentation_target = Path.join(stage, "priv/documentation")

    case File.cp_r(documentation_source, documentation_target) do
      {:ok, _} -> :ok
      {:error, reason, path} -> abort("copying #{path} into the release failed: #{reason}")
    end

    :ok = RendererSources.stage!(stage, candidates)

    {output, status} =
      System.cmd("tar", ["-cf", archive, "-C", stage, "."],
        env: [{"COPYFILE_DISABLE", "1"} | ChildEnvironment.scrubbed()],
        stderr_to_stdout: true
      )

    status == 0 || abort("Workbench source archive failed (#{status}):\n#{output}")
    File.regular?(archive) || abort("Workbench source archive was not created")
    archive
  end

  defp extract_source_archive(work, archive) do
    consumer = Path.join(work, "consumer")
    File.mkdir!(consumer)

    case :erl_tar.extract(String.to_charlist(archive), cwd: String.to_charlist(consumer)) do
      :ok -> :ok
      {:error, reason} -> abort("Workbench source extraction failed: #{inspect(reason)}")
    end

    Enum.each(@source_entries, fn entry ->
      File.exists?(Path.join(consumer, entry)) || abort("source artifact omitted #{entry}")
    end)

    File.regular?(Path.join(consumer, "priv/documentation/site.etf")) ||
      abort("source artifact omitted built-in documentation")

    consumer
    |> Path.join("**/*")
    |> Path.wildcard(match_dot: true)
    |> Enum.each(fn path ->
      String.starts_with?(Path.basename(path), "._") &&
        abort("source artifact contains platform metadata: #{Path.relative_to(path, consumer)}")

      match?({:ok, %File.Stat{type: :symlink}}, File.lstat(path)) &&
        abort("source artifact contains a symlink: #{Path.relative_to(path, consumer)}")
    end)

    consumer
  end

  defp admit_native_artifacts(work, host_source) do
    lock = ArchiveRepository.read_lock!(Path.join(host_source, "mix.lock"))
    source = native_cache()
    target = Path.join(work, "native_cache")
    File.mkdir!(target)

    Enum.map(@native_packages, fn package ->
      version =
        case Map.fetch!(lock, package) do
          {:hex, _, version, _, _, _, "hexpm", _} ->
            version

          other ->
            abort("unsupported native package lock entry for #{package}: #{inspect(other)}")
        end

      system_architecture = List.to_string(:erlang.system_info(:system_architecture))

      matches =
        Path.wildcard(
          Path.join(source, "*#{package}*-v#{version}-*-#{system_architecture}.*.tar.gz")
        )

      case matches do
        [path] ->
          copy = Path.join(target, Path.basename(path))
          File.cp!(path, copy)
          %{name: Atom.to_string(package), version: version, path: copy, origin: :native_cache}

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

  defp inspect_graph(consumer, admitted, tree) do
    lock = ArchiveRepository.read_lock!(Path.join(consumer, "mix.lock"))
    lock_by_name = Map.new(lock, fn {name, entry} -> {Atom.to_string(name), entry} end)
    archives = Map.new(admitted, &{{&1.name, &1.version}, &1})
    active = active_packages(tree)

    resolved =
      Enum.map(active, fn name ->
        entry = Map.fetch!(lock_by_name, name)

        (is_tuple(entry) and elem(entry, 0) == :hex) ||
          abort("#{name} did not resolve to a Hex archive")

        version = elem(entry, 2)
        key = {name, version}
        Map.has_key?(archives, key) || abort("#{name} #{version} is not an admitted archive")

        %{name: name, version: version, archive: Digest.file!(archives[key].path)}
      end)

    names = MapSet.new(resolved, & &1.name)

    Enum.each(@packages, fn {app, _} ->
      name = Atom.to_string(app)
      MapSet.member?(names, name) || abort("Workbench closure omitted #{name}")
    end)

    resolved
  end

  defp active_packages(tree) do
    tree
    |> String.split("\n", trim: true)
    |> Enum.drop(1)
    |> Enum.map(fn line ->
      case Regex.run(~r/([a-z][a-z0-9_]*)\s+(?:==|~>|>=|<=|>|<|\d)/, line) do
        [_, name] -> name
        nil -> abort("Workbench dependency tree line is malformed: #{inspect(line)}")
      end
    end)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp check_tree!(tree) do
    String.contains?(tree, "path:") &&
      abort("Workbench dependency graph contains a path dependency")

    String.contains?(tree, "git:") && abort("Workbench dependency graph contains a Git dependency")
    :ok
  end

  defp extracted_smoke!(archive, browser) do
    work = Wotex.Lab.Check.WorkDirectory.create!(System.tmp_dir!(), :workbench_archive)

    try do
      {log, status} =
        System.cmd("tar", ["-xzf", archive, "-C", work],
          env: ChildEnvironment.cleared(),
          stderr_to_stdout: true
        )

      status == 0 || raise "Workbench extraction failed (#{status}):\n#{log}"
      root = Path.join(work, "wotex_lab_workbench")
      release = Path.join(root, "bin/wotex_lab_workbench")
      File.regular?(release) || raise "Workbench release launcher is absent"

      env =
        ChildEnvironment.cleared()
        |> Map.new()
        |> Map.merge(%{
          "PATH" => ArchiveRepository.restricted_path!(work),
          "HOME" => work,
          "LANG" => "en_US.UTF-8",
          "SECRET_KEY_BASE" => Base.url_encode64(:crypto.strong_rand_bytes(64)),
          "PHX_HOST" => "127.0.0.1",
          "PORT" => "0"
        })
        |> Map.to_list()

      release_smoke!(root, release, env, browser)
    after
      File.rm_rf!(work)
    end
  end

  defp release_smoke!(root, release, env, browser) do
    script = ~S'''
    endpoint = WotexLabWorkbenchWeb.Endpoint
    config = Application.fetch_env!(:wotex_lab_workbench, endpoint)
    http = [ip: {127, 0, 0, 1}, port: 0]
    Application.put_env(:wotex_lab_workbench, endpoint, Keyword.put(config, :http, http))
    {:ok, _} = Application.ensure_all_started(:wotex_lab_workbench)
    {:ok, _} = Application.ensure_all_started(:inets)
    {:ok, {{127, 0, 0, 1}, port}} = endpoint.server_info(:http)

    get = fn path ->
      url = String.to_charlist("http://127.0.0.1:#{port}" <> path)
      options = [connect_timeout: 1_000, timeout: 5_000, autoredirect: false]
      {:ok, {{_, 200, _}, _, bytes}} = :httpc.request(:get, {url, []}, options, body_format: :binary)
      bytes
    end

    root = File.cwd!()
    documentation = WotexLabWorkbench.Documentation.site()
    {:ok, %{metadata: %{"search_contract" => %{"path" => search}}}} = documentation
    "/docs-search/" <> path = search
    segments = String.split(path, "/", trim: true)
    {:ok, "text/javascript", javascript, "sha256:" <> _} =
      WotexLabWorkbench.Documentation.search_asset(segments)

    page = get.("/docs/start/")
    asset = get.(search)

    checks = %{
      git_absent: System.find_executable("git") == nil,
      bundled_runtime: List.to_string(:code.root_dir()) == root,
      bundled_apps:
        Enum.all?([:wotex_lab, :wotex_lab_workbench], fn app ->
          String.starts_with?(Application.app_dir(app), Path.join(root, "lib") <> "/")
        end),
      source_absent:
        not Enum.any?(~w(.git mix.exs deps _build), &File.exists?/1) and
          Wotex.Lab.Documentation.directory(Application.app_dir(:wotex_lab)) == :error,
      workbench: Code.ensure_loaded?(WotexLabWorkbench),
      endpoint: Code.ensure_loaded?(WotexLabWorkbenchWeb.Endpoint),
      lab: Code.ensure_loaded?(Wotex.Lab),
      runtime: Code.ensure_loaded?(Wotex.Runtime),
      http: Code.ensure_loaded?(Wotex.Binding.HTTP),
      mqtt: Code.ensure_loaded?(Wotex.Binding.MQTT),
      directory: Code.ensure_loaded?(Wotex.Directory),
      continuum: Code.ensure_loaded?(WotexContinuum),
      explorer: Code.ensure_loaded?(Explorer.DataFrame),
      beamlens: Code.ensure_loaded?(Beamlens),
      documentation_http: byte_size(page) > 0 and String.contains?(page, "<html"),
      documentation_inert: WotexLabWorkbench.Sessions.count() == 0,
      documentation:
        match?({:ok, %{schema_version: "doc-shell-site/v1"}}, documentation) and
          match?({:ok, _, _, _}, WotexLabWorkbench.Documentation.fetch_route("/docs/start/")),
      documentation_search: byte_size(javascript) > 0,
      documentation_search_http: asset == javascript
    }

    IO.puts("WORKBENCH_ARCHIVE_CHECKS " <> Enum.map_join(Enum.sort(checks), ",", fn {k, v} -> "#{k}=#{v}" end))
    '''

    {output, status} =
      if browser do
        Wotex.Lab.Check.WorkbenchBrowser.run!(root, release, env, script, browser)
      else
        System.cmd(release, ["eval", script], cd: root, env: env, stderr_to_stdout: true)
      end

    status == 0 || raise "Workbench release smoke failed (#{status}):\n#{output}"

    case Regex.run(~r/WORKBENCH_ARCHIVE_CHECKS (\S+)/, output) do
      [_, encoded] ->
        encoded
        |> String.split(",")
        |> Map.new(fn pair ->
          [key, value] = String.split(pair, "=")
          {key, value == "true"}
        end)
        |> tap(fn checks ->
          Enum.all?(checks, fn {_, passed?} -> passed? end) ||
            raise "Workbench release checks failed: #{inspect(checks)}"
        end)

      nil ->
        raise "Workbench release emitted no checks:\n#{output}"
    end
  end

  defp check_sbom!(root, bom) do
    path = Path.join(root, "priv/provenance/workbench-bom.cdx.json")
    generated = ReleaseReview.encode!(bom)

    if "--update-sbom" in System.argv() do
      File.write!(path, generated)
    else
      File.read(path) == {:ok, generated} ||
        abort("Workbench CycloneDX SBOM is stale; run this gate with --update-sbom")
    end
  end

  defp options!(argv) do
    {options, rest, invalid} =
      OptionParser.parse(argv,
        strict: [
          output: :string,
          browser: :boolean,
          documentation_root: :string,
          hosted_digest: :string,
          update_sbom: :boolean,
          phoenix_assets_source: :string,
          doc_shell_source: :string
        ]
      )

    (rest == [] and invalid == []) || abort("invalid Workbench archive arguments")

    candidates =
      case RendererSources.select(options) do
        {:ok, sources} -> sources
        {:error, reason} -> abort(reason)
      end

    selection = documentation_selection!(options[:documentation_root], options[:hosted_digest])
    {output_path!(Keyword.get(options, :output)), candidates, selection, options[:browser] == true}
  end

  defp documentation_selection!(nil, nil), do: :fixture

  defp documentation_selection!(source, digest) do
    (is_binary(source) and Path.type(source) == :absolute and is_binary(digest) and
       Regex.match?(~r/\Asha256:[0-9a-f]{64}\z/, digest)) ||
      abort("provide both an absolute --documentation-root and its pinned --hosted-digest")

    {source, digest}
  end

  defp output_path!(nil), do: nil

  defp output_path!(path) do
    (Path.type(path) == :absolute and not File.exists?(path)) ||
      abort("--output must name a new absolute directory")

    File.mkdir_p!(Path.dirname(path))
    File.mkdir!(path)
    File.chmod!(path, 0o700)
    Path.expand(path)
  end

  defp release_archive!(work, consumer) do
    release_root = Path.join(consumer, "_build/prod/rel")
    release = Path.join(release_root, "wotex_lab_workbench")
    architecture = List.to_string(:erlang.system_info(:system_architecture))
    release_target = Path.join(work, "wotex-lab-workbench-#{architecture}.tar.gz")

    {log, status} =
      System.cmd("tar", ["-czf", release_target, "-C", release_root, Path.basename(release)],
        env: [{"COPYFILE_DISABLE", "1"} | ChildEnvironment.scrubbed()],
        stderr_to_stdout: true
      )

    status == 0 || abort("Workbench release artifact failed (#{status}):\n#{log}")

    release_target
  end

  defp export_artifacts(nil, _, _), do: []

  defp export_artifacts(output, archive, source_archive) do
    Enum.map([archive, source_archive], fn path ->
      File.cp!(path, Path.join(output, Path.basename(path)))
      "artifact:#{Path.basename(path)}:#{Digest.file!(path)}"
    end)
  end

  defp run!(consumer, env, args, label) do
    ArchiveRepository.run!(consumer, env, args, label, @deadline_ms)
  end

  defp record(root, work, source_archive, admitted, native, resolved, checks, artifacts, elapsed) do
    {:ok, source_tree_digest} = Digest.tree(root, @cohort)
    {:ok, lock_digest} = Digest.file(Path.join(root, "hosts/workbench/mix.lock"))

    dependencies =
      resolved ++
        Enum.map(native, fn item ->
          %{name: "native:#{item.name}", version: item.version, archive: Digest.file!(item.path)}
        end)

    assertions =
      Enum.map(checks, fn {key, passed?} ->
        %{id: "WLB-C10:workbench-archive:#{key}", status: if(passed?, do: :pass, else: :fail)}
      end)

    {:ok, record} =
      Record.new(
        scenario_id: "workbench-archive:full-host",
        revision: ArchiveRepository.revision(root),
        attempt: 1,
        source_tree_digest: source_tree_digest,
        lock_digest: lock_digest,
        dependencies: dependencies,
        fixtures: %{},
        seed: 0,
        toolchain: Digest.toolchain(Nx.BinaryBackend),
        budgets: %{deadline_ms: @deadline_ms},
        inputs:
          ["source:#{Digest.file!(source_archive)}"] ++
            artifacts ++
            Enum.map(admitted, &"archive:#{&1.name}-#{&1.version}:#{&1.origin}"),
        assertions: assertions,
        outcomes: %{
          profile: :full_host,
          git_on_path: false,
          source_artifact: true,
          release_built: true,
          resolved_packages: length(resolved)
        },
        durations: %{gate_ms: elapsed},
        cleanup: %{status: :ok, details: %{retained: "evidence.json"}}
      )

    {:ok, bytes} = Record.encode(record)
    path = Path.join(work, "evidence.json")
    File.write!(path, bytes)
    path
  end

  defp cleanup(work, source_archive, tarballs, consumer, registry) do
    String.contains?(work, ".archive-check.workbench-") ||
      abort("refusing unsafe Workbench archive cleanup")

    Enum.each(
      [
        source_archive,
        tarballs,
        consumer,
        registry,
        Path.join(work, "documentation-fixture"),
        Path.join(work, "workbench-source"),
        Path.join(work, "bin"),
        Path.join(work, "hex_home"),
        Path.join(work, "native_cache")
      ],
      &File.rm_rf!/1
    )

    File.rm(Path.join(work, "registry_key.pem"))
  end

  defp elapsed_ms(started) do
    System.convert_time_unit(System.monotonic_time() - started, :native, :millisecond)
  end

  defp abort(message) do
    IO.puts(:stderr, message)
    System.halt(1)
  end
end

Wotex.Lab.Check.WorkbenchArchive.run(System.argv())
