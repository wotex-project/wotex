defmodule Wotex.Routines.Validation do
  @moduledoc false

  alias Wotex.Routines.{Error, Limits}

  @type checked :: :ok | {:error, Error.t()}

  @doc false
  @spec admit(term(), term(), module() | nil) ::
          {:ok, term(), Limits.t()} | {:error, Error.t()}
  def admit(input, limits, module) do
    with {:ok, limits} <- Limits.new(limits),
         {:ok, data} <- unpack(input, module),
         :ok <- bounded(data, limits) do
      {:ok, data, limits}
    end
  end

  @doc false
  @spec bounded(term(), Limits.t()) :: checked()
  def bounded(data, limits) do
    with {:ok, _} <- check_size(data, limits, :bound), do: :ok
  end

  @doc false
  @spec bounded_hash(term(), Limits.t()) :: {:ok, String.t()} | {:error, Error.t()}
  def bounded_hash(data, limits) do
    with {:ok, bytes} <- check_size(data, limits, :encode), do: {:ok, sha256(bytes)}
  end

  # Preserve structural errors before integer overflow and both before
  # canonical size. A sufficient bound avoids allocating the encoded tree
  # only when the caller does not need its bytes. It never refuses input.
  defp check_size(data, %Limits{data: limits}, mode) do
    opts = json_options(limits)

    case Wotex.JSON.validate(data, opts) do
      :ok -> check_bytes(data, opts, limits, mode)
      {:error, _} -> Error.refusal(:limit_or_json_error)
    end
  end

  defp check_bytes(data, opts, limits, mode) do
    max_bytes = limits["max_bytes"]

    case upper_size(data, limits["max_integer"]) do
      :overflow -> Error.refusal(:integer_overflow)
      n when mode == :bound and is_integer(n) and n <= max_bytes -> {:ok, :within_limit}
      _ -> exact_size(data, opts, max_bytes)
    end
  end

  defp exact_size(data, opts, max_bytes) do
    case Wotex.JSON.encode(data, opts) do
      {:ok, bytes} when byte_size(bytes) <= max_bytes -> {:ok, bytes}
      _ -> Error.refusal(:limit_or_json_error)
    end
  end

  # The JSON walk has already checked the shape and UTF-8. Each source
  # byte costs at most six escaped bytes. Allow a comma after every item,
  # a colon per field and the sign of a 64-bit integer. Floats always
  # take the exact path so we need no assumptions about their rendering.
  defp upper_size(value, max) when is_integer(value) and abs(value) > max, do: :overflow
  defp upper_size(value, _) when is_integer(value), do: 20
  defp upper_size(value, _) when is_binary(value), do: string_bound(value)
  defp upper_size(value, _) when is_float(value), do: :exact
  defp upper_size(value, _) when is_boolean(value) or is_nil(value), do: 5

  defp upper_size(value, max) when is_map(value) do
    :maps.fold(
      fn
        _, _, :overflow -> :overflow
        key, child, count -> combine(count, upper_size(child, max), string_bound(key) + 2)
      end,
      2,
      value
    )
  end

  defp upper_size(values, max), do: array_size(values, max, 2)

  defp array_size([], _, size), do: size
  defp array_size(_, _, :overflow), do: :overflow

  defp array_size([value | rest], max, size),
    do: array_size(rest, max, combine(size, upper_size(value, max), 1))

  defp string_bound(value), do: 2 + 6 * byte_size(value)

  defp combine(_, :overflow, _), do: :overflow
  defp combine(:exact, _, _), do: :exact
  defp combine(_, :exact, _), do: :exact
  defp combine(total, value, overhead), do: total + value + overhead

  @doc false
  @spec json_options(map()) :: keyword(pos_integer())
  def json_options(limits) do
    Enum.map(~w(max_bytes max_depth max_nodes max_string_bytes max_collection_size)a, fn key ->
      {key, limits[Atom.to_string(key)]}
    end)
  end

  @doc false
  @spec unpack(term(), module() | nil) :: {:ok, term()} | {:error, Error.t()}
  def unpack(%{__struct__: module, data: data} = value, module)
      when module != nil and map_size(value) == 2,
      do: {:ok, data}

  def unpack(value, _) when is_struct(value), do: Error.refusal(:invalid_struct)
  def unpack(value, _), do: {:ok, value}

  @doc false
  @spec fields(term(), [String.t()], [String.t()], String.t()) :: checked()
  def fields(data, required, optional \\ [], path \\ "") do
    cond do
      not is_map(data) ->
        Error.refusal(:invalid_type, path)

      Enum.any?(required, &(not Map.has_key?(data, &1))) ->
        Error.refusal(:missing_field, path)

      map_size(Map.drop(data, required ++ optional)) > 0 ->
        Error.refusal(:unknown_field, path)

      true ->
        :ok
    end
  end

  @doc false
  @spec text(term(), String.t()) :: checked()
  def text(value, path) do
    if is_binary(value) and byte_size(value) > 0 and String.valid?(value),
      do: :ok,
      else: Error.refusal(:invalid_string, path)
  end

  @doc false
  @spec digest(term(), String.t()) :: checked()
  def digest(value, path) do
    if is_binary(value) and Regex.match?(~r/^sha256:[0-9a-f]{64}$/, value),
      do: :ok,
      else: Error.refusal(:invalid_digest, path)
  end

  @doc false
  @spec integer(term(), Limits.t(), String.t(), integer() | nil) :: checked()
  def integer(value, %Limits{data: limits}, path, minimum \\ nil) do
    cond do
      not is_integer(value) -> Error.refusal(:invalid_type, path)
      abs(value) > limits["max_integer"] -> Error.refusal(:integer_overflow, path)
      not is_nil(minimum) and value < minimum -> Error.refusal(:out_of_domain, path)
      true -> :ok
    end
  end

  @doc false
  @spec choice(term(), list(), String.t()) :: checked()
  def choice(value, choices, path) do
    if value in choices, do: :ok, else: Error.refusal(:unsupported_value, path)
  end

  @doc false
  @spec boolean(term(), String.t()) :: checked()
  def boolean(value, path) do
    if is_boolean(value), do: :ok, else: Error.refusal(:invalid_type, path)
  end

  @doc false
  @spec strings(term(), String.t(), boolean()) :: checked()
  def strings(values, path, nonempty \\ false) do
    cond do
      not is_list(values) -> Error.refusal(:invalid_type, path)
      nonempty and values == [] -> Error.refusal(:missing_value, path)
      length(Enum.uniq(values)) != length(values) -> Error.refusal(:duplicate_identity, path)
      true -> each(values, &text(&1, path))
    end
  end

  @doc false
  @spec each(term(), (term() -> checked())) :: checked()
  def each(values, fun) when is_list(values) do
    Enum.reduce_while(values, :ok, fn value, :ok ->
      case fun.(value) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end

  def each(_, _), do: Error.refusal(:invalid_type)

  @doc false
  @spec timestamp(term(), String.t()) :: {:ok, String.t()} | {:error, Error.t()}
  def timestamp(value, path) do
    with {:ok, time} <- instant(value, path), do: {:ok, DateTime.to_iso8601(time)}
  end

  # DateTime silently truncates after six places and can shift a four-digit
  # year outside that range. Only extra zeroes preserve the exact instant.
  @doc false
  @spec instant(term(), String.t()) :: {:ok, DateTime.t()} | {:error, Error.t()}
  def instant(value, path) when is_binary(value) do
    with true <- Regex.match?(~r/\A[0-9]{4}-/, value),
         false <- Regex.match?(~r/[.,][0-9]{6}0*[1-9]/, value),
         {:ok, %{year: year} = time, _} when year in 0..9999 <- DateTime.from_iso8601(value) do
      {:ok, time}
    else
      _ -> Error.refusal(:invalid_timestamp, path)
    end
  end

  def instant(_, path), do: Error.refusal(:invalid_timestamp, path)

  @doc false
  @spec iri(term(), String.t()) :: checked()
  def iri(value, path) do
    with :ok <- text(value, path),
         {:ok, %URI{scheme: scheme}} when is_binary(scheme) <- URI.new(value) do
      :ok
    else
      _ -> Error.refusal(:invalid_iri, path)
    end
  end

  @doc false
  @spec hash(term(), Limits.t()) :: {:ok, String.t()} | {:error, Error.t()}
  def hash(data, limits) do
    case Wotex.JSON.encode(data, json_options(limits.data)) do
      {:ok, bytes} ->
        {:ok, sha256(bytes)}

      _ ->
        Error.refusal(:limit_or_json_error)
    end
  end

  defp sha256(bytes), do: "sha256:" <> Base.encode16(:crypto.hash(:sha256, bytes), case: :lower)
end
