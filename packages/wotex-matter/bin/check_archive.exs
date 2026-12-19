Code.require_file("archive_members.exs", __DIR__)

defmodule Wotex.Matter.Check.Archive do
  @moduledoc false

  alias Wotex.Matter.Check.ArchiveMembers

  @packaged [
    "mix.exs",
    # The shipped software run copies the lock into its dependency bootstrap.
    "mix.lock",
    "CHANGELOG.md",
    "LICENSE",
    "NOTICE",
    "README.md",
    "usage-rules.md",
    "lib",
    "native/src/host.cpp",
    "native/src/bridge_host.cpp",
    "native/testing/bridge_host_test.cpp",
    "native/testing/bridge_host_test.hpp",
    "native/include/wotex_matter/bridge_storage.hpp",
    "native/src/bridge_storage.cpp",
    "native/testing/sdk_bridge_storage_test.cpp",
    "native/include/wotex_matter/bridge_server.hpp",
    "native/include/wotex_matter/bridge_control.hpp",
    "native/include/wotex_matter/bridge_observation.hpp",
    "native/src/bridge_observation.cpp",
    "native/testing/bridge_observation_test.cpp",
    "native/include/wotex_matter/bridge_credentials.hpp",
    "native/src/bridge_credentials.cpp",
    "native/include/wotex_matter/bridge_private_file.hpp",
    "native/include/wotex_matter/bridge_commissioning_input.hpp",
    "native/src/bridge_private_file.cpp",
    "native/include/wotex_matter/bridge_configuration.hpp",
    "native/src/bridge_configuration.cpp",
    "native/testing/bridge_configuration_test.cpp",
    "native/include/wotex_matter/bridge_bootstrap.hpp",
    "native/src/bridge_bootstrap.cpp",
    "native/src/bridge_logging.cpp",
    "native/testing/bridge_bootstrap_test.cpp",
    "native/include/wotex_matter/bridge_sdk_bootstrap.hpp",
    "native/include/wotex_matter/bridge_sdk_process.hpp",
    "native/src/bridge_sdk_process.cpp",
    "native/include/wotex_matter/bridge_sdk_receiver.hpp",
    "native/src/bridge_sdk_receiver.cpp",
    "native/testing/sdk_bridge_receiver_test.cpp",
    "native/testing/sdk_bridge_receiver_test.hpp",
    "native/testing/sdk_bridge_commands_test.cpp",
    "native/testing/sdk_bridge_commands_test.hpp",
    "native/include/wotex_matter/bridge_sdk_observations.hpp",
    "native/src/bridge_sdk_observations.cpp",
    "native/testing/sdk_bridge_process_test.cpp",
    "native/testing/sdk_bridge_process_test.hpp",
    "native/include/wotex_matter/bridge_device_info.hpp",
    "native/include/wotex_matter/bridge_ethernet.hpp",
    "native/testing/sdk_bridge_bootstrap_test.cpp",
    "native/testing/bridge_sdk_bootstrap_fixture.hpp",
    "test/native/bridge_private_file_test.cpp",
    "test/native/bridge_private_file_fault_test.cpp",
    "test/native/bridge_commissioning_input_test.cpp",
    "native/testing/sdk_bridge_credentials_test.cpp",
    "native/testing/sdk_bridge_credentials_test.hpp",
    "native/include/wotex_matter/bridge_handoff.hpp",
    "native/include/wotex_matter/bridge_handoff_owner.hpp",
    "native/include/wotex_matter/bridge_input.hpp",
    "native/src/bridge_input.cpp",
    "test/native/bridge_input_test.cpp",
    "native/include/wotex_matter/bridge_output.hpp",
    "native/src/bridge_output.cpp",
    "test/native/bridge_output_test.cpp",
    "native/include/wotex_matter/bridge_process.hpp",
    "native/src/bridge_process.cpp",
    "native/testing/bridge_process_test.cpp",
    "native/include/wotex_matter/bridge_requests.hpp",
    "native/include/wotex_matter/bridge_request_frame.hpp",
    "native/src/bridge_request_frame.cpp",
    "native/testing/bridge_request_frame_test.cpp",
    "native/src/bridge_requests.cpp",
    "native/include/wotex_matter/bridge_guard.hpp",
    "native/src/bridge_guard.cpp",
    "native/testing/sdk_bridge_guard_test.cpp",
    "native/testing/sdk_bridge_command_arguments_test.cpp",
    "native/testing/sdk_bridge_command_arguments_test.hpp",
    "native/testing/sdk_bridge_guard_test.hpp",
    "native/testing/sdk_bridge_fixture_guard.hpp",
    "native/include/wotex_matter/bridge_writes.hpp",
    "native/src/bridge_writes.cpp",
    "native/include/wotex_matter/bridge_replies.hpp",
    "native/include/wotex_matter/bridge_provider.hpp",
    "native/src/bridge_replies.cpp",
    "native/src/bridge_handoff.cpp",
    "native/src/bridge_handoff_owner.cpp",
    "test/native/bridge_handoff_test.cpp",
    "test/native/bridge_handoff_owner_test.cpp",
    "native/include/wotex_matter/bridge_resources.hpp",
    "native/include/wotex_matter/bridge_endpoint_model.hpp",
    "native/include/wotex_matter/bridge_endpoints.hpp",
    "native/src/bridge_endpoint_model.cpp",
    "native/src/bridge_endpoints.cpp",
    "native/include/wotex_matter/bridge_light.hpp",
    "native/src/bridge_light.cpp",
    "native/include/wotex_matter/bridge_command_renderer.hpp",
    "native/src/bridge_command_renderer.cpp",
    "native/src/bridge_resources.cpp",
    "native/src/bridge_server.cpp",
    "native/testing/sdk_bridge_server_test.cpp",
    "native/testing/sdk_bridge_endpoints_test.cpp",
    "native/testing/sdk_bridge_endpoints_test.hpp",
    "native/testing/sdk_bridge_requests_test.cpp",
    "native/testing/sdk_bridge_requests_test.hpp",
    "native/testing/sdk_bridge_replies_test.cpp",
    "native/testing/sdk_bridge_replies_test.hpp",
    "native/testing/sdk_bridge_provider_test.cpp",
    "native/testing/sdk_bridge_provider_test.hpp",
    "native/testing/sdk_bridge_wait_test.cpp",
    "native/testing/sdk_bridge_wait_test.hpp",
    "native/testing/sdk_bridge_writes_test.cpp",
    "native/testing/sdk_bridge_writes_test.hpp",
    "priv/fixtures/contract-v1.json",
    "priv/fixtures/native-port-v1.json",
    "priv/fixtures/wotex-integration-v1.json",
    "test/native/interaction_test.cpp",
    "test/interop/exposed_bridge_test.exs",
    "test/interop/exposed_bridge_commands_test.exs",
    "test/native/bridge_storage_test.cpp",
    "test/support/software/build.exs",
    "test/support/software/bridge_model.exs",
    "test/support/software/bridge_build.exs",
    "test/support/software/exposed_bridge.exs",
    "test/support/software/bridge-model.json",
    "test/support/software/bridge-model-zap.json",
    "test/support/software/sources.json",
    "test/support/software/acceptance.json",
    "test/support/software/acceptance.exs",
    "test/support/software/case_formatter.exs",
    "test/support/software/peer.exs",
    "test/test_helper.exs",
    "test/support/runtime_credentials.ex"
  ]
  @development [".git", "deps", "_build", "doc", "cover", "__pycache__"]
  @excluded ~r{(^|/)(\.check\.exs|\.agents|\.claude|\.codex|\.credo\.exs|AGENTS\.md|CLAUDE\.md|CODE_OF_CONDUCT\.md|CONTRIBUTING\.md|GOVERNANCE\.md|SECURITY\.md|bin|coveralls\.json|docs)(/|$)|^tasks(/|$)}
  @dependencies ["wotex", "wotex_runtime", "jason", "telemetry"]
  @transport "Elixir.Wotex.Matter.Error.beam"

  @identities [
    ~r/\{:wotex, "~> 0\.1\.0"\}/,
    ~r/\{:wotex_runtime, "~> 0\.1\.0"\}/
  ]

  @spec main() :: :ok
  def main do
    project_root = File.cwd!()
    token = :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
    temporary = Path.join(System.tmp_dir!(), "wotex-matter-archive.#{token}")
    File.mkdir!(temporary)

    result =
      try do
        archives = archives!(System.argv(), project_root, temporary)
        verify(project_root, archives, temporary)
      catch
        :throw, {:violation, message} -> {:violation, message}
      after
        File.rm_rf!(temporary)
      end

    report(result)
  end

  defp archives!([], project_root, temporary) do
    sources = Map.put(Mix.Project.deps_paths(), :wotex_matter, project_root)

    Map.new([:wotex_matter, :wotex_runtime, :wotex], fn app ->
      source = Map.get(sources, app) || violation("missing declared #{app} dependency")
      archive = Path.join(temporary, "#{app}.tar")
      run!("mix", ["hex.build", "--output", archive], source, env: environment("dev"))
      {app, File.read!(archive)}
    end)
  end

  defp archives!(
         [
           "--archive",
           matter,
           "--sha256",
           matter_pin,
           "--runtime-archive",
           runtime,
           "--runtime-sha256",
           runtime_pin,
           "--core-archive",
           core,
           "--core-sha256",
           core_pin
         ],
         _project_root,
         _temporary
       ) do
    %{
      wotex_matter: ArchiveMembers.pinned!(matter, matter_pin),
      wotex_runtime: ArchiveMembers.pinned!(runtime, runtime_pin),
      wotex: ArchiveMembers.pinned!(core, core_pin)
    }
  end

  defp archives!(_, _, _), do: violation("supply all three archive paths and pins or no arguments")

  defp verify(project_root, archives, temporary) do
    paths =
      Map.new(archives, fn {app, bytes} ->
        {app, ArchiveMembers.install!(app, bytes, temporary)}
      end)

    package = paths.wotex_matter
    Enum.each(@packaged, &packaged!(package, &1))
    acceptance!(package)
    development!(package)
    identities!(package)
    dependencies!()

    ebin = Path.join(temporary, "ebin")
    File.mkdir!(ebin)
    compile!(project_root, package, ebin)

    unless File.regular?(Path.join(ebin, @transport)) do
      violation("out-of-tree archive compilation did not produce the transport")
    end

    consumer!(project_root, paths, Path.join(temporary, "consumer"))

    IO.puts("archive contents passed")
    IO.puts("out-of-tree archive compilation passed")
    IO.puts("archive sha256: #{ArchiveMembers.digest(archives.wotex_matter)}")
    :ok
  end

  defp consumer!(project_root, paths, consumer) do
    test = Path.join(consumer, "test")
    File.mkdir_p!(test)

    File.write!(Path.join(consumer, "mix.exs"), """
    defmodule InstalledBridge.MixProject do
      use Mix.Project

      def project do
        [
          app: :installed_bridge,
          version: "0.0.0",
          elixir: "~> 1.18",
          deps: [
            {:wotex, path: #{inspect(paths.wotex)}, override: true},
            {:wotex_runtime, path: #{inspect(paths.wotex_runtime)}, override: true},
            {:wotex_matter, path: #{inspect(paths.wotex_matter)}}
          ]
        ]
      end
    end
    """)

    File.cp!(Path.join(paths.wotex_matter, "mix.lock"), Path.join(consumer, "mix.lock"))

    for name <- ~w(test_helper.exs bridge_test.exs) do
      source = Path.join([project_root, "bin", "installed", name])
      target = Path.join(test, name)
      File.cp!(source, target)
      IO.puts("#{name} sha256=#{digest(target)}")
    end

    for args <- [
          ["deps.get", "--check-locked"],
          ["compile", "--warnings-as-errors"],
          ["test", "--no-start", "--no-compile", "--warnings-as-errors"]
        ] do
      run!("mix", args, consumer, env: environment("test"))
    end

    unless File.read(Path.join(consumer, "suite-count")) == {:ok, "6"} do
      violation("missing or incomplete installed Matter bridge suite")
    end

    lock = digest(Path.join(consumer, "mix.lock"))

    unless lock == digest(Path.join(paths.wotex_matter, "mix.lock")),
      do: violation("archive consumer lock changed")

    IO.puts("isolated bridge consumer lock sha256=#{lock}")
  end

  defp environment(mode) do
    [
      {"WOTEX_PATH_DEPS", nil},
      {"ERL_LIBS", ""},
      {"MIX_PATH", ""},
      {"MIX_ENV", mode},
      {"MIX_BUILD_ROOT", nil},
      {"MIX_BUILD_PATH", nil},
      {"MIX_DEPS_PATH", nil},
      {"MIX_TARGET", nil}
    ]
  end

  defp packaged!(package, entry) do
    unless File.exists?(Path.join(package, entry)) do
      violation("package contents are missing #{entry}")
    end
  end

  defp development!(package) do
    directories =
      package
      |> Path.join("**")
      |> Path.wildcard(match_dot: true)
      |> Enum.filter(&(File.dir?(&1) and Path.basename(&1) in @development))

    unless directories == [] do
      violation("archive contains development state")
    end

    excluded =
      package
      |> Path.join("**")
      |> Path.wildcard(match_dot: true)
      |> Enum.map(&Path.relative_to(&1, package))
      |> Enum.filter(&Regex.match?(@excluded, &1))

    unless excluded == [] do
      violation("archive contains documentation, governance or development files")
    end
  end

  defp acceptance!(package) do
    inventory =
      package
      |> Path.join("test/support/software/acceptance.json")
      |> File.read!()
      |> Jason.decode!()

    unless inventory["schema"] == "wotex.matter.software-cases@1" and
             is_list(inventory["cases"]) and inventory["cases"] != [],
           do: violation("archive has no required software case inventory")

    for item <- inventory["cases"], do: packaged!(package, Map.fetch!(item, "file"))
  end

  defp identities!(package) do
    manifest = File.read!(Path.join(package, "mix.exs"))

    unless Enum.all?(@identities, &Regex.match?(&1, manifest)) do
      violation("archive does not preserve normal Hex dependency identity")
    end
  end

  defp dependencies! do
    Enum.each(@dependencies, fn dependency ->
      path = dependency_path(dependency)

      unless File.dir?(path) do
        violation("compiled dependency is missing from the selected Mix build")
      end
    end)
  end

  defp compile!(project_root, package, ebin) do
    sources =
      package
      |> Path.join("lib/**/*.ex")
      |> Path.wildcard()
      |> Enum.filter(&File.regular?/1)
      |> Enum.sort()

    load =
      Enum.flat_map(@dependencies, fn dependency ->
        ["-pa", dependency_path(dependency)]
      end)

    run!("elixirc", ["--warnings-as-errors"] ++ load ++ ["-o", ebin] ++ sources, project_root)
  end

  defp dependency_path(dependency),
    do: Path.join([Mix.Project.build_path(), "lib", dependency, "ebin"])

  defp digest(archive) do
    :sha256
    |> :crypto.hash(File.read!(archive))
    |> Base.encode16(case: :lower)
  end

  defp run!(command, arguments, directory, extra \\ []) do
    options = [cd: directory, into: IO.stream(), stderr_to_stdout: true] ++ extra
    {_output, status} = System.cmd(command, arguments, options)

    unless status == 0 do
      violation("#{command} #{Enum.join(arguments, " ")} failed")
    end
  end

  defp violation(message), do: throw({:violation, message})

  defp report(:ok), do: :ok

  defp report({:violation, message}) do
    IO.puts(:stderr, message)
    System.halt(1)
  end
end

Wotex.Matter.Check.Archive.main()
