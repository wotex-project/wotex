defmodule Mix.Tasks.Wotex.Bench do
  @shortdoc "Runs the Elixir benchmarks of the selected packages"

  @moduledoc """
  Runs the selected `bench/*_bench.exs` scripts of each package with
  `mix run` in the `dev` environment and `WOTEX_PATH_DEPS=1`. Each script
  writes its Markdown report to `bench/output/<topic>.md`, which the
  package's documentation includes. The root alias is `mix bench`.

      mix wotex.bench [--package NAME]... [--base REF] [--all] [--topic TOPIC]... [--list]

  The default selection is every topic in the changed packages. Use
  `--list` to print the package, topic and script as tab-separated fields
  without running any scripts. Repeat `--topic` to select exact script
  names without the `_bench.exs` suffix. Every topic must match at least
  one selected package before any scripts run.

  A package without a benchmark script fails. A summary table follows. The
  C, C++ and Rust benchmarks run with `mix native.bench`.
  """

  use Mix.Task

  alias Wotex.Workspace.CLI
  alias Wotex.Workspace.Manifest
  alias Wotex.Workspace.Report
  alias Wotex.Workspace.Steps

  @switches CLI.selection_switches() ++ [topic: :keep, list: :boolean]
  @type inventory :: [{String.t(), [Path.t()]}]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    opts = parse_args(args)
    manifest = Manifest.load!()
    names = CLI.select!(manifest, opts, :changed)
    if names == [], do: Mix.shell().info("no changed packages")

    inventory = for name <- names, do: {name, scripts(Manifest.absolute_path(name, manifest))}

    case select(inventory, Keyword.get_values(opts, :topic)) do
      {:ok, selected} ->
        if opts[:list], do: list(selected), else: execute(selected, manifest)

      {:error, reason} ->
        CLI.fail(reason)
    end
  end

  @doc "Filters discovered scripts by exact topic, preserving package and filename order."
  @spec select(inventory(), [String.t()]) :: {:ok, inventory()} | {:error, String.t()}
  def select(inventory, []), do: {:ok, inventory}

  def select(inventory, topics) do
    requested = MapSet.new(topics)

    matches =
      for {name, files} <- inventory,
          found = Enum.filter(files, &MapSet.member?(requested, topic(&1))),
          found != [],
          do: {name, found}

    available = for {_, files} <- matches, file <- files, into: MapSet.new(), do: topic(file)

    case Enum.reject(Enum.uniq(topics), &MapSet.member?(available, &1)) do
      [] -> {:ok, matches}
      missing -> {:error, "unknown benchmark topic: " <> Enum.map_join(missing, ", ", &inspect/1)}
    end
  end

  defp list(inventory) do
    for {name, files} <- inventory, script <- files do
      Mix.shell().info(Enum.join([name, topic(script), script], "\t"))
    end

    :ok
  end

  defp execute(inventory, manifest) do
    {missing, present} = Enum.split_with(inventory, fn {_, files} -> files == [] end)

    {rows, failed?} =
      present
      |> Enum.map(fn {name, files} -> Steps.target(name, manifest, steps(files)) end)
      |> Steps.run(halt: false)

    missing_rows =
      for {name, _} <- missing, do: %{package: name, result: "no bench/*_bench.exs", seconds: 0.0}

    Mix.shell().info("\n" <> Report.table(rows ++ missing_rows))
    if failed? or missing != [], do: CLI.fail("benchmarks failed")
    :ok
  end

  @doc "Parses the task's options."
  @spec parse_args([String.t()]) :: keyword()
  def parse_args(args), do: CLI.parse_options(args, @switches)

  @doc "The benchmark scripts of a package directory, relative to it and sorted."
  @spec scripts(Path.t()) :: [String.t()]
  def scripts(path) do
    path
    |> Path.join("bench/*_bench.exs")
    |> Path.wildcard()
    |> Enum.filter(&File.regular?/1)
    |> Enum.map(&Path.relative_to(&1, path))
    |> Enum.sort()
  end

  @doc "One `mix run` step in the `dev` environment per benchmark script."
  @spec steps([String.t()]) :: [Steps.step()]
  def steps(scripts) do
    Enum.map(scripts, fn script ->
      {topic(script), ["run", script], [mix_env: "dev"]}
    end)
  end

  defp topic(script), do: Path.basename(script, "_bench.exs")
end
