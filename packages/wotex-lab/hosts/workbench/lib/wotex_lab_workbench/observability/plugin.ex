defmodule WotexLabWorkbench.Observability.Plugin do
  @moduledoc """
  Gives the metrics of the Lab to PromEx.

  It only counts events. Nothing is measured regularly, and loading it starts nothing.
  """

  @behaviour PromEx.Plugin

  alias PromEx.MetricTypes.Event
  alias WotexLabWorkbench.Observability.Definitions

  @impl PromEx.Plugin
  def event_metrics(_) do
    # The explicit host storage adapter consumes catalogue buckets directly;
    # no runtime-generated Peep bucket modules are required.
    %Event{group_name: :wotex_lab_catalogue_event_metrics, metrics: Definitions.metrics()}
  end

  @impl PromEx.Plugin
  def polling_metrics(_), do: []

  @impl PromEx.Plugin
  def manual_metrics(_), do: []
end
