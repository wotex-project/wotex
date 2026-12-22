defmodule WotexLabWorkbench.Observability.PromEx do
  @moduledoc """
  Collects the metrics of the Lab with PromEx.

  Only the plugin with the Lab metrics is on. It uploads no dashboard and opens no port. The PromEx
  plugins for the BEAM, Phoenix and LiveView are off.
  """

  use PromEx, otp_app: :wotex_lab_workbench

  alias WotexLabWorkbench.Observability.Plugin

  @impl PromEx
  def plugins, do: [Plugin]

  @impl PromEx
  def init_opts do
    PromEx.Config.build(
      grafana: :disabled,
      grafana_agent: :disabled,
      metrics_server: :disabled,
      drop_metrics_groups: [:prom_ex_manual_metrics]
    )
  end
end
