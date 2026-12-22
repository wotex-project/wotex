defmodule Wotex.Nx.Schema do
  @moduledoc """
  The list of features that a model needs, in order.

  The order decides the place of each feature in the values, masks and quality codes. A model that
  was trained with one order gives wrong answers with another.

  | Limit | Default |
  | --- | ---: |
  | Rows | 1,024 |
  | Features | 256 |
  | Values in a row | 65,536 |

  They are checked before memory is used. You can change them. `batch_key` only gives the batch a
  name.
  """

  alias Wotex.Nx.{Error, Feature, Options}

  @options [:features, :max_rows, :max_features, :max_width, :batch_key]

  @typedoc "An ordered feature list with row, feature, and flattened-width limits."
  @opaque t :: %__MODULE__{
            features: [Feature.t()],
            max_rows: pos_integer(),
            max_features: pos_integer(),
            max_width: pos_integer(),
            batch_key: term()
          }

  @enforce_keys [:features, :max_rows, :max_features, :max_width, :batch_key]
  defstruct @enforce_keys

  @doc """
  Builds a bounded, ordered numerical schema.

  Requires a non-empty unique feature list. `:max_rows`, `:max_features`, and
  `:max_width` default to conservative positive limits and are checked before
  encoding. `:batch_key` labels the resulting lazy batch.
  """
  @spec new(keyword()) :: {:ok, t()} | {:error, Error.t()}
  def new(opts) when is_list(opts) do
    with :ok <- Options.validate(opts, @options, :invalid_schema_options, :construction) do
      build(opts)
    end
  end

  def new(_),
    do:
      {:error,
       Error.new(:invalid_schema_options, :construction, "schema options must be a keyword list")}

  defp build(opts) do
    features = Keyword.get(opts, :features)
    max_rows = Keyword.get(opts, :max_rows, 1_024)
    max_features = Keyword.get(opts, :max_features, 256)
    max_width = Keyword.get(opts, :max_width, 65_536)

    with :ok <- positive_limit(max_rows, :max_rows),
         :ok <- positive_limit(max_features, :max_features),
         :ok <- positive_limit(max_width, :max_width),
         :ok <- validate_features(features, max_features, max_width) do
      {:ok,
       %__MODULE__{
         features: features,
         max_rows: max_rows,
         max_features: max_features,
         max_width: max_width,
         batch_key: Keyword.get(opts, :batch_key, :default)
       }}
    end
  end

  @doc "Returns features in the authoritative tuple, mask, and quality-vector order."
  @spec features(t()) :: [Feature.t()]
  def features(%__MODULE__{features: features}), do: features

  @doc false
  @spec valid?(term()) :: boolean()
  def valid?(%__MODULE__{} = schema) do
    new(
      features: schema.features,
      max_rows: schema.max_rows,
      max_features: schema.max_features,
      max_width: schema.max_width,
      batch_key: schema.batch_key
    ) == {:ok, schema}
  end

  def valid?(_), do: false

  defp positive_limit(value, _) when is_integer(value) and value > 0, do: :ok

  defp positive_limit(_, name),
    do:
      {:error,
       Error.new(:invalid_limit, :construction, "schema limit must be positive", %{limit: name})}

  defp validate_features(features, max_features, max_width)
       when is_list(features) and features != [] do
    cond do
      not Enum.all?(features, &Feature.valid?/1) ->
        {:error,
         Error.new(:invalid_features, :construction, "schema features must contain Feature values")}

      length(features) > max_features ->
        {:error,
         Error.new(:feature_limit_exceeded, :limit, "schema exceeds max_features", %{
           count: length(features),
           max_features: max_features
         })}

      duplicate_names?(features) ->
        {:error, Error.new(:duplicate_feature_name, :construction, "feature names must be unique")}

      Enum.reduce(features, 0, &(Feature.width(&1) + &2)) > max_width ->
        {:error,
         Error.new(:width_limit_exceeded, :limit, "schema exceeds max_width", %{
           max_width: max_width
         })}

      true ->
        :ok
    end
  end

  defp validate_features(_, _, _),
    do:
      {:error, Error.new(:invalid_features, :construction, "schema requires at least one Feature")}

  defp duplicate_names?(features) do
    names = Enum.map(features, & &1.name)
    length(names) != MapSet.size(MapSet.new(names))
  end
end
