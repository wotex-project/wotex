defmodule WotexLabWorkbench.Application do
  @moduledoc """
  Starts the Workbench.

  These processes always start, in this order: PubSub, the sessions, the Lab, the list of recent
  measurements, the formal engine if there is one, and the web server. When built-in Pagefind
  documentation is available, a final child shares its reader index. No experiment starts. If the
  process with the sessions fails, the Lab and all rooms restart too.

  The rest starts only if the configuration says so. A wrong value stops the start.

  | Key | Starts | Needs |
  | --- | --- | --- |
  | `promex_enabled` | Collects metrics | |
  | `metrics_history_enabled` | Keeps them in memory | `promex_enabled` |
  | `metrics_durable` | Sends them to GreptimeDB | `promex_enabled` |
  | `external_collector` | Restricts scraping to a local collector and disables direct writes | `promex_enabled` and local `metrics_scrape` |
  | `metrics_scrape` | A port for Prometheus | `promex_enabled` |
  | `metrics_durable_query` | Reads from GreptimeDB | `promex_enabled` |
  | `metrics_query` | A port for queries | The history or `metrics_durable_query`, and its own token |
  | `metrics_hosted` | HTTPS access for tenants | `metrics_durable_query` |
  | `beamlens_enabled` | Questions to an AI model | `metrics_history_enabled` |
  | `metrics_otlp` | Sends traces and errors | |
  | `control_mutations` | Lets the HTTP API change something | |

  With both `metrics_history_enabled` and `metrics_durable`, the exporter also fills the history.
  """

  use Application

  alias WotexLabWorkbench.Investigation.Config, as: InvestigationConfig
  alias WotexLabWorkbench.Observability.Otlp
  alias WotexLabWorkbench.RoomProfiles

  @impl Application
  def start(_, _) do
    env = Application.get_all_env(:wotex_lab_workbench)
    lab = WotexLabWorkbench.lab()

    children = [
      {Phoenix.PubSub, name: WotexLabWorkbench.PubSub},
      PhoenixAssets.child_specs(),
      {WotexLabWorkbench.Sessions,
       lab: lab,
       ttl_ms: Keyword.fetch!(env, :session_ttl_ms),
       sweep_ms: Keyword.fetch!(env, :session_sweep_ms),
       max_sessions: Keyword.fetch!(env, :max_sessions),
       room_profiles: Keyword.get(env, :room_profiles, []),
       mixed_rooms: Keyword.get(env, :mixed_rooms, []),
       routed_rooms: Keyword.get(env, :routed_rooms, []),
       mixed_credentials: Keyword.get(env, :mixed_credentials)},
      Wotex.Lab.child_spec(
        id: "workbench",
        name: lab,
        max_children: Keyword.fetch!(env, :lab_max_children)
      ),
      {WotexLabWorkbench.Metrics, capacity: Keyword.fetch!(env, :metrics_capacity)},
      {WotexLabWorkbench.Formal, lab: lab, engine: Keyword.get(env, :formal_engine)}
    ]

    with {:ok, _} <- RoomProfiles.from_options(env),
         {:ok, observability} <- observability(env),
         {:ok, control} <- control(Keyword.get(env, :control_mutations, false)),
         {:ok, otlp} <- otlp(Keyword.get(env, :metrics_otlp, false)) do
      Supervisor.start_link(
        Enum.concat([
          observability,
          List.flatten(children),
          control,
          otlp,
          [WotexLabWorkbenchWeb.Endpoint, WotexLabWorkbench.Documentation.index_child()]
        ]),
        strategy: :rest_for_one,
        name: WotexLabWorkbench.Supervisor
      )
    end
  end

  defp observability(env) do
    promex? = Keyword.fetch!(env, :promex_enabled)
    history? = Keyword.fetch!(env, :metrics_history_enabled)
    scrape = Keyword.fetch!(env, :metrics_scrape)
    durable = Keyword.fetch!(env, :metrics_durable)
    beamlens? = Keyword.fetch!(env, :beamlens_enabled)
    query = Keyword.fetch!(env, :metrics_query)
    durable_query = Keyword.fetch!(env, :metrics_durable_query)
    hosted = Keyword.fetch!(env, :metrics_hosted)

    with :ok <-
           WotexLabWorkbench.Observability.ExternalCollector.validate(
             Keyword.get_values(env, :external_collector),
             promex?,
             scrape,
             durable
           ),
         :ok <- observability_requirements(promex?, history?, scrape, durable, beamlens?),
         :ok <- durable_query_requirements(promex?, durable_query),
         :ok <- query_requirements(history? or durable_query != false, scrape, query),
         :ok <- hosted_requirements(durable_query, hosted),
         do: observability_children(promex?, history?, scrape, durable, beamlens?, env)
  end

  defp observability_children(false, _, _, _, _, _), do: {:ok, []}

  defp observability_children(true, history?, scrape, durable, beamlens?, env) do
    history = if history?, do: Keyword.fetch!(env, :metrics_history_options), else: false

    with {:ok, beamlens} <- beamlens_options(beamlens?) do
      {:ok,
       [
         {WotexLabWorkbench.Observability.Supervisor,
          history: history,
          scrape: scrape,
          external_collector: Keyword.get(env, :external_collector, false),
          durable: durable,
          durable_query: Keyword.fetch!(env, :metrics_durable_query),
          beamlens: beamlens,
          query: Keyword.fetch!(env, :metrics_query),
          hosted: Keyword.fetch!(env, :metrics_hosted)}
       ]}
    end
  end

  defp observability_requirements(false, true, _, _, _),
    do: {:error, :metrics_history_requires_promex}

  defp observability_requirements(_, false, _, _, true),
    do: {:error, :beamlens_requires_metrics_history}

  defp observability_requirements(false, false, scrape, false, false) when scrape != false,
    do: {:error, :metrics_scrape_requires_promex}

  defp observability_requirements(false, false, false, durable, false) when durable != false,
    do: {:error, :metrics_durable_requires_promex}

  defp observability_requirements(_, _, _, _, _), do: :ok

  defp durable_query_requirements(false, durable_query) when durable_query != false,
    do: {:error, :metrics_durable_query_requires_promex}

  defp durable_query_requirements(_, _), do: :ok

  defp query_requirements(_, _, false), do: :ok
  defp query_requirements(false, _, _), do: {:error, :metrics_query_requires_history}

  defp query_requirements(true, scrape, query) do
    if scrape != false and scrape[:token_digest] == query[:token_digest],
      do: {:error, :metrics_query_requires_distinct_credential},
      else: :ok
  end

  defp hosted_requirements(_, false), do: :ok
  defp hosted_requirements(false, _), do: {:error, :hosted_access_requires_durable_query}
  defp hosted_requirements(_, _), do: :ok

  defp otlp(false), do: {:ok, []}

  defp otlp(opts) do
    with :ok <- Otlp.validate(opts),
         do: {:ok, [{Wotex.Lab.Otlp.Exporter, Otlp.child_options(opts)}]}
  end

  defp control(false), do: {:ok, []}

  defp control(limits) do
    with {:ok, options} <- WotexLabWorkbench.Control.Limits.configure(limits),
         do: {:ok, [{WotexLabWorkbench.Control.Limits, options}]}
  end

  defp beamlens_options(false), do: {:ok, false}
  defp beamlens_options(true), do: InvestigationConfig.client_registry()

  @impl Application
  def config_change(changed, _, removed) do
    WotexLabWorkbenchWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
