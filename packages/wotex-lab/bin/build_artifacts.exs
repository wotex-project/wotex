# Builds local candidate artifacts without publishing them. The output path
# must be new and absolute. The default build creates every artifact that needs
# no external runtime; `--workbench-release` also builds the clone-free release.
#
#   mix run --no-start bin/build_artifacts.exs --output /absolute/new/directory
#
# Release mode also requires --organisation-source. Supply both renderer
# source options only to qualify an explicit local pair.
#

Code.require_file("support/archive_repository.exs", __DIR__)
Code.require_file("support/child_environment.exs", __DIR__)
Code.require_file("support/client_archive.exs", __DIR__)
Code.require_file("support/distribution.exs", __DIR__)
Code.require_file("support/typescript_client.exs", __DIR__)
Code.require_file("support/reference_inputs.exs", __DIR__)
Code.require_file("support/source_archive.exs", __DIR__)
Code.require_file("support/renderer_sources.exs", __DIR__)

defmodule Wotex.Lab.BuildArtifacts do
  @moduledoc false

  alias Wotex.Lab.Check.{
    ArchiveRepository,
    ChildEnvironment,
    ClientArchive,
    Distribution,
    ReferenceInputs,
    RendererSources,
    SourceArchive,
    TypeScriptClient
  }

  alias Wotex.Lab.Evidence.Digest

  @oci_patterns ~w(.dockerignore Dockerfile README.md config/**/* lib/**/*
                    priv/static/**/* priv/seeds.exs priv/seeds/**/* mix.exs mix.lock assets/**/*)

  @spec run([String.t()]) :: :ok
  def run(argv) do
    {output, workbench_release?, candidates} = parse!(argv)
    root = Path.expand("..", __DIR__)
    revision = ArchiveRepository.revision(root)
    client = Path.join(root, "clients/typescript")
    generated = TypeScriptClient.project!(root, revision)
    :ok = TypeScriptClient.check_source!(client, generated)
    create_output!(output)
    hex = Path.join(output, "hex")
    npm = Path.join(output, "npm")
    source = Path.join(output, "source")
    Enum.each([hex, npm, source], &File.mkdir!/1)

    ArchiveRepository.build_archives!(root, Distribution.packages(), hex)

    SourceArchive.create!(
      Path.join(root, "hosts/workbench"),
      SourceArchive.workbench_patterns(),
      Path.join(source, "wotex-lab-workbench.tar")
    )

    SourceArchive.create!(
      Path.join(root, "hosts/workbench"),
      @oci_patterns,
      Path.join(source, "wotex-lab-oci-context.tar")
    )

    SourceArchive.create!(
      Path.join(root, "hosts/nerves"),
      SourceArchive.nerves_patterns(),
      Path.join(source, "wotex-lab-nerves-rpi4.tar")
    )

    npm!(client, npm, generated)

    if workbench_release? do
      workbench_release!(root, output, candidates)
      documentation!(root, output, candidates)
    end

    {:ok, lab_digest} = ReferenceInputs.digest(root)
    {:ok, archive_digest} = Digest.tree(hex, ["*.tar"])
    source_digest = combined_source_digest(root, lab_digest, archive_digest)
    {:ok, manifest} = Distribution.build_manifest(output, revision, source_digest)
    {:ok, encoded} = Distribution.encode(manifest)
    File.write!(Path.join(output, "manifest.json"), encoded)
    :ok = Distribution.validate_manifest(manifest, output)

    IO.puts("candidate artifacts: #{length(manifest["artifacts"])} files written to #{output}")
  end

  defp parse!(arguments) do
    {options, rest, invalid} =
      OptionParser.parse(arguments,
        strict: [
          output: :string,
          workbench_release: :boolean,
          phoenix_assets_source: :string,
          doc_shell_source: :string,
          organisation_source: :string
        ]
      )

    (rest == [] and invalid == []) || abort("invalid artifact build arguments")
    output = Keyword.get(options, :output)

    (is_binary(output) and Path.type(output) == :absolute and
       Path.basename(output) not in ["", ".", ".."] and
       not File.exists?(output)) ||
      abort("--output must name a new absolute directory")

    release? = Keyword.get(options, :workbench_release, false)

    candidates =
      if release? do
        case RendererSources.select(options) do
          {:ok, sources} ->
            %{renderer: sources, organisation: required_directory!(options, :organisation_source)}

          {:error, reason} ->
            abort(reason)
        end
      else
        %{}
      end

    {Path.expand(output), release?, candidates}
  end

  defp create_output!(output) do
    File.mkdir_p!(Path.dirname(output))

    case File.mkdir(output) do
      :ok -> File.chmod!(output, 0o700)
      {:error, reason} -> abort("cannot create artifact output: #{:file.format_error(reason)}")
    end
  end

  defp npm!(client, output, generated) do
    npm = System.find_executable("npm") || abort("npm is required to build the generated client")

    run!(npm, ["test", "--ignore-scripts"], client, "TypeScript client tests")
    run!(npm, ["pack", "--dry-run", "--json", "--ignore-scripts"], client, "npm dry run")
    run!(npm, ["pack", "--pack-destination", output, "--ignore-scripts"], client, "npm package")

    case Path.wildcard(Path.join(output, "*.tgz")) do
      [archive] -> ClientArchive.check!(archive, client, generated)
      files -> abort("npm package produced #{length(files)} archives")
    end
  end

  defp run!(executable, args, directory, label, env \\ ChildEnvironment.scrubbed()) do
    case System.cmd(executable, args,
           cd: directory,
           env: env,
           stderr_to_stdout: true
         ) do
      {_, 0} -> :ok
      {output, status} -> abort("#{label} failed (#{status}):\n#{output}")
    end
  end

  defp workbench_release!(root, output, candidates) do
    release = Path.join(output, "release")

    case System.cmd(
           "mix",
           [
             "run",
             "--no-start",
             "bin/check_workbench_archive.exs",
             "--output",
             release
             | RendererSources.arguments(candidates.renderer)
           ],
           cd: root,
           env: [
             {"WOTEX_PATH_DEPS", "1"}
             | RendererSources.environment([]) ++ ChildEnvironment.scrubbed()
           ],
           stderr_to_stdout: true
         ) do
      {_, 0} -> :ok
      {log, status} -> abort("Workbench release build failed (#{status}):\n#{log}")
    end
  end

  defp documentation!(root, output, candidates) do
    host = Path.join(root, "hosts/workbench")
    temporary = Path.join(output, ".documentation")
    static = Path.join(output, "static")
    destination = Path.join(temporary, "site")
    workspace = Path.join(temporary, "workspace")
    File.mkdir!(temporary)
    File.mkdir!(static)
    revision = ArchiveRepository.revision(root)

    args = [
      "wotex_lab.docs.build",
      "--destination",
      destination,
      "--workspace",
      workspace,
      "--repository",
      root,
      "--repository-override",
      "https://github.com/wotex-project/.github=#{candidates.organisation}",
      "--offline",
      "--pagefind-executable",
      Path.join(host, "node_modules/.bin/pagefind"),
      "--storybook-source",
      host,
      "--base-path",
      "/docs/",
      "--generation-id",
      "wotex-lab-distribution-#{revision}",
      "--generated-at",
      revision_timestamp!(root, revision)
    ]

    env = [
      {"MIX_ENV", "test"},
      {"WOTEX_PATH_DEPS", "1"}
      | RendererSources.environment(candidates.renderer) ++ ChildEnvironment.scrubbed()
    ]

    run!("mix", args, host, "static documentation build", env)

    SourceArchive.create!(
      destination,
      ["**/*"],
      Path.join(static, "wotex-lab-documentation.tar.gz"),
      true
    )

    File.rm_rf!(temporary)
  end

  defp revision_timestamp!(root, revision) do
    case System.cmd("git", ["show", "-s", "--format=%cI", revision],
           cd: root,
           env: ChildEnvironment.scrubbed(),
           stderr_to_stdout: true
         ) do
      {timestamp, 0} -> String.trim(timestamp)
      {output, status} -> abort("cannot read revision timestamp (#{status}):\n#{output}")
    end
  end

  defp required_directory!(options, key) do
    case Keyword.get(options, key) do
      path when is_binary(path) ->
        path = Path.expand(path)
        File.dir?(path) || abort("--#{option_name(key)} is not a directory: #{path}")
        path

      _ ->
        abort("--#{option_name(key)} is required with --workbench-release")
    end
  end

  defp option_name(key) do
    key
    |> Atom.to_string()
    |> String.replace("_", "-")
  end

  defp combined_source_digest(root, lab_digest, archive_digest) do
    {:ok, workbench} =
      Digest.tree(Path.join(root, "hosts/workbench"), SourceArchive.workbench_patterns())

    {:ok, nerves} = Digest.tree(Path.join(root, "hosts/nerves"), SourceArchive.nerves_patterns())
    Digest.bytes(Enum.join([lab_digest, workbench, nerves, archive_digest], "\n"))
  end

  defp abort(message) do
    IO.puts(:stderr, message)
    System.halt(1)
  end
end

Wotex.Lab.BuildArtifacts.run(System.argv())
