defmodule Wotex.Nx.TensorColumns do
  @moduledoc false

  alias Wotex.DataSchema
  alias Wotex.Nx.{Error, Feature, Row}

  # Bound the host lists retained between tensor allocations. A wider row
  # accepted by the caller's schema still fits in a group of its own.
  @group_width 65_536

  @typep cell :: (Row.t(), Feature.t(), map() ->
                    {:ok, term(), 0 | 1, non_neg_integer()} | {:error, Error.t()})

  @doc "Builds a lazy batch from validated rows, preserving schema order within each row."
  @spec batch([Row.t()], [Feature.t()], term(), cell()) :: {:ok, Nx.Batch.t()} | {:error, Error.t()}
  def batch(rows, fields, batch_key, encode) do
    width = Enum.sum_by(fields, &Feature.width/1)
    group_size = max(div(@group_width, width), 1)
    features = Enum.map(fields, &{&1, DataSchema.to_map(&1.data_schema)})

    rows
    |> Enum.chunk_every(group_size)
    |> Enum.reduce_while({:ok, []}, fn group, {:ok, acc} ->
      case columns(group, features, encode) do
        {:ok, container} -> {:cont, {:ok, [container | acc]}}
        {:error, _} = error -> {:halt, error}
      end
    end)
    |> concatenate(batch_key)
  end

  defp columns(rows, features, encode) do
    empty = List.duplicate({[], []}, length(features))

    result =
      Enum.reduce_while(rows, {:ok, empty, []}, fn row, {:ok, columns, qualities} ->
        case append(features, columns, row, encode, [], []) do
          {:ok, next, quality} -> {:cont, {:ok, next, [quality | qualities]}}
          {:error, _} = error -> {:halt, error}
        end
      end)

    with {:ok, columns, qualities} <- result do
      tensors(features, columns, qualities)
    end
  end

  # Walk across each row in schema order, including callbacks. Each pair
  # accumulates one feature's values and observation bits in reverse time order.
  defp append([{feature, rules} | rest], [{values, bits} | columns], row, encode, acc, quality) do
    with {:ok, value, bit, code} <- encode.(row, feature, rules) do
      column = {[value | values], [bit | bits]}
      append(rest, columns, row, encode, [column | acc], [code | quality])
    end
  end

  defp append([], [], _, _, acc, quality),
    do: {:ok, Enum.reverse(acc), Enum.reverse(quality)}

  defp tensors(features, columns, qualities) do
    with {:ok, values, masks} <- tensors(features, columns, length(qualities), [], []) do
      codes = Nx.tensor(Enum.reverse(qualities), type: :u8, names: [nil, :feature])
      {:ok, {values, masks, codes}}
    end
  end

  defp tensors([{feature, _} | rest], [column | columns], size, values, masks) do
    with {:ok, value, mask} <- tensor(feature, column, size) do
      tensors(rest, columns, size, [value | values], [mask | masks])
    end
  end

  defp tensors([], [], _, values, masks) do
    {:ok, List.to_tuple(Enum.reverse(values)), List.to_tuple(Enum.reverse(masks))}
  end

  defp tensor(feature, {values, bits}, size) do
    numerical = Nx.tensor(Enum.reverse(values), type: feature.dtype)
    shape = Tuple.insert_at(feature.shape, 0, size)

    if Nx.shape(numerical) == shape do
      mask = Nx.tensor(Enum.reverse(bits), type: :u8)
      mask = if feature.shape == {}, do: mask, else: Nx.broadcast(mask, shape, axes: [0])
      {:ok, numerical, mask}
    else
      {:error,
       Error.new(:tensor_shape_mismatch, :encoding, "tensor shape does not match feature shape", %{
         feature: feature.name,
         expected_shape: feature.shape,
         actual_shape: Tuple.delete_at(Nx.shape(numerical), 0)
       })}
    end
  rescue
    _ in [ArgumentError, FunctionClauseError, ArithmeticError] ->
      {:error,
       Error.new(:tensor_construction_failed, :encoding, "tensor construction failed", %{
         feature: feature.name
       })}
  end

  defp concatenate({:error, _} = error, _), do: error

  defp concatenate({:ok, groups}, key) do
    batch =
      groups
      |> Enum.reverse()
      |> Nx.Batch.concatenate()
      |> Nx.Batch.key(key)

    {:ok, batch}
  rescue
    _ in [ArgumentError, FunctionClauseError] ->
      {:error, Error.new(:batch_construction_failed, :encoding, "Nx.Batch construction failed")}
  end
end
