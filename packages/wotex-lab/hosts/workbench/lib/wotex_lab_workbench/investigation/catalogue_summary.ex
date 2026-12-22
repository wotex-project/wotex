defmodule WotexLabWorkbench.Investigation.CatalogueSummary do
  @moduledoc false

  alias Wotex.Lab.Metrics.Catalogue

  @doc false
  # Describes one metric group, or every group for "all". An unknown group has no
  # metrics; its name is compared as text and never becomes an atom.
  @spec describe(String.t()) :: map()
  def describe(group) do
    metrics =
      for metric <- Catalogue.metrics(), group == "all" or Atom.to_string(metric.group) == group do
        %{
          id: Atom.to_string(metric.id),
          group: Atom.to_string(metric.group),
          type: Atom.to_string(metric.type),
          unit: Atom.to_string(metric.unit),
          dimensions: Enum.map(metric.dimensions, &Atom.to_string/1),
          description: metric.description
        }
      end

    %{catalogue_version: Catalogue.version(), metrics: metrics, count: length(metrics)}
  end
end
