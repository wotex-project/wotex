defmodule Wotex.Nx.Encoded do
  @moduledoc """
  A batch for a model, with the information to trace it back.

  Next to the `Nx.Batch`, it has the order of the features, the times and the IDs of the
  observations. You can pass it directly to `Nx.Defn.jit_apply/3`.

  ## Rows are time steps, not samples

  Axis 0 is time. A window of 10 rows is *one* sample with 10 steps. The serving process of
  Nx splits a batch along axis 0, so set its batch size to at least `row_count/1`. Otherwise a model that combines
  the steps gives a wrong answer without an error.

  ## Masks

  A mask is `1` for an observed value and `0` for one that was filled in. Rows that
  `Nx.Batch.pad/2` adds have mask `0` and quality code `0`. Use the mask to recognise them, not
  only the quality.

  The values are on the backend that was the default when you encoded them. Only stacking them
  happens later.
  """

  alias Wotex.Nx.Schema

  @typedoc "A lazy batch plus the schema, ordering, timestamps, and provenance that produced it."
  @opaque t :: %__MODULE__{
            batch: Nx.Batch.t(),
            schema: Schema.t(),
            feature_order: [String.t()],
            timestamps: [integer()],
            provenance: [map()],
            layout: atom()
          }

  @enforce_keys [:batch, :schema, :feature_order, :timestamps, :provenance, :layout]
  defstruct @enforce_keys

  @doc """
  Returns the lazy `Nx.Batch` without realizing it on a backend.

  Backend selection and execution remain consumer responsibilities.
  """
  @spec batch(t()) :: Nx.Batch.t()
  def batch(%__MODULE__{batch: batch}), do: batch

  @doc """
  Returns the exact feature order used by every row in the batch.

  Consumers should use this order when interpreting model inputs, explanations,
  or output mappings rather than reconstructing order from a map.
  """
  @spec feature_order(t()) :: [String.t()]
  def feature_order(%__MODULE__{feature_order: order}), do: order

  @doc "Returns the accepted schema the batch was encoded with."
  @spec schema(t()) :: Schema.t()
  def schema(%__MODULE__{schema: schema}), do: schema

  @doc "Returns the row timestamps in batch order."
  @spec timestamps(t()) :: [integer()]
  def timestamps(%__MODULE__{timestamps: timestamps}), do: timestamps

  @doc "Returns the per-row provenance maps (feature name to source observation id) in batch order."
  @spec provenance(t()) :: [map()]
  def provenance(%__MODULE__{provenance: provenance}), do: provenance

  @doc "Returns the layout identifier of each batch entry."
  @spec layout(t()) :: atom()
  def layout(%__MODULE__{layout: layout}), do: layout

  @doc "Returns the number of window rows stacked along axis 0."
  @spec row_count(t()) :: pos_integer()
  def row_count(%__MODULE__{timestamps: timestamps}), do: length(timestamps)

  @doc """
  Returns the stacked batch entry as `Nx.template/2` containers.

  The result has the same `{values_tuple, masks_tuple, quality_vector}` shape
  as a realized entry, with `row_count/1` as the leading axis, so a consumer can
  build a model input declaration or a serving contract without realizing
  tensors.
  """
  @spec template(t()) :: {tuple(), tuple(), Nx.Tensor.t()}
  def template(%__MODULE__{schema: schema, timestamps: timestamps}) do
    rows = length(timestamps)
    features = Schema.features(schema)
    values = Enum.map(features, &Nx.template(Tuple.insert_at(&1.shape, 0, rows), &1.dtype))
    masks = Enum.map(features, &Nx.template(Tuple.insert_at(&1.shape, 0, rows), :u8))
    quality = Nx.template({rows, length(features)}, :u8)
    {List.to_tuple(values), List.to_tuple(masks), quality}
  end
end
