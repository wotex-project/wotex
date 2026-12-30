defmodule Wotex.Nx.Encoder do
  @moduledoc """
  Turns rows of observations into a batch for a model.

  For each row you get the values, a mask and the quality codes, in the order of the
  `Wotex.Nx.Schema`. A mask is `1` for an observed value and `0` for one that was filled in, so a
  model can see the difference between a real zero and a missing value.

  Everything is checked before a tensor is made: the Thing and Property, type, unit, quality,
  missing values, shape and size. You choose the backend, and run the model yourself.

  Read `Wotex.Nx.Encoded` before you use a serving process of Nx: the rows are time steps, not samples.
  """

  alias Wotex.Nx.{
    DataSchemaValidator,
    Dtype,
    Encoded,
    Error,
    Feature,
    Observation,
    Options,
    Row,
    Schema,
    TensorColumns
  }

  @doc """
  Encodes non-empty rows according to an accepted `Wotex.Nx.Schema`.

  Pass `:unit_converter` as `{module, config}` only when source and target units
  differ. The result includes the lazy batch and enough order, timestamp, and
  provenance information to interpret it deterministically.
  """
  @spec encode([Row.t()], Schema.t(), keyword()) :: {:ok, Encoded.t()} | {:error, Error.t()}
  def encode(rows, schema, opts \\ [])

  def encode(rows, %Schema{} = schema, opts) when is_list(rows) and is_list(opts) do
    with :ok <- Options.validate(opts, [:unit_converter], :invalid_encoder_input, :encoding) do
      cond do
        not Schema.valid?(schema) ->
          {:error, Error.new(:invalid_encoder_input, :encoding, "encoder schema is invalid")}

        List.improper?(rows) ->
          {:error, Error.new(:invalid_encoder_input, :encoding, "rows must be a proper list")}

        rows == [] ->
          {:error, Error.new(:empty_rows, :encoding, "at least one row is required")}

        length(rows) > schema.max_rows ->
          {:error,
           Error.new(:row_limit_exceeded, :limit, "row limit exceeded", %{
             count: length(rows),
             max_rows: schema.max_rows
           })}

        not Enum.all?(rows, &Row.valid?/1) ->
          {:error, Error.new(:invalid_rows, :encoding, "encoder input must contain Row values")}

        true ->
          encode_rows(rows, schema, opts)
      end
    end
  end

  def encode(_, _, _),
    do: {:error, Error.new(:invalid_encoder_input, :encoding, "encoder input is invalid")}

  defp encode_rows(rows, schema, opts) do
    with :ok <- known_row_features(rows, schema.features),
         {:ok, batch} <-
           TensorColumns.batch(
             rows,
             schema.features,
             schema.batch_key,
             &encode_cell(&1, &2, &3, opts)
           ) do
      {:ok,
       %Encoded{
         batch: batch,
         schema: schema,
         feature_order: Enum.map(schema.features, & &1.name),
         timestamps: Enum.map(rows, & &1.timestamp),
         provenance: Enum.map(rows, & &1.provenance),
         layout: :feature_tuple_values_masks_quality_vector
       }}
    end
  end

  defp known_row_features(rows, features) do
    names = MapSet.new(features, & &1.name)

    Enum.reduce_while(rows, :ok, fn row, :ok ->
      case Enum.reject(Map.keys(row.observations), &MapSet.member?(names, &1)) do
        [] ->
          {:cont, :ok}

        [unknown | _] ->
          {:halt,
           {:error,
            Error.new(
              :unknown_row_feature,
              :encoding,
              "row names a feature absent from the schema",
              %{
                feature: unknown,
                timestamp: row.timestamp
              }
            )}}
      end
    end)
  end

  defp encode_cell(row, feature, rules, opts) do
    case Map.get(row.observations, feature.name) do
      nil -> encode_missing(feature, row.timestamp, :missing, rules)
      observation -> encode_feature(observation, feature, row.timestamp, rules, opts)
    end
  end

  defp encode_feature(observation, feature, timestamp, rules, opts) do
    cond do
      observation.thing_id != feature.thing_id or
        observation.affordance_type != feature.affordance_type or
          observation.affordance_name != feature.affordance_name ->
        {:error,
         Error.new(
           :observation_feature_mismatch,
           :encoding,
           "observation does not match feature affordance",
           %{
             feature: feature.name,
             timestamp: timestamp
           }
         )}

      not MapSet.member?(feature.accepted_quality, observation.quality) ->
        encode_missing(feature, timestamp, observation.quality, rules)

      true ->
        with {:ok, value} <- convert_unit(observation, feature, opts) do
          checked_value(value, feature, rules, 1, observation.quality)
        end
    end
  end

  defp encode_missing(%Feature{missing: :error} = feature, timestamp, quality, _) do
    {:error,
     Error.new(
       :missing_feature_value,
       :encoding,
       "feature value is missing or rejected by quality policy",
       %{
         feature: feature.name,
         timestamp: timestamp,
         quality: quality
       }
     )}
  end

  defp encode_missing(%Feature{missing: {:fill, fill}} = feature, _, quality, rules) do
    checked_value(broadcast_value(fill, feature.shape), feature, rules, 0, quality)
  end

  defp checked_value(value, feature, rules, bit, quality) do
    with :ok <- DataSchemaValidator.validate(value, rules, feature.allow_non_finite?),
         {:ok, normalized} <- normalize(value, feature.normalization),
         converted <- booleans_to_numbers(normalized),
         :ok <- validate_integer_range(converted, feature.dtype),
         :ok <- validate_finite(converted, feature) do
      {:ok, converted, bit, Map.fetch!(Wotex.Nx.quality_codes(), quality)}
    end
  end

  defp convert_unit(%Observation{unit: unit, value: value}, %Feature{unit: unit}, _),
    do: {:ok, value}

  defp convert_unit(%Observation{} = observation, %Feature{} = feature, opts) do
    case Keyword.get(opts, :unit_converter) do
      {module, config} when is_atom(module) and not is_nil(module) ->
        convert_with_port(observation, feature, module, config)

      _ ->
        {:error,
         Error.new(:unit_conversion_required, :unit, "observation and feature units differ", %{
           feature: feature.name,
           observation_unit: observation.unit,
           feature_unit: feature.unit
         })}
    end
  end

  defp convert_with_port(observation, feature, module, config) do
    if valid_unit_converter?(observation, feature, module) do
      result =
        module.convert(
          observation.value,
          observation.unit,
          feature.unit,
          feature.data_schema,
          config
        )

      normalize_conversion_result(result, feature)
    else
      {:error,
       Error.new(:invalid_unit_converter, :unit, "unit converter port is invalid", %{
         feature: feature.name
       })}
    end
  end

  defp valid_unit_converter?(observation, feature, module) do
    is_binary(observation.unit) and is_binary(feature.unit) and Code.ensure_loaded?(module) and
      function_exported?(module, :convert, 5)
  end

  defp normalize_conversion_result({:ok, converted}, _), do: {:ok, converted}

  defp normalize_conversion_result({:error, _}, feature) do
    {:error,
     Error.new(:unit_conversion_failed, :unit, "unit conversion failed", %{
       feature: feature.name
     })}
  end

  defp normalize_conversion_result(_, feature) do
    {:error,
     Error.new(
       :invalid_unit_converter_return,
       :unit,
       "unit converter returned an invalid value",
       %{feature: feature.name}
     )}
  end

  defp normalize(value, :none), do: {:ok, value}

  defp normalize(value, normalization) do
    {:ok, map_numbers(value, normalization_function(normalization))}
  rescue
    ArithmeticError ->
      {:error,
       Error.new(:normalization_overflow, :encoding, "normalization exceeds numerical range")}
  end

  defp normalization_function({:z_score, mean, stddev}), do: &((&1 - mean) / stddev)

  defp normalization_function({:min_max, minimum, maximum}),
    do: &((&1 - minimum) / (maximum - minimum))

  defp map_numbers(values, function) when is_list(values),
    do: Enum.map(values, &map_numbers(&1, function))

  defp map_numbers(true, function), do: function.(1)
  defp map_numbers(false, function), do: function.(0)
  defp map_numbers(value, function) when is_number(value), do: function.(value)
  defp map_numbers(value, _) when value in [:nan, :infinity, :neg_infinity], do: value

  defp validate_integer_range(value, {class, bits}) when class in [:s, :u] do
    if Dtype.fits_integer?(value, {class, bits}) do
      :ok
    else
      {:error,
       Error.new(:dtype_value_out_of_range, :encoding, "integer does not fit the feature dtype")}
    end
  end

  defp validate_integer_range(_, _), do: :ok

  defp validate_finite(converted, %Feature{allow_non_finite?: true} = feature) do
    # Explicit non-finite values and overflow in a narrow dtype are allowed.
    # An unrepresentable host integer still fails before the next callback.
    if host_value?(converted) do
      :ok
    else
      {:error,
       Error.new(:tensor_construction_failed, :encoding, "tensor construction failed", %{
         feature: feature.name
       })}
    end
  end

  defp validate_finite(converted, %Feature{dtype: dtype}) do
    if Dtype.finite?(converted, dtype) do
      :ok
    else
      {:error,
       Error.new(:non_finite_value, :encoding, "dtype conversion produced a non-finite value")}
    end
  end

  defp host_value?(values) when is_list(values), do: Enum.all?(values, &host_value?/1)
  defp host_value?(value) when is_integer(value), do: Dtype.finite?(value, {:f, 64})
  defp host_value?(_), do: true

  defp booleans_to_numbers(values) when is_list(values),
    do: Enum.map(values, &booleans_to_numbers/1)

  defp booleans_to_numbers(true), do: 1
  defp booleans_to_numbers(false), do: 0
  defp booleans_to_numbers(value), do: value

  defp broadcast_value(value, {}), do: value
  defp broadcast_value(value, shape), do: broadcast_dimensions(value, Tuple.to_list(shape))
  defp broadcast_dimensions(value, []), do: value

  defp broadcast_dimensions(value, [size | rest]),
    do: List.duplicate(broadcast_dimensions(value, rest), size)
end
