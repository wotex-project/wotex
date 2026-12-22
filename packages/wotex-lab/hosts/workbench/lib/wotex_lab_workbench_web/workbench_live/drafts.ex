defmodule WotexLabWorkbenchWeb.WorkbenchLive.Drafts do
  @moduledoc """
  Checks what the user types in a form, before anything is done with it.

  Part of `WotexLabWorkbenchWeb.WorkbenchLive`, which receives the events.
  """

  alias Wotex.Lab.Error
  alias WotexLabWorkbench.{Experiments, HistoryPanels}
  alias WotexLabWorkbench.Observability.Panels

  @parameter_bytes 32
  @doc "The forms of all experiments, with their default values."
  @spec experiment_forms() :: %{String.t() => map()}
  def experiment_forms do
    Map.new(Experiments.all(), fn experiment ->
      {experiment.id, %{values: Experiments.defaults(experiment), error: nil}}
    end)
  end

  @doc "Checks the input for an experiment and adds the defaults."
  @spec experiment_draft(map(), term()) :: {:ok, map()} | {:error, Error.t()}
  def experiment_draft(experiment, raw) when is_map(raw) and not is_struct(raw) do
    defaults = Experiments.defaults(experiment)

    if map_size(raw) <= 2 * map_size(defaults) and
         Enum.all?(raw, &draft_entry?(&1, defaults, raw)) do
      {:ok, Map.merge(defaults, Map.take(raw, Map.keys(defaults)))}
    else
      malformed_experiment_draft()
    end
  end

  def experiment_draft(_, _), do: malformed_experiment_draft()

  @doc "Says whether one field is known and short enough."
  @spec draft_entry?({term(), term()}, map(), map()) :: boolean()
  def draft_entry?({"_unused_" <> name, ""}, defaults, raw),
    do: Map.has_key?(defaults, name) and Map.has_key?(raw, name)

  def draft_entry?({name, value}, defaults, _),
    do:
      Map.has_key?(defaults, name) and is_binary(value) and
        byte_size(value) <= @parameter_bytes and String.valid?(value)

  defp malformed_experiment_draft do
    {:error,
     Error.new(:invalid_parameters, :admission, "run form requires bounded parameter strings")}
  end

  @doc "Checks the metric and range that the user chose."
  @spec metric_draft(term()) :: {:ok, map()} | {:error, Error.t()}
  def metric_draft(params) when is_map(params) do
    keys = Map.keys(params) -- ~w(_target _unused_metric _unused_range)
    target? = not Map.has_key?(params, "_target") or params["_target"] in [["metric"], ["range"]]

    unused? =
      Enum.all?(
        ~w(_unused_metric _unused_range),
        &(not Map.has_key?(params, &1) or params[&1] == "")
      )

    with true <- Enum.sort(keys) == ~w(metric range) and target? and unused?,
         true <- params["range"] in HistoryPanels.ranges(),
         {:ok, [_]} <- Panels.select([params["metric"]]) do
      {:ok, %{metric: params["metric"], range: params["range"]}}
    else
      _ ->
        {:error,
         Error.new(:invalid_metric_query, :metrics, "Choose a catalogue metric and supported range")}
    end
  end

  def metric_draft(_),
    do: {:error, Error.new(:invalid_metric_query, :metrics, "Query is malformed")}
end
