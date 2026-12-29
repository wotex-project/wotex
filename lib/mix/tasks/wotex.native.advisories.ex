defmodule Mix.Tasks.Wotex.Native.Advisories do
  @shortdoc "Queries OSV for advisories against pinned native sources"

  @moduledoc """
  Queries the OSV database (`https://api.osv.dev/v1/query`) for every
  pinned upstream source of the native packages, by commit when one is
  pinned, else by name and version.

      mix wotex.native.advisories [--package NAME] [--offline]

  `--package` may be repeated to query only those packages' pins. Without
  it, every native package and the repository's tooling pins are queried.
  `--offline` performs no query and succeeds. The task fails on any
  unreviewed advisory or failed query. Exact source-bound accepted exceptions
  remain in the result and manifest but are muted in the console report.

  With `WOTEX_ADVISORIES=warn` in the environment an unreviewed advisory is
  reported and does not fail the task; a failed query still does. CI sets it,
  because an advisory in an external library is outside this repository's
  control. In GitHub Actions each finding then becomes a warning annotation.

  The root alias is `mix native.advisories`.
  """

  use Mix.Task

  alias Wotex.Workspace.CLI
  alias Wotex.Workspace.Manifest
  alias Wotex.Workspace.Native

  @switches [offline: :boolean, package: :keep]

  @impl Mix.Task
  @spec run([String.t()]) :: :ok
  def run(args) do
    opts = parse_args(args)
    policy = parse_policy(System.get_env("WOTEX_ADVISORIES"))
    names = Keyword.get_values(opts, :package)

    reports =
      Enum.filter(Native.sources(), fn report -> names == [] or report.package in names end)

    pins = Native.pins(reports)

    if opts[:offline] do
      Mix.shell().info("offline: skipped #{length(pins)} OSV query(ies)")
      Enum.each(pins, &Mix.shell().info("  #{describe(&1)}"))
    else
      annotate? = System.get_env("GITHUB_ACTIONS") == "true"
      report(Native.advisories(reports), policy, annotate?)
    end

    :ok
  end

  @doc "Parses the `WOTEX_ADVISORIES` value: unset fails on a finding, `warn` reports it."
  @spec parse_policy(String.t() | nil) :: Native.advisory_policy()
  def parse_policy(nil), do: :fail
  def parse_policy("warn"), do: :warn
  def parse_policy(value), do: Mix.raise("WOTEX_ADVISORIES must be warn, got: #{inspect(value)}")

  @doc "Prints every result, then fails unless `policy` admits all of them."
  @spec report([Native.advisory_result()], Native.advisory_policy(), boolean()) :: :ok
  def report(results, policy, annotate?) do
    Enum.each(results, &print(&1, policy == :warn and annotate?))

    unless Native.advisories_admitted?(results, policy),
      do: CLI.fail("advisory check failed")

    :ok
  end

  @doc "Parses the task's options."
  @spec parse_args([String.t()]) :: keyword()
  def parse_args(args) do
    {opts, rest} = CLI.parse(args, @switches)
    if rest != [], do: Mix.raise("unexpected arguments: #{Enum.join(rest, " ")}")

    native =
      Manifest.load!()
      |> Manifest.native_packages()
      |> Enum.map(& &1.name)

    for name <- Keyword.get_values(opts, :package) do
      unless name in native, do: Mix.raise("not a native package: #{inspect(name)}")
    end

    opts
  end

  defp print(%{pin: pin, result: {:ok, []}}, _),
    do: Mix.shell().info("#{describe(pin)}: no advisories")

  defp print(%{pin: pin, result: {:ok, vulnerabilities}}, annotate?) do
    case Enum.reject(vulnerabilities, &Map.has_key?(&1, :review)) do
      [] ->
        Mix.shell().info("#{describe(pin)}: no blocking advisories")

      blocking ->
        Mix.shell().error("#{describe(pin)}: #{length(blocking)} advisory(ies)")
        Enum.each(blocking, &Mix.shell().error("  #{&1.id} #{&1.summary}"))
        if annotate?, do: Enum.each(blocking, &annotate(pin, &1))
    end
  end

  defp print(%{pin: pin, result: {:error, message}}, _),
    do: Mix.shell().error("#{describe(pin)}: #{message}")

  # The finding comes from OSV, so it must not end the workflow command early.
  defp annotate(pin, finding) do
    text =
      "#{describe(pin)}: #{finding.id} #{finding.summary}"
      |> String.replace("%", "%25")
      |> String.replace("\r", "%0D")
      |> String.replace("\n", "%0A")

    Mix.shell().info("::warning title=Native source advisory::" <> text)
  end

  defp describe(pin), do: "#{pin.name} #{pin.version || "-"} #{pin.commit || "-"} (#{pin.manifest})"
end
