defmodule WotexLabWorkbench.CheckRunner do
  @moduledoc false

  @checks [
    {:deps_get, "mix", ["deps.get", "--check-locked"], :test},
    {:frontend_dependencies, "mix", ["assets.setup"], :test},
    {:compiler, "mix", ["compile", "--warnings-as-errors"], :test},
    {:seed_data, "mix", ["seed", "--check"], :test},
    {:frontend, "mix", ["assets.check"], :test},
    {:storybook, "pnpm", ["run", "storybook:build"], :test},
    {:formatter, "mix", ["format", "--check-formatted"], :test},
    {:credo, "mix", ["credo", "--strict"], :test},
    {:unused_deps, "mix", ["deps.unlock", "--check-unused"], :test},
    {:mix_audit, "mix", ["deps.audit"], :test},
    {:hex_audit, "mix", ["hex.audit"], :test},
    {:dialyzer, "mix", ["dialyzer"], :test},
    {:doctor, "mix", ["doctor"], :test},
    {:ex_doc, "mix", [Atom.to_string(:docs), "--warnings-as-errors"], :docs},
    {:ex_unit, "mix", ["coveralls"], :test},
    {:boundary, "elixir", ["tools/boundary/check.exs"], :test}
  ]

  @audits [:mix_audit, :hex_audit]
  @advisory_warning Path.expand("../../../../../../../tooling/advisory-warning.sh", __DIR__)

  @doc false
  @spec run([String.t()]) :: :ok
  def run(args) do
    refuse_unknown_args(args)
    root = Path.dirname(Mix.Project.project_file())

    Enum.each(@checks, fn {name, executable, command, environment} ->
      Mix.shell().info("=> running #{name}")
      command = arguments(name, command)
      options = [cd: root, env: [{"MIX_ENV", Atom.to_string(environment)}], stderr_to_stdout: true]

      if name in @audits and System.get_env("WOTEX_ADVISORIES") == "warn",
        do: audit(name, executable, command, options),
        else: check(name, executable, command, options)
    end)

    Mix.shell().info("=> all #{length(@checks)} workbench checks passed")
  end

  # MixAudit combines the Gun and Cowboy ranges. Apply Lab's reviewed exception
  # only to the same Gun archive, and never when Cowboy is in the host lock.
  defp arguments(:mix_audit, command) do
    lock = Mix.Dep.Lock.read()
    lab = Mix.Dep.Lock.read("../../mix.lock")

    case lock[:gun] do
      {:hex, :gun, "2.9.0", _, _, _, _, _} = gun when not is_map_key(lock, :cowboy) ->
        if gun == lab[:gun],
          do: command ++ ["--ignore-file", "../../.mix_audit.ignore"],
          else: command

      _ ->
        command
    end
  end

  defp arguments(_, command), do: command

  defp check(name, executable, command, options) do
    {_, status} = System.cmd(executable, command, [into: IO.stream(:stdio, :line)] ++ options)
    if status != 0, do: Mix.raise("#{name} failed with exit status #{status}")
  end

  # CI asks for warnings: an advisory in an external library is outside this
  # repository's control. An audit that fails without a finding still fails.
  @doc false
  @spec audit(atom(), String.t(), [String.t()], keyword()) :: :ok
  def audit(name, executable, command, options) do
    {output, status} = System.cmd(executable, command, options)
    IO.write(output)
    if status != 0, do: warn(name, output, status)
    :ok
  end

  defp warn(name, output, status) do
    log =
      Path.join(System.tmp_dir!(), "workbench-#{name}-#{System.unique_integer([:positive])}.log")

    try do
      File.write!(log, output, [:exclusive])

      {report, result} =
        System.cmd(@advisory_warning, [Atom.to_string(name), log], env: [], stderr_to_stdout: true)

      # GitHub reads a workflow command only at the start of a line.
      IO.write(["\n", report])
      if result != 0, do: Mix.raise("#{name} failed with exit status #{status}")
    after
      File.rm(log)
    end
  end

  defp refuse_unknown_args(args) do
    case args -- ["--no-retry"] do
      [] -> :ok
      unknown -> Mix.raise("unknown check options: #{Enum.join(unknown, " ")}")
    end
  end
end
