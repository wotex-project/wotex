defmodule WotexLabWorkbenchWeb.Router do
  @moduledoc """
  The addresses of the Workbench: pages, downloads, the documentation and the HTTP API.
  """

  use WotexLabWorkbenchWeb, :router

  require WotexLabWorkbenchWeb.StorybookRoutes

  pipeline :browser do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {WotexLabWorkbenchWeb.Layouts, :root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
    plug(WotexLabWorkbenchWeb.Plugs.ContentSecurityPolicy)
    plug(WotexLabWorkbenchWeb.Plugs.SessionToken)
  end

  pipeline :assets do
    plug(:accepts, ["css", "js"])
  end

  pipeline :documentation do
    plug(:accepts, ["html"])
    plug(:fetch_session)
    plug(:fetch_live_flash)
    plug(:put_root_layout, html: {WotexLabWorkbenchWeb.Layouts, :documentation_root})
    plug(:protect_from_forgery)
    plug(:put_secure_browser_headers)
    plug(WotexLabWorkbenchWeb.Plugs.ContentSecurityPolicy)
  end

  pipeline :internal_api do
    plug(:accepts, ["json"])
  end

  pipeline :control_api do
    plug(:accepts, ["json"])
    plug(:put_secure_browser_headers)
  end

  scope "/", WotexLabWorkbenchWeb do
    pipe_through(:assets)
    get("/css/tokens.css", AssetController, :tokens)
    get("/docs-assets/:name", AssetController, :documentation)
    get("/docs-search/*path", AssetController, :documentation_search)
  end

  scope "/", WotexLabWorkbenchWeb do
    pipe_through(:documentation)

    live_session :documentation do
      live("/docs", DocumentationLive, :show)
      live("/docs/*path", DocumentationLive, :show)
    end
  end

  scope "/", WotexLabWorkbenchWeb do
    pipe_through(:browser)

    get("/session/new", SessionController, :new)
    get("/evidence/report.json", ReportController, :show)
    get("/evidence/datasets/:id", ReportController, :dataset)
    get("/metrics/dashboard.json", DashboardController, :show)

    live_session :workbench, on_mount: [WotexLabWorkbenchWeb.Scope] do
      live("/", WorkbenchLive, :workbench)
      live("/rehearsal", RehearsalLive, :rehearsal)
      live("/experiments", WorkbenchLive, :experiments)
      live("/runs/:id", WorkbenchLive, :run)
      live("/things", WorkbenchLive, :things)
      live("/metrics", WorkbenchLive, :metrics)
      live("/evidence", WorkbenchLive, :evidence)
    end
  end

  scope "/api/internal", WotexLabWorkbenchWeb do
    pipe_through(:internal_api)
    post("/beamlens/v1/chat/completions", InvestigationCompletionController, :create)
    post("/hosted-investigation/v1/query", HostedInvestigationQueryController, :create)
  end

  scope "/api/v1", WotexLabWorkbenchWeb do
    pipe_through(:control_api)
    get("/scenarios", ControlController, :scenarios)
    get("/scenarios/:id", ControlController, :scenario)
    get("/evidence/:record_id", ControlController, :evidence)
    get("/metrics/catalogue", ControlController, :metrics_catalogue)
    post("/metrics/query", ControlController, :query_metrics)
    get("/runs/:run_id", ControlController, :run)
    post("/runs", ControlController, :start_run)
    post("/runs/:run_id/cancel", ControlController, :cancel_run)
    post("/runs/:run_id/approval", ControlController, :approve_decision)
  end

  scope "/", WotexLabWorkbenchWeb do
    pipe_through(:control_api)
    get("/healthz", HealthController, :show)
  end

  WotexLabWorkbenchWeb.StorybookRoutes.routes()
end
