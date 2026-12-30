defmodule WotexLabWorkbench.MixProject do
  use Mix.Project

  @version "0.1.0"

  @spec project() :: keyword()
  def project do
    [
      app: :wotex_lab_workbench,
      version: @version,
      elixir: "~> 1.18",
      elixirc_paths: elixirc_paths(Mix.env()),
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      aliases: aliases(),
      escript: [
        main_module: WotexLabWorkbench.Investigation.HostedWorker,
        name: "wotex-lab-hosted-worker",
        path: System.get_env("WOTEX_LAB_HOSTED_WORKER_OUTPUT") || "wotex-lab-hosted-worker",
        app: nil,
        include_priv_for: [:baml_elixir, :beamlens, :puck]
      ],
      test_coverage: [tool: ExCoveralls],
      dialyzer: [
        plt_file: {:no_warn, "priv/plts/dialyxir.plt"},
        plt_add_apps: dialyzer_apps(Mix.env())
      ],
      releases: [wotex_lab_workbench: [include_executables_for: [:unix], strip_beams: true]]
    ]
  end

  @spec application() :: keyword()
  def application do
    [mod: {WotexLabWorkbench.Application, []}, extra_applications: extra_applications(Mix.env())]
  end

  @spec cli() :: keyword()
  def cli do
    [preferred_envs: [check: :test, coveralls: :test, "test.cover": :test]]
  end

  # The host consumes the Lab and the WoTEx profile packages as artifacts.
  # `WOTEX_PATH_DEPS=1` is the family's single development switch: it points
  # at the Lab package two directories up and its sibling packages in
  # `packages/`, and is refused outside dev, test and docs. It never proves
  # artifact adoption; release paths use Hex requirements only.
  defp deps do
    [
      wotex_dependency(:wotex_lab, "wotex-lab", path: "../.."),
      wotex_dependency(:wotex, "wotex"),
      wotex_dependency(:wotex_nx, "wotex-nx"),
      wotex_dependency(:wotex_runtime, "wotex-runtime"),
      wotex_dependency(:wotex_directory, "wotex-directory"),
      wotex_dependency(:wotex_continuum, "wotex-continuum"),
      wotex_dependency(:wotex_binding_http, "wotex-binding-http"),
      wotex_dependency(:wotex_binding_mqtt, "wotex-binding-mqtt"),
      wotex_dependency(:wotex_modbus, "wotex-modbus"),
      {:ex_maude, "== 0.5.0"},
      {:nx, "~> 0.13.1"},
      {:explorer, "~> 0.13.0"},
      {:telemetry, "~> 1.3"},
      {:telemetry_metrics, "~> 1.1"},
      {:prom_ex, "~> 1.12.0"},
      {:beamlens, "== 0.3.1"},
      {:phoenix, "~> 1.8.17"},
      phoenix_assets_dependency(),
      doc_shell_dependency(),
      {:phoenix_html, "~> 4.4"},
      {:phoenix_live_view, "~> 1.2.14"},
      {:phoenix_pubsub, "~> 2.1"},
      {:phoenix_storybook, "== 1.5.0", only: [:dev, :test]},
      {:bandit, "~> 1.14.1"},
      {:jason, "~> 1.4"},
      {:req, "~> 0.5"},
      # Hex omits the optional client's build flags. Keep the simulator on
      # TCP when this host installs Lab from the reference registry.
      {:emqtt, "~> 1.15",
       only: [:dev, :test], override: true, system_env: [{"BUILD_WITHOUT_QUIC", "1"}]},
      {:quicer, "0.2.15", only: [:dev, :test], compile: false, app: false, override: true},
      {:testcontainers, "== 2.4.0", only: :test, runtime: false},
      # Testcontainers 2.4 still requests Hackney 1.x; use the qualified fixed
      # client cohort also selected by the Lab's independent device suite.
      {:hackney, "== 4.15.0", only: :test, runtime: false, override: true},
      {:lazy_html, "~> 0.1.13", only: :test},
      {:phoenix_test_playwright, "== 0.19.0", only: :test, runtime: false},
      {:playwright_ex, "== 0.15.0", only: :test, runtime: false},
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev, :test], runtime: false},
      {:doctor, "~> 0.23", only: [:dev, :test], runtime: false},
      {:ex_check, "~> 0.16", only: [:dev, :test], runtime: false},
      {:ex_doc, "~> 0.40", only: [:dev, :test, :docs], runtime: false},
      {:excoveralls, "~> 0.18", only: :test},
      {:mix_audit, "~> 2.1", only: [:dev, :test], runtime: false}
    ]
  end

  defp wotex_dependency(app, directory, opts \\ []) do
    {path, opts} = Keyword.pop(opts, :path, "../../../#{directory}")

    case System.get_env("WOTEX_PATH_DEPS") do
      nil ->
        {app, "~> 0.1.0", opts}

      "1" ->
        if Mix.env() in [:dev, :test, :docs] do
          {app, [path: Path.expand(path, __DIR__), env: :dev, override: true] ++ opts}
        else
          raise "WOTEX_PATH_DEPS is allowed only in development, test or docs"
        end

      _ ->
        raise "WOTEX_PATH_DEPS must be unset or equal to 1"
    end
  end

  defp phoenix_assets_dependency do
    case {System.get_env("WOTEX_PATH_DEPS"), System.get_env("PHOENIX_ASSETS_CANDIDATE")} do
      {"1", path} when is_binary(path) and path != "" ->
        if Mix.env() in [:dev, :test, :docs] do
          {:phoenix_assets, path: Path.expand(path), env: :prod, override: true}
        else
          raise "PHOENIX_ASSETS_CANDIDATE is allowed only in development, test or docs"
        end

      {_, path} when path in [nil, ""] ->
        {:phoenix_assets, "== 2.0.1"}

      _ ->
        raise "PHOENIX_ASSETS_CANDIDATE requires WOTEX_PATH_DEPS=1"
    end
  end

  defp doc_shell_dependency do
    case {System.get_env("WOTEX_PATH_DEPS"), System.get_env("DOC_SHELL_CANDIDATE")} do
      {"1", path} when is_binary(path) and path != "" ->
        if Mix.env() in [:dev, :test, :docs] do
          {:doc_shell, path: Path.expand(path), env: :prod, override: true}
        else
          raise "DOC_SHELL_CANDIDATE is allowed only in development, test or docs"
        end

      {_, nil} ->
        {:doc_shell, "== 1.0.0"}

      {_, ""} ->
        {:doc_shell, "== 1.0.0"}

      _ ->
        raise "DOC_SHELL_CANDIDATE requires WOTEX_PATH_DEPS=1"
    end
  end

  defp dialyzer_apps(:test), do: [:mix, :ex_unit, :phoenix_test_playwright, :playwright_ex]
  defp dialyzer_apps(_), do: [:mix, :ex_unit]

  defp elixirc_paths(:test), do: ["lib", "test/support"]
  defp elixirc_paths(_), do: ["lib"]

  defp extra_applications(environment) when environment in [:dev, :test],
    do: [:logger, :runtime_tools, :phoenix_storybook]

  defp extra_applications(_), do: [:logger, :runtime_tools]

  defp aliases do
    [
      check: [&check/1],
      seed: ["wotex_lab.seed"],
      setup: ["deps.get", "deps.compile", "assets.setup"],
      "assets.setup": ["cmd pnpm install --frozen-lockfile"],
      "assets.build": ["cmd pnpm run build"],
      "assets.check": ["cmd pnpm run check"],
      "test.cover": ["coveralls"]
    ]
  end

  defp check(args) do
    unless Code.ensure_loaded?(WotexLabWorkbench.CheckRunner),
      do: Code.require_file("lib/mix/tasks/check_runner.ex", __DIR__)

    WotexLabWorkbench.CheckRunner.run(args)
  end
end
