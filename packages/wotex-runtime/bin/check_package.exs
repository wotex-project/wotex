Code.require_file("package_archive.exs", __DIR__)

defmodule Wotex.Runtime.Check.Package do
  @moduledoc false

  alias Wotex.Runtime.Check.PackageArchive

  @present [
    ".formatter.exs",
    "mix.exs",
    "README.md",
    "usage-rules.md",
    "CHANGELOG.md",
    "LICENSE",
    "NOTICE"
  ]

  @absent [
    ".check.exs",
    ".agents",
    ".claude",
    ".codex",
    ".elixir_ls",
    ".git",
    ".github",
    "AGENTS.md",
    "CLAUDE.md",
    "_build",
    "bin",
    "cover",
    "deps",
    "doc",
    "docs",
    "priv/plts",
    "tasks",
    "test"
  ]

  @absent_anywhere ["docs", "tasks"]

  @consumer_test ~S"""
  defmodule RuntimePackageConsumerTest do
    @moduledoc false

    use ExUnit.Case, async: true

    alias Wotex.Runtime.{Context, Error, ExposedThing}
    alias Wotex.Runtime.Codec.Wire

    test "the unpacked archive validates and incrementally frames codec messages" do
      stop = %{"v" => 1, "type" => "stop"}
      {:ok, wire} = Wire.new(%{frame_bytes: 131_072, queue_bytes: 262_144})
      assert {:ok, bytes} = Wire.encode(stop)
      assert bytes == ~s({"type":"stop","v":1}) <> "\n"
      assert {:ok, [], partial} = Wire.feed(wire, ~s({"type":))
      assert {:ok, [^stop], _} = Wire.feed(partial, ~s("stop","v":1}) <> "\n")

      assert {:error, %Wotex.Runtime.Implementation.Error{code: :protocol_fault}} =
               Wire.decode(~s({"type":"stop","v":1,"v":1}) <> "\n")
    end

    test "the unpacked archive supports dispatch and typed errors" do
      source_root = System.fetch_env!("WOTEX_RUNTIME_SOURCE_ROOT")
      beam = Wotex.Runtime |> :code.which() |> List.to_string()

      assert String.contains?(beam, "/consumer/_build/")
      refute String.contains?(beam, source_root <> "/")

      assert Application.load(:wotex_runtime) in [:ok, {:error, {:already_loaded, :wotex_runtime}}]
      assert Application.spec(:wotex_runtime, :mod) in [nil, [], :undefined]

      {:ok, td} =
        Wotex.ThingDescription.from_map(%{
          "@context" => Wotex.td_context_1_1(),
          "title" => "Package Consumer",
          "securityDefinitions" => %{"nosec_sc" => %{"scheme" => "nosec"}},
          "security" => ["nosec_sc"],
          "properties" => %{
            "temperature" => %{
              "type" => "number",
              "forms" => [%{"href" => "https://example.test/properties/temperature"}]
            }
          }
        })

      context = Context.new!(request_id: "package-consumer")

      {:ok, exposed} =
        ExposedThing.new(td, %{
          {:readproperty, "temperature"} => fn input, received ->
            {:handled, input, received.request_id}
          end
        })

      assert ExposedThing.dispatch(exposed, :readproperty, "temperature", nil, context) ==
               {:handled, nil, "package-consumer"}

      {:ok, without_handler} = ExposedThing.new(td, %{})

      assert {:error, %Error{code: :handler_not_found}} =
               ExposedThing.dispatch(
                 without_handler,
                 :readproperty,
                 "temperature",
                 nil,
                 context
               )
    end
  end
  """

  @spec main() :: :ok
  def main do
    source_root = File.cwd!()
    suffix = :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
    package_root = Path.join(System.tmp_dir!(), "wotex-runtime-package.#{suffix}")
    File.mkdir!(package_root)

    result =
      try do
        verify(source_root, package_root)
      catch
        :throw, {:violation, message} -> {:violation, message}
      after
        File.rm_rf!(package_root)
      end

    report(result)
  end

  # The exact core archive is either supplied through WOTEX_CORE_ARCHIVE or, under
  # the sibling switch WOTEX_PATH_DEPS=1, built from the declared wotex path dependency.
  defp core_archive!(package_root) do
    case {System.get_env("WOTEX_CORE_ARCHIVE"), System.get_env("WOTEX_PATH_DEPS")} do
      {nil, "1"} ->
        target = Path.join(package_root, "wotex.tar")
        run!("mix", ["hex.build", "--output", target], core_source!())
        target

      {nil, _switch} ->
        violation("WOTEX_CORE_ARCHIVE must name the exact wotex archive")

      {supplied, _switch} ->
        unless File.regular?(supplied) do
          violation("WOTEX_CORE_ARCHIVE is not a regular file")
        end

        supplied
    end
  end

  defp core_source! do
    case Enum.find(Mix.Project.config()[:deps], &match?({:wotex, _options}, &1)) do
      {:wotex, options} when is_list(options) ->
        Keyword.get(options, :path) || violation("wotex is not declared as a path dependency")

      _other ->
        violation("wotex is not declared as a path dependency")
    end
  end

  defp archives!(source, package_root) do
    case PackageArchive.inputs(System.argv(), System.get_env("WOTEX_CORE_ARCHIVE")) do
      :build ->
        core = core_archive!(package_root)
        runtime = Path.join(package_root, "wotex_runtime-0.1.0.tar")
        run!("mix", ["hex.build", "--output", runtime], source)
        {File.read!(runtime), File.read!(core)}

      {:ok, runtime, core} ->
        {runtime, core}

      {:error, reason} ->
        violation(reason)
    end
  end

  defp members!(archive, kind) do
    case PackageArchive.verify(archive, kind) do
      {:ok, files} -> files
      {:error, reason} -> violation(reason)
    end
  end

  defp verify(source_root, package_root) do
    {runtime_archive, core_archive} = archives!(source_root, package_root)
    unpacked = Path.join(package_root, "runtime")
    core = Path.join(package_root, "core")
    consumer = Path.join(package_root, "consumer")

    runtime_files = members!(runtime_archive, :runtime)
    core_files = members!(core_archive, :core)
    write_archive!(runtime_files, unpacked)
    write_archive!(core_files, core)

    IO.puts("verified #{length(runtime_files)} Runtime and #{length(core_files)} core files")

    Enum.each(@present, &present!(unpacked, &1))
    Enum.each(@absent, &absent!(unpacked, &1))
    Enum.each(@absent_anywhere, &absent_anywhere!(unpacked, &1))

    run!("elixir", [Path.join(source_root, "bin/check_boundary.exs")], unpacked)
    write_consumer!(consumer, unpacked, core, source_root)

    environment = [
      {"MIX_ENV", "test"},
      {"WOTEX_RUNTIME_SOURCE_ROOT", source_root}
    ]

    run!("mix", ["deps.get"], consumer, environment)
    run!("mix", ["deps.get", "--check-locked"], consumer, environment)
    run!("mix", ["compile", "--warnings-as-errors"], consumer, environment)

    run!(
      "mix",
      ["test", "--no-start", "--no-compile", "--warnings-as-errors"],
      consumer,
      environment
    )

    unless File.read(Path.join(consumer, "suite-count")) == {:ok, "23"} do
      violation("incomplete or active archive consumer")
    end

    IO.puts("runtime archive sha256: #{PackageArchive.sha256(runtime_archive)}")
    IO.puts("core archive sha256: #{PackageArchive.sha256(core_archive)}")
    IO.puts("archive consumer lock sha256: #{digest(Path.join(consumer, "mix.lock"))}")
    IO.puts("archive contents and isolated consumer verified")

    :ok
  end

  defp write_archive!(files, directory) do
    Enum.each(files, fn {name, content} ->
      target = Path.join(directory, List.to_string(name))
      File.mkdir_p!(Path.dirname(target))
      File.write!(target, content, [:exclusive])
    end)
  end

  defp write_consumer!(consumer, runtime, core, source_root) do
    test_root = Path.join(consumer, "test")
    File.mkdir_p!(test_root)

    File.write!(
      Path.join(consumer, "mix.exs"),
      """
      defmodule RuntimePackageConsumer.MixProject do
        use Mix.Project

        def project do
          [
            app: :runtime_package_consumer,
            version: "0.0.0",
            elixir: "~> 1.18",
            deps: [
              {:wotex, path: #{inspect(core)}, override: true},
              {:wotex_runtime, path: #{inspect(runtime)}}
            ]
          ]
        end

        def application, do: [extra_applications: []]
      end
      """
    )

    File.write!(Path.join(test_root, "package_consumer_test.exs"), @consumer_test)

    File.mkdir!(Path.join(consumer, "support"))

    for {name, destination} <- [
          {"implementation_factory.ex", "support/implementation_factory.ex"},
          {"installed_runtime.exs", "support/installed_runtime.exs"},
          {"installed_verifier.exs", "support/installed_verifier.exs"},
          {"installed_updates.exs", "test/installed_updates_test.exs"},
          {"installed_admission.exs", "test/installed_admission_test.exs"},
          {"codec_json_vectors.json", "support/codec_json_vectors.json"},
          {"installed_codec.exs", "test/installed_codec_test.exs"},
          {"installed_lifecycle.exs", "test/installed_lifecycle_test.exs"},
          {"installed_notifications.exs", "support/installed_notifications.exs"},
          {"installed_notification_cases.exs", "test/installed_notifications_test.exs"},
          {"installed_store.exs", "support/installed_store.exs"},
          {"installed_store_cases.exs", "test/installed_store_test.exs"}
        ] do
      source = Path.join([source_root, "test", "support", name])
      File.cp!(source, Path.join(consumer, destination))
      IO.puts("consumer #{name} sha256: #{digest(source)}")
    end

    File.write!(
      Path.join(test_root, "test_helper.exs"),
      ~S"""
      apps = [:wotex, :wotex_runtime]

      passive = fn ->
        running = Application.started_applications() |> Enum.map(&elem(&1, 0))

        for app <- apps do
          false = app in running
          true = Application.spec(app, :mod) in [nil, [], :undefined]
        end
      end

      for app <- apps do
        true = Application.load(app) in [:ok, {:error, {:already_loaded, app}}]
      end

      {:ok, _} = Application.ensure_all_started(:telemetry)
      {:ok, _} = Application.ensure_all_started(:crypto)
      passive.()
      Code.require_file("../support/implementation_factory.ex", __DIR__)
      Code.require_file("../support/installed_runtime.exs", __DIR__)
      Code.require_file("../support/installed_verifier.exs", __DIR__)
      Code.require_file("../support/installed_notifications.exs", __DIR__)
      Code.require_file("../support/installed_store.exs", __DIR__)
      ExUnit.start()

      ExUnit.after_suite(fn
        %{total: total, failures: 0, skipped: 0, excluded: 0} ->
          passive.()
          File.write!("suite-count", Integer.to_string(total))
        _ -> :ok
      end)
      """
    )
  end

  defp present!(unpacked, entry) do
    unless File.regular?(Path.join(unpacked, entry)) do
      violation("packaged archive is missing #{entry}")
    end
  end

  defp absent!(unpacked, entry) do
    if File.exists?(Path.join(unpacked, entry)) do
      violation("packaged archive contains #{entry}")
    end
  end

  defp absent_anywhere!(unpacked, segment) do
    unpacked
    |> Path.join("**")
    |> Path.wildcard(match_dot: true)
    |> Enum.map(&Path.relative_to(&1, unpacked))
    |> Enum.filter(&(segment in Path.split(&1)))
    |> case do
      [] -> :ok
      [path | _rest] -> violation("packaged archive contains #{path}")
    end
  end

  defp run!(command, arguments, directory, overrides \\ []) do
    options = [
      cd: directory,
      env: command_environment(overrides),
      into: IO.stream(),
      stderr_to_stdout: true
    ]

    {_output, status} = System.cmd(command, arguments, options)

    unless status == 0 do
      violation("#{command} #{Enum.join(arguments, " ")} failed in #{directory}")
    end
  end

  defp command_environment(overrides) do
    %{
      "ERL_LIBS" => "",
      "MIX_BUILD_PATH" => nil,
      "MIX_BUILD_ROOT" => nil,
      "MIX_TARGET" => nil,
      "MIX_DEPS_PATH" => nil,
      "MIX_ENV" => "prod",
      "MIX_PATH" => "",
      "WOTEX_PATH_DEPS" => nil
    }
    |> Map.merge(Map.new(overrides))
    |> Map.to_list()
  end

  defp digest(path) do
    path
    |> File.read!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  defp violation(message), do: throw({:violation, message})

  defp report(:ok), do: :ok

  defp report({:violation, message}) do
    IO.puts(:stderr, message)
    System.halt(1)
  end
end

Wotex.Runtime.Check.Package.main()
