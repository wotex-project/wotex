defmodule WotexLabWorkbench.Observability.ExternalCollector do
  @moduledoc """
  Validates the protected local scrape configuration and its exported series.

  Only the operator can start a collector. The Workbench serves its own
  catalogue and never connects to the writer on the collector's behalf.
  """

  alias Wotex.Lab.Error
  alias Wotex.Lab.Metrics.{Catalogue, Exposition}
  alias WotexLabWorkbench.Observability.Scrape

  @doc "Checks all supplied occurrences before starting a writer or listener."
  @spec validate(list(), term(), term(), term()) :: :ok | {:error, Error.t()}
  def validate(values, _, _, _) when values in [[], [false]], do: :ok

  def validate([true], true, scrape, false) when is_list(scrape) do
    if Scrape.validate(scrape) == :ok and Keyword.get(scrape, :transport, :local) == :local,
      do: :ok,
      else: invalid()
  end

  def validate(_, _, _, _), do: invalid()

  @doc "Refuses label collisions, unapproved dimensions and values outside the catalogue."
  @spec filter(binary()) :: {:ok, binary()} | {:error, Error.t()}
  def filter(text) do
    catalogue = Map.new(Catalogue.metrics(), &{&1.name, &1})
    dimensions = Catalogue.dimensions()

    with {:ok, snapshot} <- Exposition.parse(text) do
      series = Enum.filter(snapshot.series, &String.starts_with?(&1.name, "wotex_lab_"))

      if Enum.all?(series, &admitted?(&1, catalogue[&1.name], dimensions)),
        do: {:ok, Exposition.render(%{snapshot | series: series})},
        else: invalid()
    end
  end

  defp admitted?(%{type: type, labels: labels}, %{type: type, dimensions: names}, dimensions) do
    values = Map.new(labels)

    map_size(values) == length(names) and
      Enum.all?(names, fn name ->
        Enum.any?(Map.fetch!(dimensions, name), &(to_string(&1) == values[to_string(name)]))
      end)
  end

  defp admitted?(_, _, _), do: false

  defp invalid do
    {:error,
     Error.new(
       :invalid_external_collector,
       :metrics,
       "collector needs local catalogue metrics and no direct writer"
     )}
  end
end
